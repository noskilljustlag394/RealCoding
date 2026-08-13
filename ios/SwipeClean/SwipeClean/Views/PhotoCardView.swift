import SwiftUI

struct PhotoCardView: View {
    let item: PhotoItem
    /// Horizontal drag of the top card, used to fade the KEEP / DELETE stamps.
    var dragWidth: CGFloat = 0
    var isTopCard: Bool = false

    private var keepOpacity: Double {
        isTopCard ? Double(min(max(dragWidth / 90, 0), 1)) : 0
    }

    private var discardOpacity: Double {
        isTopCard ? Double(min(max(-dragWidth / 90, 0), 1)) : 0
    }

    var body: some View {
        ZStack {
            AssetImageView(item: item, targetSize: ImageStore.cardSize)

            // Legibility scrim for the metadata strip.
            LinearGradient(
                colors: [.clear, .black.opacity(0.05), .black.opacity(0.72)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack {
                HStack(spacing: 8) {
                    if item.isVideo, let duration = item.durationLabel {
                        badge(systemImage: "play.fill", text: duration)
                    }
                    if item.isFavorite {
                        badge(systemImage: "heart.fill", text: "Favourite", tint: Theme.discard)
                    }
                    Spacer()
                }
                .padding(14)

                Spacer()

                HStack {
                    Text(item.dateLabel)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
            }

            stamp(text: "KEEP", tint: Theme.keep, rotation: -14, alignment: .topLeading)
                .opacity(keepOpacity)
            stamp(text: "DELETE", tint: Theme.discard, rotation: 14, alignment: .topTrailing)
                .opacity(discardOpacity)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.45), radius: 24, x: 0, y: 14)
    }

    private func badge(systemImage: String, text: String, tint: Color = .white) -> some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .bold))
            Text(text)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private func stamp(text: String, tint: Color, rotation: Double, alignment: Alignment) -> some View {
        VStack {
            HStack {
                if alignment == .topTrailing { Spacer() }
                Text(text)
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(tint, lineWidth: 4)
                    )
                    .rotationEffect(.degrees(rotation))
                if alignment == .topLeading { Spacer() }
            }
            Spacer()
        }
        .padding(26)
    }
}
