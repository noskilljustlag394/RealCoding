import SwiftUI

enum Theme {
    static let accent = Color(red: 0.13, green: 0.78, blue: 0.72)
    static let keep = Color(red: 0.16, green: 0.82, blue: 0.53)
    static let discard = Color(red: 0.98, green: 0.29, blue: 0.38)

    static let ink = Color.white
    static let inkSoft = Color.white.opacity(0.62)
    static let inkFaint = Color.white.opacity(0.38)

    static let card = Color(red: 0.10, green: 0.11, blue: 0.14)
    static let cardRaised = Color(red: 0.14, green: 0.15, blue: 0.19)
    static let hairline = Color.white.opacity(0.10)

    static let background = LinearGradient(
        colors: [
            Color(red: 0.04, green: 0.05, blue: 0.07),
            Color(red: 0.06, green: 0.07, blue: 0.11),
            Color(red: 0.04, green: 0.06, blue: 0.09)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    static let cardRadius: CGFloat = 28
}

/// Full-bleed app background, used behind every screen.
struct BackdropView: View {
    var body: some View {
        ZStack {
            Theme.background
            RadialGradient(
                colors: [Theme.accent.opacity(0.16), .clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 480
            )
            RadialGradient(
                colors: [Theme.discard.opacity(0.10), .clear],
                center: .bottomTrailing,
                startRadius: 10,
                endRadius: 460
            )
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Standard raised panel treatment used for cards, rows and pills.
    func panel(cornerRadius: CGFloat = 20, fill: Color = Theme.cardRaised) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(fill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }
}

enum ByteFormat {
    static func string(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "0 MB" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = bytes < 1_000_000 ? [.useKB] : [.useMB, .useGB]
        formatter.countStyle = .file
        formatter.allowsNonnumericFormatting = false
        return formatter.string(fromByteCount: bytes)
    }
}
