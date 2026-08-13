import Foundation
import Photos
import Combine

enum CleanerError: LocalizedError {
    case deleteCancelled
    case deleteFailed(String)

    var errorDescription: String? {
        switch self {
        case .deleteCancelled:
            return "Deletion cancelled."
        case .deleteFailed(let message):
            return message
        }
    }
}

/// Owns everything that talks to PhotoKit: permission, fetching, grouping and
/// the one operation that actually removes assets from the device.
final class PhotoLibraryService: NSObject, ObservableObject, PHPhotoLibraryChangeObserver {
    @Published private(set) var status: PHAuthorizationStatus
    @Published private(set) var groups: [PhotoGroup] = []
    @Published private(set) var isLoading = false
    @Published private(set) var totalCount = 0
    @Published private(set) var unreviewedCount = 0

    private let reviewStore: ReviewStore
    private var allItems: [PhotoItem] = []
    private var selfieIDs: Set<String> = []
    private var isObserving = false
    private let workQueue = DispatchQueue(label: "com.realcoding.swipeclean.library", qos: .userInitiated)

    init(reviewStore: ReviewStore) {
        self.reviewStore = reviewStore
        self.status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        super.init()
    }

    deinit {
        if isObserving {
            PHPhotoLibrary.shared().unregisterChangeObserver(self)
        }
    }

    // MARK: - Permission

    var hasAccess: Bool {
        status == .authorized || status == .limited
    }

    func requestAccess() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] newStatus in
            DispatchQueue.main.async {
                guard let self else { return }
                self.status = newStatus
                if self.hasAccess {
                    self.startObserving()
                    self.load()
                }
            }
        }
    }

    func refreshStatus() {
        let current = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if current != status {
            status = current
        }
        if hasAccess {
            startObserving()
            if allItems.isEmpty {
                load()
            }
        }
    }

    private func startObserving() {
        guard !isObserving else { return }
        PHPhotoLibrary.shared().register(self)
        isObserving = true
    }

    // MARK: - Loading

    func load() {
        guard hasAccess, !isLoading else { return }
        isLoading = true

        workQueue.async { [weak self] in
            guard let self else { return }

            let options = PHFetchOptions()
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            options.includeHiddenAssets = false
            let result = PHAsset.fetchAssets(with: options)

            var items: [PhotoItem] = []
            items.reserveCapacity(result.count)
            result.enumerateObjects { asset, _, _ in
                items.append(PhotoItem(asset: asset))
            }

            let selfies = self.fetchSelfieIdentifiers()

            DispatchQueue.main.async {
                self.allItems = items
                self.selfieIDs = selfies
                self.totalCount = items.count
                self.isLoading = false
                self.rebuildGroups()
            }
        }
    }

    private func fetchSelfieIdentifiers() -> Set<String> {
        var identifiers: Set<String> = []
        let collections = PHAssetCollection.fetchAssetCollections(
            with: .smartAlbum,
            subtype: .smartAlbumSelfPortraits,
            options: nil
        )
        collections.enumerateObjects { collection, _, _ in
            let assets = PHAsset.fetchAssets(in: collection, options: nil)
            assets.enumerateObjects { asset, _, _ in
                identifiers.insert(asset.localIdentifier)
            }
        }
        return identifiers
    }

    /// Recomputes the library screen from the cached asset list. Cheap enough to
    /// call every time a deck session ends.
    func rebuildGroups() {
        let reviewed = reviewStore.keptIDs
        var built: [PhotoGroup] = []

        let screenshots = allItems.filter { $0.asset.mediaSubtypes.contains(.photoScreenshot) }
        if !screenshots.isEmpty {
            built.append(makeGroup(id: "smart.screenshots", kind: .screenshots, title: "Screenshots", items: screenshots, reviewed: reviewed))
        }

        let videos = allItems.filter { $0.isVideo }
        if !videos.isEmpty {
            built.append(makeGroup(id: "smart.videos", kind: .videos, title: "Videos", items: videos, reviewed: reviewed))
        }

        let selfies = allItems.filter { selfieIDs.contains($0.id) }
        if !selfies.isEmpty {
            built.append(makeGroup(id: "smart.selfies", kind: .selfies, title: "Selfies", items: selfies, reviewed: reviewed))
        }

        for month in monthGroups(reviewed: reviewed) {
            built.append(month)
        }

        groups = built
        unreviewedCount = allItems.reduce(into: 0) { partial, item in
            if !reviewed.contains(item.id) { partial += 1 }
        }
    }

    private func makeGroup(id: String, kind: PhotoGroup.Kind, title: String, items: [PhotoItem], reviewed: Set<String>) -> PhotoGroup {
        PhotoGroup(
            id: id,
            kind: kind,
            title: title,
            items: items,
            unreviewed: items.filter { !reviewed.contains($0.id) }
        )
    }

    private func monthGroups(reviewed: Set<String>) -> [PhotoGroup] {
        let calendar = Calendar.current
        var order: [Date] = []
        var buckets: [Date: [PhotoItem]] = [:]

        for item in allItems {
            let date = item.creationDate ?? Date(timeIntervalSince1970: 0)
            let components = calendar.dateComponents([.year, .month], from: date)
            guard let key = calendar.date(from: components) else { continue }
            if buckets[key] == nil {
                buckets[key] = []
                order.append(key)
            }
            buckets[key]?.append(item)
        }

        return order.compactMap { key in
            guard let items = buckets[key] else { return nil }
            return makeGroup(
                id: "month.\(key.timeIntervalSince1970)",
                kind: .month,
                title: PhotoLibraryService.monthFormatter.string(from: key),
                items: items,
                reviewed: reviewed
            )
        }
    }

    /// Every unreviewed asset, newest first — backs the "Review everything" entry.
    func allUnreviewedItems() -> [PhotoItem] {
        let reviewed = reviewStore.keptIDs
        return allItems.filter { !reviewed.contains($0.id) }
    }

    // MARK: - Sizes

    /// Byte size of an asset's largest resource. Slow-ish, so it is only called
    /// for photos that get swiped into the delete pile.
    static func fileSize(of asset: PHAsset) -> Int64 {
        var best: Int64 = 0
        for resource in PHAssetResource.assetResources(for: asset) {
            if let number = resource.value(forKey: "fileSize") as? NSNumber {
                best = max(best, number.int64Value)
            }
        }
        return best
    }

    // MARK: - Deletion

    /// The whole point of the app. iOS shows its own confirmation sheet here and
    /// moves the assets to Recently Deleted, where they stay for 30 days.
    func delete(items: [PhotoItem], completion: @escaping (Result<Int, Error>) -> Void) {
        guard !items.isEmpty else {
            completion(.success(0))
            return
        }
        let assets = items.map(\.asset)

        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        } completionHandler: { success, error in
            DispatchQueue.main.async {
                if success {
                    completion(.success(assets.count))
                } else if (error as NSError?)?.code == 3072 {
                    // User tapped "Don't Allow" on the system confirmation.
                    completion(.failure(CleanerError.deleteCancelled))
                } else {
                    completion(.failure(CleanerError.deleteFailed(error?.localizedDescription ?? "Photos could not delete these items.")))
                }
            }
        }
    }

    // MARK: - PHPhotoLibraryChangeObserver

    func photoLibraryDidChange(_ changeInstance: PHChange) {
        DispatchQueue.main.async { [weak self] in
            self?.load()
        }
    }

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "LLLL yyyy"
        return formatter
    }()
}
