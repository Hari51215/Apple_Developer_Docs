import SwiftUI
import UIKit

/// Renders one demo into a `UIImage` and shows it.
///
/// `UIGraphicsImageRenderer` is the supported way to get a drawing context on iOS. It picks
/// the pixel format and scale for the current screen, hands back an image, and flips the
/// coordinate system so y grows downward the way it does everywhere else in UIKit. The
/// `cgContext` inside the closure is an ordinary bitmap context with that flip already applied.
struct CGRenderView: View {
    let demo: Demo
    var side: CGFloat = 280

    var body: some View {
        Image(uiImage: CGRenderView.render(demo, side: side))
            .resizable()
            .aspectRatio(1, contentMode: .fit)
    }

    static func render(_ demo: Demo, side: CGFloat) -> UIImage {
        let size = CGSize(width: side, height: side)
        let format = UIGraphicsImageRendererFormat.preferred()
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { rendererContext in
            demo.draw(in: rendererContext.cgContext, size: size)
        }
    }
}
