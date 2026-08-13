import UIKit
import Photos

/// Thin async wrapper over `PHImageManager` with a small in-memory cache and
/// prefetching for the cards sitting behind the top one.
final class ImageStore: @unchecked Sendable {
    static let shared = ImageStore()

    static let cardSize = CGSize(width: 1100, height: 1100)
    static let thumbSize = CGSize(width: 320, height: 320)

    private let manager = PHCachingImageManager()
    private let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 90
        return cache
    }()

    private init() {}

    func image(for asset: PHAsset, size: CGSize) async -> UIImage? {
        let key = cacheKey(asset: asset, size: size)
        if let cached = cache.object(forKey: key) { return cached }

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true

        let image: UIImage? = await withCheckedContinuation { continuation in
            var hasResumed = false
            manager.requestImage(
                for: asset,
                targetSize: size,
                contentMode: .aspectFill,
                options: options
            ) { image, info in
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                // A degraded thumbnail is followed by the real one; wait for it.
                if isDegraded && image != nil { return }
                guard !hasResumed else { return }
                hasResumed = true
                continuation.resume(returning: image)
            }
        }

        if let image {
            cache.setObject(image, forKey: key)
        }
        return image
    }

    func startCaching(_ assets: [PHAsset], size: CGSize) {
        guard !assets.isEmpty else { return }
        manager.startCachingImages(for: assets, targetSize: size, contentMode: .aspectFill, options: nil)
    }

    func stopCachingAll() {
        manager.stopCachingImagesForAllAssets()
    }

    func purge() {
        cache.removeAllObjects()
        manager.stopCachingImagesForAllAssets()
    }

    private func cacheKey(asset: PHAsset, size: CGSize) -> NSString {
        "\(asset.localIdentifier)@\(Int(size.width))x\(Int(size.height))" as NSString
    }
}
