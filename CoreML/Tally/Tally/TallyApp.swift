import SwiftUI

@main
struct TallyApp: App {
    @State private var store = ModelStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .task { await store.load() }
        }
    }
}
