import CoreImage

/// A CIFilter subclass wrapping the `duotone` Metal kernel, so it chains like a built-in.
nonisolated final class DuotoneFilter: CIFilter {
    var inputImage: CIImage?
    var shadow = CIColor(red: 0.12, green: 0.06, blue: 0.32)
    var highlight = CIColor(red: 1.0, green: 0.82, blue: 0.48)
    var amount: Float = 1

    /// Xcode compiles every .metal file in the target into default.metallib. The kernel is
    /// looked up from that library once and reused.
    private static let kernel: CIColorKernel? = {
        guard let url = Bundle.main.url(forResource: "default", withExtension: "metallib"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? CIColorKernel(functionName: "duotone", fromMetalLibraryData: data)
    }()

    override var outputImage: CIImage? {
        guard let inputImage else { return nil }
        guard let kernel = Self.kernel else { return inputImage }
        // Arguments map positionally onto the kernel's parameters after the sample:
        // CIColor -> float4, NSNumber -> float.
        return kernel.apply(extent: inputImage.extent,
                            arguments: [inputImage, shadow, highlight, amount])
    }
}
