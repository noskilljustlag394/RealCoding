import SwiftUI
import Photos

/// Last stop before anything leaves the device. Shows the delete pile as a grid,
/// lets you rescue photos, then hands the batch to PhotoKit.
struct ReviewView: View {
    @ObservedObject var model: DeckModel

    @EnvironmentObject private var library: PhotoLibraryService
    @EnvironmentObject private var reviewStore: ReviewStore
    @Environment(\.dismiss) private var dismiss

    @State private var isDeleting = false
    @State private var showConfirm = false
    @State private var errorMessage: String? = nil
    @State private var zoomedItem: PhotoItem? = nil

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                BackdropView()

                if model.marked.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: 0) {
                        ScrollView {
                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(model.marked) { item in
                                    cell(item)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                            .padding(.bottom, 20)
                        }

                        footer
                    }
                }
            }
            .navigationTitle("Delete pile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .fullScreenCover(item: $zoomedItem) { item in
            ZoomedPhotoView(item: item)
        }
        .confirmationDialog(
            "Delete \(model.marked.count) item\(model.marked.count == 1 ? "" : "s")?",
            isPresented: $showConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { performDelete() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They move to Recently Deleted in Photos and are erased for good after 30 days.")
        }
        .alert("Couldn't delete", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Pieces

    private func cell(_ item: PhotoItem) -> some View {
        ZStack(alignment: .topTrailing) {
            AssetImageView(item: item, targetSize: ImageStore.thumbSize)
                .aspectRatio(1, contentMode: .fill)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .onTapGesture { zoomedItem = item }

            Button {
                Haptics.undo()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    model.unmark(item)
                }
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(.black.opacity(0.55)))
            }
            .padding(6)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.discard.opacity(0.6), lineWidth: 1.5)
        )
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Text("Tap a photo to view it, or the arrow to rescue it.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.inkFaint)

            Button {
                showConfirm = true
            } label: {
                HStack(spacing: 8) {
                    if isDeleting {
                        ProgressView().tint(.black)
                    } else {
                        Image(systemName: "trash.fill")
                    }
                    Text(isDeleting
                         ? "Deleting…"
                         : "Delete \(model.marked.count) · free \(ByteFormat.string(model.markedBytes))")
                }
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.black)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    RoundedRectangle(cornerRadius: 27, style: .continuous)
                        .fill(Theme.discard)
                )
            }
            .disabled(isDeleting)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 20)
        .background(.ultraThinMaterial)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(Theme.inkFaint)
            Text("Delete pile is empty")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("Swipe left on a photo to add it here.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkFaint)
        }
    }

    private func performDelete() {
        let batch = model.marked
        let bytes = model.markedBytes
        guard !batch.isEmpty else { return }

        isDeleting = true
        library.delete(items: batch) { result in
            isDeleting = false
            switch result {
            case .success(let count):
                Haptics.success()
                reviewStore.recordDeletion(count: count, bytes: bytes)
                model.clearMarked()
                dismiss()
            case .failure(let error):
                Haptics.warning()
                if let cleanerError = error as? CleanerError, case .deleteCancelled = cleanerError {
                    // Nothing to report — the user backed out of the system sheet.
                    return
                }
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// Full-screen viewer with pinch-to-zoom.
struct ZoomedPhotoView: View {
    let item: PhotoItem
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            AssetImageView(item: item, targetSize: ImageStore.cardSize, contentMode: .fit)
                .scaleEffect(scale)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in
                            scale = min(max(lastScale * value.magnification, 1), 5)
                        }
                        .onEnded { _ in
                            lastScale = scale
                        }
                )
                .onTapGesture(count: 2) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        scale = scale > 1 ? 1 : 2.5
                        lastScale = scale
                    }
                }

            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(.black.opacity(0.5)))
                    }
                    .padding(16)
                }
                Spacer()
                Text(item.dateLabel)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.bottom, 24)
            }
        }
    }
}
