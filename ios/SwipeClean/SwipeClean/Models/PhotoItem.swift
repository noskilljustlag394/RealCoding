import Foundation
import Photos

/// A single reviewable asset. Wraps `PHAsset` so views can stay value-typed.
struct PhotoItem: Identifiable, Equatable {
    let asset: PHAsset

    var id: String { asset.localIdentifier }
    var isVideo: Bool { asset.mediaType == .video }
    var creationDate: Date? { asset.creationDate }
    var duration: TimeInterval { asset.duration }
    var isFavorite: Bool { asset.isFavorite }

    var durationLabel: String? {
        guard isVideo, duration > 0 else { return nil }
        let total = Int(duration.rounded())
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    var dateLabel: String {
        guard let date = creationDate else { return "Unknown date" }
        return PhotoItem.dateFormatter.string(from: date)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM yyyy · HH:mm"
        return formatter
    }()

    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool {
        lhs.id == rhs.id
    }
}

/// One decision made in the deck, kept so it can be undone.
struct SwipeDecision {
    let item: PhotoItem
    let kept: Bool
}
