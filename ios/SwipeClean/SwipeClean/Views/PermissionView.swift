import SwiftUI
import Photos

struct PermissionView: View {
    @EnvironmentObject private var library: PhotoLibraryService

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            ZStack {
                cardStub(rotation: -10, offset: -26, opacity: 0.35)
                cardStub(rotation: 7, offset: 14, opacity: 0.55)
                cardStub(rotation: 0, offset: 0, opacity: 1)
            }
            .frame(height: 210)

            Text("SwipeClean")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.ink)
                .padding(.top, 44)

            Text("Swipe left to bin it, right to keep it.\nClear years of camera roll in minutes.")
                .font(.system(size: 16, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.inkSoft)
                .padding(.top, 10)

            Spacer()

            VStack(spacing: 14) {
                if library.status == .denied || library.status == .restricted {
                    Text("Photo access is off. Turn it on in Settings → SwipeClean → Photos → Full Access.")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.inkFaint)
                        .padding(.horizontal, 24)

                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Text("Open Settings")
                            .primaryButtonLabel()
                    }
                } else {
                    Button {
                        library.requestAccess()
                    } label: {
                        Text("Allow photo access")
                            .primaryButtonLabel()
                    }

                    Text("Deleted photos go to Recently Deleted, so nothing is gone for 30 days.")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.inkFaint)
                        .padding(.horizontal, 32)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    private func cardStub(rotation: Double, offset: CGFloat, opacity: Double) -> some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Theme.cardRaised)
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .overlay(
                Image(systemName: "photo")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(Theme.inkFaint)
                    .opacity(opacity)
            )
            .frame(width: 150, height: 200)
            .rotationEffect(.degrees(rotation))
            .offset(x: offset)
            .opacity(opacity)
    }
}

extension View {
    func primaryButtonLabel() -> some View {
        font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Color.black)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 27, style: .continuous)
                    .fill(Theme.accent)
            )
    }
}
