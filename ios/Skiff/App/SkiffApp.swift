import SwiftUI

@main
@MainActor
struct SkiffApp: App {
    @State private var library: LibraryStore
    @State private var store: BrowserStore
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let library = LibraryStore()
        _library = State(initialValue: library)
        _store = State(initialValue: BrowserStore(library: library))
    }

    var body: some Scene {
        WindowGroup {
            BrowserView()
                .environment(store)
                .environment(library)
                .onOpenURL { url in
                    store.open(url, inNewTab: true)
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { store.saveSession() }
        }
    }
}
