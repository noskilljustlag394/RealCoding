import SwiftUI
import Photos

/// Loads and displays one asset, fading in when the full-quality image lands.
struct AssetImageView: View {
    let item: PhotoItem
    var targetSize: CGSize = ImageStore.cardSize
    var contentMode: ContentMode = .fill

    @State private var image: UIImage? = nil

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .transition(.opacity)
            } else {
                ProgressView()
                    .tint(Theme.inkFaint)
            }
        }
        .animation(.easeOut(duration: 0.18), value: image != nil)
        .task(id: item.id) {
            let loaded = await ImageStore.shared.image(for: item.asset, size: targetSize)
            if !Task.isCancelled {
                image = loaded
            }
        }
    }
}
