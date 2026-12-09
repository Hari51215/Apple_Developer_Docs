import CoreImage
import CoreImage.CIFilterBuiltins

/// Every slider and toggle on the Edit tab. The pipeline is a pure function of these values.
struct EditSettings: Equatable {
    var autoEnhance = false
    var exposure: Float = 0          // EV stops, -2...2
    var vibrance: Float = 0          // -1...1
    var look: Look = .none
    var duotone: Float = 0           // custom Metal kernel, 0...1
    var blurRadius: Float = 0        // 0...40
    var clampBeforeBlur = true
    var vignette: Float = 0          // 0...2

    enum Look: String, CaseIterable, Identifiable {
        case none = "None", chrome = "Chrome", fade = "Fade", noir = "Noir", instant = "Instant"
        var id: String { rawValue }

        var filter: CIFilter? {
            switch self {
            case .none: nil
            case .chrome: CIFilter.photoEffectChrome()
            case .fade: CIFilter.photoEffectFade()
            case .noir: CIFilter.photoEffectNoir()
            case .instant: CIFilter.photoEffectInstant()
            }
        }
    }
}

enum FilterPipeline {
    /// Builds the recipe. Nothing here touches a pixel: each step only wraps the previous
    /// CIImage in another node, and the CIContext compiles the whole chain at render time.
    static func apply(_ settings: EditSettings, to source: CIImage) -> CIImage {
        var image = source

        if settings.autoEnhance {
            // Red-eye is off so every returned filter is a global adjustment, not one tied
            // to pixel coordinates in this particular image.
            let filters = image.autoAdjustmentFilters(options: [.redEye: false])
            for filter in filters {
                filter.setValue(image, forKey: kCIInputImageKey)
                image = filter.outputImage ?? image
            }
        }

        if settings.exposure != 0 {
            let exposure = CIFilter.exposureAdjust()
            exposure.inputImage = image
            exposure.ev = settings.exposure
            image = exposure.outputImage ?? image
        }

        if settings.vibrance != 0 {
            let vibrance = CIFilter.vibrance()
            vibrance.inputImage = image
            vibrance.amount = settings.vibrance
            image = vibrance.outputImage ?? image
        }

        if let look = settings.look.filter {
            look.setValue(image, forKey: kCIInputImageKey)
            image = look.outputImage ?? image
        }

        if settings.duotone > 0 {
            let duotone = DuotoneFilter()
            duotone.inputImage = image
            duotone.amount = settings.duotone
            image = duotone.outputImage ?? image
        }

        if settings.blurRadius > 0 {
            image = blur(image, radius: settings.blurRadius, clamp: settings.clampBeforeBlur)
        }

        if settings.vignette > 0 {
            let vignette = CIFilter.vignette()
            vignette.inputImage = image
            vignette.intensity = settings.vignette
            vignette.radius = 2
            image = vignette.outputImage ?? image
        }

        return image
    }

    /// A blur reads pixels outside the image. Unclamped, those pixels are transparent, so the
    /// edges fade and the extent grows. Clamping repeats the edge pixels out to infinity, and
    /// the crop brings the extent back to the original rectangle.
    private static func blur(_ image: CIImage, radius: Float, clamp: Bool) -> CIImage {
        let blur = CIFilter.gaussianBlur()
        blur.radius = radius
        blur.inputImage = clamp ? image.clampedToExtent() : image
        guard let output = blur.outputImage else { return image }
        return clamp ? output.cropped(to: image.extent) : output
    }
}
