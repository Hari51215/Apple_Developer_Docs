import SwiftUI

@main
struct DarkroomApp: App {
    @State private var model = PhotoModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
        }
    }
}
