import SwiftUI
import Photos

struct LibraryView: View {
    @EnvironmentObject private var library: PhotoLibraryService
    @EnvironmentObject private var reviewStore: ReviewStore

    @State private var deckSource: DeckSource? = nil
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    statsHeader

                    if library.isLoading && library.groups.isEmpty {
                        loadingState
                    } else if library.groups.isEmpty {
                        emptyState
                    } else {
                        reviewEverythingButton
                        groupList
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
            .background(BackdropView())
            .navigationTitle("SwipeClean")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .fullScreenCover(item: $deckSource) { source in
                SwipeDeckView(title: source.title, items: source.items, reviewStore: reviewStore)
                    .environmentObject(library)
                    .environmentObject(reviewStore)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(library)
                    .environmentObject(reviewStore)
            }
            .onAppear { library.rebuildGroups() }
        }
    }

    // MARK: - Sections

    private var statsHeader: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                statTile(
                    value: ByteFormat.string(reviewStore.freedBytes),
                    label: "Freed so far",
                    tint: Theme.accent
                )
                statTile(
                    value: "\(reviewStore.deletedCount)",
                    label: "Photos deleted",
                    tint: Theme.discard
                )
            }

            HStack {
                Image(systemName: "photo.stack")
                    .foregroundStyle(Theme.inkFaint)
                Text("\(library.unreviewedCount) left to review")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.inkSoft)
                Spacer()
                Text("\(library.totalCount) total")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .panel(cornerRadius: 16, fill: Theme.card)
        }
        .padding(.top, 8)
    }

    private func statTile(value: String, label: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(value)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .panel(cornerRadius: 20)
    }

    private var reviewEverythingButton: some View {
        Button {
            let items = library.allUnreviewedItems()
            guard !items.isEmpty else { return }
            deckSource = DeckSource(title: "All photos", items: items)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "rectangle.stack.badge.play")
                    .font(.system(size: 20, weight: .semibold))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Start swiping")
                        .font(.system(size: 17, weight: .semibold))
                    Text("Everything you haven't seen yet, newest first")
                        .font(.system(size: 13))
                        .opacity(0.7)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .opacity(0.6)
            }
            .foregroundStyle(Color.black)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.accent)
            )
        }
        .disabled(library.unreviewedCount == 0)
        .opacity(library.unreviewedCount == 0 ? 0.4 : 1)
    }

    private var groupList: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Or pick a pile")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
                Spacer()
            }
            .padding(.top, 6)

            ForEach(library.groups) { group in
                Button {
                    let items = group.unreviewed.isEmpty ? group.items : group.unreviewed
                    guard !items.isEmpty else { return }
                    deckSource = DeckSource(title: group.title, items: items)
                } label: {
                    GroupRow(group: group)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(Theme.accent)
            Text("Reading your library…")
                .font(.system(size: 14))
                .foregroundStyle(Theme.inkFaint)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(Theme.accent)
            Text("Nothing to clean")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("No photos found in the albums SwipeClean can see.")
                .font(.system(size: 14))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.inkFaint)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 70)
    }
}

/// Identifiable payload so the deck can be presented from a single state value.
struct DeckSource: Identifiable {
    let id = UUID()
    let title: String
    let items: [PhotoItem]
}

private struct GroupRow: View {
    let group: PhotoGroup

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.card)
                if let preview = group.unreviewed.first ?? group.items.first {
                    AssetImageView(item: preview, targetSize: ImageStore.thumbSize)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: group.systemImage)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Text(group.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                }
                Text(group.subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.inkFaint)

                ProgressView(value: group.progress)
                    .tint(group.isFinished ? Theme.keep : Theme.accent)
                    .scaleEffect(x: 1, y: 0.6, anchor: .center)
            }

            Spacer(minLength: 4)

            if group.isFinished {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Theme.keep)
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .padding(12)
        .panel(cornerRadius: 20, fill: Theme.card)
    }
}
