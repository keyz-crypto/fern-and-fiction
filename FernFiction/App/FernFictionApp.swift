import SwiftUI

@main
struct FernFictionApp: App {
    @State private var catalog = Catalog.sample()

    var body: some Scene {
        WindowGroup {
            RootView(catalog: catalog)
        }
    }
}
