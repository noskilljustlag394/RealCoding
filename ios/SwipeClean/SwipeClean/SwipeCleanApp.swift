import SwiftUI

@main
struct SwipeCleanApp: App {
    @StateObject private var reviewStore = ReviewStore()
    @StateObject private var library: PhotoLibraryService

    init() {
        let store = ReviewStore()
        _reviewStore = StateObject(wrappedValue: store)
        _library = StateObject(wrappedValue: PhotoLibraryService(reviewStore: store))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(reviewStore)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}
