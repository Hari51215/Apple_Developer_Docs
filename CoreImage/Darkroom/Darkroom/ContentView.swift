import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Edit", systemImage: "slider.horizontal.3") {
                EditView()
            }
            Tab("Generate", systemImage: "qrcode") {
                GenerateView()
            }
            Tab("Detect", systemImage: "viewfinder") {
                DetectView()
            }
        }
    }
}

/// Shows a rendered CGImage, or a placeholder when there is nothing to show yet.
struct RenderedImage: View {
    let image: CGImage?
    var placeholder = "Pick a photo to start"

    var body: some View {
        if let image {
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFit()
        } else {
            ContentUnavailableView(placeholder, systemImage: "photo")
        }
    }
}
