import SwiftUI
import Photos

struct RootView: View {
    @EnvironmentObject private var library: PhotoLibraryService
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            BackdropView()

            if library.hasAccess {
                LibraryView()
            } else {
                PermissionView()
            }
        }
        .onAppear { library.refreshStatus() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { library.refreshStatus() }
        }
    }
}
