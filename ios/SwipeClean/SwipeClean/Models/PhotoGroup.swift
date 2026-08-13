import Foundation

/// A bucket of photos presented on the library screen — a month, or a smart pile
/// like screenshots and videos.
struct PhotoGroup: Identifiable {
    enum Kind {
        case month
        case screenshots
        case videos
        case selfies
    }

    let id: String
    let kind: Kind
    let title: String
    let items: [PhotoItem]
    /// Items in this group that have not been reviewed yet.
    let unreviewed: [PhotoItem]

    var count: Int { items.count }
    var remaining: Int { unreviewed.count }
    var isFinished: Bool { unreviewed.isEmpty }

    var progress: Double {
        guard count > 0 else { return 1 }
        return Double(count - remaining) / Double(count)
    }

    var systemImage: String {
        switch kind {
        case .month: return "calendar"
        case .screenshots: return "iphone"
        case .videos: return "video.fill"
        case .selfies: return "person.crop.square"
        }
    }

    var subtitle: String {
        if isFinished {
            return "\(count) reviewed"
        }
        return "\(remaining) left of \(count)"
    }
}
