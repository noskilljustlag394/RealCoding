import SwiftUI
import Photos

/// Session state for one pass through a pile of photos.
final class DeckModel: ObservableObject {
    @Published private(set) var items: [PhotoItem]
    @Published private(set) var index: Int = 0
    @Published private(set) var marked: [PhotoItem] = []
    @Published private(set) var markedBytes: Int64 = 0
    @Published private(set) var keptCount: Int = 0

    private var history: [SwipeDecision] = []
    private var sizes: [String: Int64] = [:]
    private let reviewStore: ReviewStore
    private let sizeQueue = DispatchQueue(label: "com.realcoding.swipeclean.size", qos: .utility)

    init(items: [PhotoItem], reviewStore: ReviewStore) {
        self.items = items
        self.reviewStore = reviewStore
    }

    var current: PhotoItem? { items.indices.contains(index) ? items[index] : nil }
    var isFinished: Bool { index >= items.count }
    var canUndo: Bool { !history.isEmpty }
    var reviewedCount: Int { index }
    var progress: Double {
        guard !items.isEmpty else { return 1 }
        return Double(index) / Double(items.count)
    }

    /// The two cards stacked behind the current one.
    func upcoming() -> [PhotoItem] {
        let start = index + 1
        let end = min(index + 3, items.count)
        guard start < end else { return [] }
        return Array(items[start..<end])
    }

    func decide(keep: Bool) {
        guard let item = current else { return }
        history.append(SwipeDecision(item: item, kept: keep))

        if keep {
            keptCount += 1
            reviewStore.markKept([item.id])
        } else {
            marked.append(item)
            measure(item)
        }

        index += 1
        prefetch()
    }

    func undo() {
        guard let last = history.popLast() else { return }
        index = max(0, index - 1)

        if last.kept {
            keptCount = max(0, keptCount - 1)
            reviewStore.unmarkKept(last.item.id)
        } else {
            marked.removeAll { $0.id == last.item.id }
            markedBytes = max(0, markedBytes - (sizes[last.item.id] ?? 0))
        }
    }

    /// Called from the review sheet when a photo is rescued from the delete pile.
    func unmark(_ item: PhotoItem) {
        marked.removeAll { $0.id == item.id }
        markedBytes = max(0, markedBytes - (sizes[item.id] ?? 0))
        reviewStore.markKept([item.id])
    }

    /// Drops the delete pile after the assets have actually been removed.
    func clearMarked() {
        marked.removeAll()
        markedBytes = 0
        history.removeAll { !$0.kept }
    }

    private func measure(_ item: PhotoItem) {
        if sizes[item.id] != nil { return }
        sizeQueue.async { [weak self] in
            let bytes = PhotoLibraryService.fileSize(of: item.asset)
            DispatchQueue.main.async {
                guard let self else { return }
                // Ignore if the photo was rescued while we were measuring.
                guard self.marked.contains(where: { $0.id == item.id }) else {
                    self.sizes[item.id] = bytes
                    return
                }
                self.sizes[item.id] = bytes
                self.markedBytes += bytes
            }
        }
    }

    private func prefetch() {
        let assets = upcoming().map(\.asset)
        ImageStore.shared.startCaching(assets, size: ImageStore.cardSize)
    }
}

struct SwipeDeckView: View {
    let title: String

    @EnvironmentObject private var library: PhotoLibraryService
    @EnvironmentObject private var reviewStore: ReviewStore
    @Environment(\.dismiss) private var dismiss

    @StateObject private var model: DeckModel
    @State private var drag: CGSize = .zero
    @State private var isAnimatingOut = false
    @State private var showReview = false
    @State private var zoomedItem: PhotoItem? = nil

    /// The review store is handed in by the presenter rather than read from the
    /// environment, because the deck model needs it at init time.
    init(title: String, items: [PhotoItem], reviewStore: ReviewStore) {
        self.title = title
        _model = StateObject(wrappedValue: DeckModel(items: items, reviewStore: reviewStore))
    }

    var body: some View {
        ZStack {
            BackdropView()

            VStack(spacing: 0) {
                header

                if model.isFinished {
                    FinishedDeckView(
                        markedCount: model.marked.count,
                        markedBytes: model.markedBytes,
                        keptCount: model.keptCount,
                        onReview: { showReview = true },
                        onClose: { dismiss() }
                    )
                } else {
                    deck
                    controls
                }
            }
        }
        .sheet(isPresented: $showReview) {
            ReviewView(model: model)
                .environmentObject(library)
                .environmentObject(reviewStore)
        }
        .fullScreenCover(item: $zoomedItem) { item in
            ZoomedPhotoView(item: item)
        }
        .onDisappear {
            ImageStore.shared.stopCachingAll()
            library.rebuildGroups()
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .frame(width: 38, height: 38)
                        .panel(cornerRadius: 19, fill: Theme.card)
                }

                Spacer()

                VStack(spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("\(min(model.reviewedCount + 1, model.items.count)) of \(model.items.count)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.inkFaint)
                }

                Spacer()

                Button {
                    Haptics.undo()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                        model.undo()
                    }
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(model.canUndo ? Theme.inkSoft : Theme.inkFaint.opacity(0.4))
                        .frame(width: 38, height: 38)
                        .panel(cornerRadius: 19, fill: Theme.card)
                }
                .disabled(!model.canUndo)
            }

            ProgressView(value: model.progress)
                .tint(Theme.accent)

            if !model.marked.isEmpty {
                Button {
                    showReview = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("\(model.marked.count) marked · \(ByteFormat.string(model.markedBytes))")
                            .font(.system(size: 13, weight: .semibold))
                        Spacer()
                        Text("Review")
                            .font(.system(size: 13, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(Theme.discard)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .panel(cornerRadius: 14, fill: Theme.discard.opacity(0.12))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private var deck: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(Array(model.upcoming().enumerated().reversed()), id: \.element.id) { offset, item in
                    PhotoCardView(item: item)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .scaleEffect(1 - CGFloat(offset + 1) * 0.04)
                        .offset(y: CGFloat(offset + 1) * 12)
                        .opacity(offset == 0 ? 1 : 0.7)
                }

                if let current = model.current {
                    PhotoCardView(item: current, dragWidth: drag.width, isTopCard: true)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .offset(drag)
                        .rotationEffect(.degrees(Double(drag.width / 18)), anchor: .bottom)
                        .gesture(dragGesture)
                        .onTapGesture { zoomedItem = current }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .padding(.horizontal, 20)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard !isAnimatingOut else { return }
                drag = value.translation
            }
            .onEnded { value in
                guard !isAnimatingOut else { return }
                let threshold: CGFloat = 110
                if value.translation.width > threshold {
                    commit(keep: true)
                } else if value.translation.width < -threshold {
                    commit(keep: false)
                } else {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                        drag = .zero
                    }
                }
            }
    }

    private var controls: some View {
        HStack(spacing: 18) {
            circleButton(systemImage: "trash.fill", tint: Theme.discard, size: 68) {
                commit(keep: false)
            }

            circleButton(systemImage: "arrow.uturn.backward", tint: Theme.inkSoft, size: 52) {
                Haptics.undo()
                withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                    model.undo()
                }
            }
            .disabled(!model.canUndo)
            .opacity(model.canUndo ? 1 : 0.35)

            circleButton(systemImage: "heart.fill", tint: Theme.keep, size: 68) {
                commit(keep: true)
            }
        }
        .padding(.top, 18)
        .padding(.bottom, 24)
    }

    private func circleButton(systemImage: String, tint: Color, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(
                    Circle().fill(Theme.cardRaised)
                )
                .overlay(
                    Circle().stroke(tint.opacity(0.35), lineWidth: 1.5)
                )
        }
    }

    /// Flings the top card off-screen, then records the decision.
    private func commit(keep: Bool) {
        guard model.current != nil, !isAnimatingOut else { return }
        isAnimatingOut = true
        Haptics.commit()

        withAnimation(.easeOut(duration: 0.26)) {
            drag = CGSize(width: keep ? 640 : -640, height: -60)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            model.decide(keep: keep)
            drag = .zero
            isAnimatingOut = false
        }
    }
}

private struct FinishedDeckView: View {
    let markedCount: Int
    let markedBytes: Int64
    let keptCount: Int
    let onReview: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer()

            Image(systemName: markedCount > 0 ? "trash.circle.fill" : "checkmark.circle.fill")
                .font(.system(size: 68, weight: .light))
                .foregroundStyle(markedCount > 0 ? Theme.discard : Theme.keep)

            Text(markedCount > 0 ? "Pile sorted" : "All clear")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.ink)

            Text(markedCount > 0
                 ? "\(markedCount) marked for deletion · \(ByteFormat.string(markedBytes)) to free\n\(keptCount) kept"
                 : "You kept all \(keptCount) of them.")
                .font(.system(size: 15))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.inkSoft)

            Spacer()

            VStack(spacing: 12) {
                if markedCount > 0 {
                    Button(action: onReview) {
                        Text("Review \(markedCount) before deleting")
                            .primaryButtonLabel()
                    }
                }

                Button(action: onClose) {
                    Text(markedCount > 0 ? "Not now" : "Done")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 30)
        }
    }
}
