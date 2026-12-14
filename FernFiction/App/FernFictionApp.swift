import SwiftUI

@main
@MainActor
struct FernFictionApp: App {
    @State private var store = CatalogStore.forApp()

    var body: some Scene {
        WindowGroup {
            // Prototype hook: `-screen cabin3d -cabin mystery|romance` shows one 3D cabin instead of the app.
            if UserDefaults.standard.string(forKey: "screen") == "cabin3d" {
                CabinPrototypeView(genre: Genre(rawValue: UserDefaults.standard.string(forKey: "cabin") ?? "")
                    ?? .mystery)
            } else {
                RootView(catalog: store.catalog, origin: store.origin, notice: store.notice,
                         refresh: store.canRefresh ? { await store.refresh() } : nil)
                    .task { await store.refresh() }
            }
        }
    }
}
