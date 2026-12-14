import SwiftUI

@main
@MainActor
struct FernFictionApp: App {
    @State private var store = CatalogStore.forApp()

    var body: some Scene {
        WindowGroup {
            RootView(catalog: store.catalog, origin: store.origin)
                .task { await store.refresh() }
        }
    }
}
