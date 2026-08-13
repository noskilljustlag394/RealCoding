import SwiftUI
import Photos

struct SettingsView: View {
    @EnvironmentObject private var library: PhotoLibraryService
    @EnvironmentObject private var reviewStore: ReviewStore
    @Environment(\.dismiss) private var dismiss

    @State private var showForgetConfirm = false

    var body: some View {
        NavigationStack {
            ZStack {
                BackdropView()

                ScrollView {
                    VStack(spacing: 14) {
                        summaryCard

                        if library.status == .limited {
                            limitedAccessCard
                        }

                        actionRow(
                            title: "Forget review progress",
                            subtitle: "Puts every photo back in the deck, including ones you kept.",
                            systemImage: "arrow.counterclockwise",
                            tint: Theme.accent
                        ) {
                            showForgetConfirm = true
                        }

                        actionRow(
                            title: "Reset freed counter",
                            subtitle: "Clears the running total. Your photos are untouched.",
                            systemImage: "speedometer",
                            tint: Theme.inkSoft
                        ) {
                            reviewStore.resetStats()
                        }

                        aboutCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Theme.accent)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .confirmationDialog(
                "Forget review progress?",
                isPresented: $showForgetConfirm,
                titleVisibility: .visible
            ) {
                Button("Forget", role: .destructive) {
                    reviewStore.forgetProgress()
                    library.rebuildGroups()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Photos you already decided on will show up again next time you swipe.")
            }
        }
    }

    private var summaryCard: some View {
        VStack(spacing: 10) {
            Text(ByteFormat.string(reviewStore.freedBytes))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.accent)
            Text("freed across \(reviewStore.deletedCount) deleted item\(reviewStore.deletedCount == 1 ? "" : "s")")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .panel(cornerRadius: 22, fill: Theme.card)
    }

    private var limitedAccessCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Limited access")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("SwipeClean can only see the photos you picked. Grant full access in Settings to clean your whole library.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.inkSoft)

            HStack(spacing: 10) {
                Button("Pick more photos") {
                    presentLimitedPicker()
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.accent)

                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .panel(cornerRadius: 20, fill: Theme.card)
    }

    private func actionRow(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(subtitle)
                        .font(.system(size: 13))
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(Theme.inkFaint)
                }
                Spacer()
            }
            .padding(16)
            .panel(cornerRadius: 20, fill: Theme.card)
        }
        .buttonStyle(.plain)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("How deletion works")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("SwipeClean never removes anything on its own. When you tap delete, iOS shows its own confirmation and the photos move to Recently Deleted in the Photos app, where they sit for 30 days before they are erased.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.inkFaint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .panel(cornerRadius: 20, fill: Theme.card)
    }

    private func presentLimitedPicker() {
        let scene = UIApplication.shared.connectedScenes.first { $0.activationState == .foregroundActive } as? UIWindowScene
        guard let root = scene?.keyWindow?.rootViewController else { return }
        var top = root
        while let presented = top.presentedViewController {
            top = presented
        }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top)
    }
}
