import SwiftUI

@main
@MainActor
struct FernFictionApp: App {
    @State private var store = CatalogStore.forApp()
    private let feedback = SupabaseFeedback.forApp()

    var body: some Scene {
        WindowGroup {
            RootView(catalog: store.catalog, origin: store.origin, notice: store.notice,
                     refresh: store.canRefresh ? { await store.refresh() } : nil)
                .environment(\.feedbackSender, feedback)
                .task { await store.refresh() }
        }
    }
}
