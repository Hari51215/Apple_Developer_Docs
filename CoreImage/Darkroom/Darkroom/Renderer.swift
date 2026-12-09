import CoreImage
import CoreImage.CIFilterBuiltins

/// The one CIContext the whole app renders through.
///
/// A context owns the compiled GPU programs and the intermediate-buffer cache. Creating one
/// per render throws all of that away, so it lives here for the lifetime of the process.
enum Renderer {
    static let context = CIContext(options: [.name: "Darkroom"])

    /// Turns a recipe into pixels. This is the moment the filter graph actually runs.
    static func cgImage(_ image: CIImage) -> CGImage? {
        guard !image.extent.isInfinite, !image.extent.isEmpty else { return nil }
        return context.createCGImage(image, from: image.extent)
    }

    /// Scales so the longest side is at most `maxSide`, and moves the origin to (0, 0).
    static func downsampled(_ image: CIImage, maxSide: CGFloat) -> CIImage {
        let origin = image.transformed(by: CGAffineTransform(translationX: -image.extent.minX,
                                                             y: -image.extent.minY))
        let longest = max(origin.extent.width, origin.extent.height)
        guard longest > maxSide else { return origin }

        let scale = CIFilter.lanczosScaleTransform()
        scale.inputImage = origin
        scale.scale = Float(maxSide / longest)
        scale.aspectRatio = 1
        return scale.outputImage ?? origin
    }
}
