import SwiftUI

@main
struct PinpointApp: App {
    @State private var model = LocationModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
        }
    }
}
