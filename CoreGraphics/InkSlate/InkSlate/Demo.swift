import CoreGraphics
import Foundation

/// One entry in the gallery.
///
/// Every case owns a title, a caption, and a drawing function that receives a bare
/// `CGContext` plus the size it is expected to fill. Nothing else in the app knows
/// anything about Core Graphics, so each drawing function can be read on its own.
enum Demo: String, CaseIterable, Identifiable {
    case strokeAndFill
    case windingRules
    case lineAttributes
    case transforms
    case clipping
    case gradients
    case shading
    case pattern
    case blendModes
    case shadows
    case rawBitmap
    case imageMask
    case textClip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .strokeAndFill:  return "Paths: stroke and fill"
        case .windingRules:   return "Winding rules"
        case .lineAttributes: return "Caps, joins, dashes"
        case .transforms:     return "The transform stack"
        case .clipping:       return "Clipping"
        case .gradients:      return "Gradients"
        case .shading:        return "Shading with a function"
        case .pattern:        return "Stencil patterns"
        case .blendModes:     return "Blend modes"
        case .shadows:        return "Shadows and transparency layers"
        case .rawBitmap:      return "An image from raw bytes"
        case .imageMask:      return "Image masks"
        case .textClip:       return "Glyphs as a clip path"
        }
    }

    var caption: String {
        switch self {
        case .strokeAndFill:
            return "One path can hold several subpaths. Filling and stroking are two separate "
                 + "operations over the same geometry, and each one consumes the current path."
        case .windingRules:
            return "The same two circles, filled twice. Nonzero counts crossings with direction, "
                 + "so the inner circle stays solid. Even-odd just counts them, so it punches a hole."
        case .lineAttributes:
            return "Line width, cap style, join style, miter limit and the dash pattern all live "
                 + "in the graphics state, not in the path."
        case .transforms:
            return "Each square is the same rectangle drawn under a different current transformation "
                 + "matrix, with save and restore keeping the changes from accumulating."
        case .clipping:
            return "Adding a path and calling clip intersects it with whatever clip is already in "
                 + "effect. Clips only ever shrink, which is why they are kept on the state stack."
        case .gradients:
            return "An axial gradient runs between two points; a radial one runs between two circles. "
                 + "The draw options decide whether the end colors extend past their stops."
        case .shading:
            return "A shading asks a callback for a color at every position along its axis, so the "
                 + "ramp can be any shape at all instead of a list of stops."
        case .pattern:
            return "An uncolored pattern is a stencil: the cell callback draws shapes with no color "
                 + "of its own, and the fill color supplied at paint time decides how it looks."
        case .blendModes:
            return "Each circle is the same color over the same backdrop. Only the blend mode in "
                 + "effect at draw time differs."
        case .shadows:
            return "A shadow applies to every drawing operation until it is cleared. Wrapping a group "
                 + "in a transparency layer makes the whole group cast one shadow instead of three."
        case .rawBitmap:
            return "Eight by eight pixels written as bytes, turned into an image, then scaled up with "
                 + "interpolation switched off so the samples stay visible."
        case .imageMask:
            return "A mask is a grayscale image used as a stencil for paint. Black lets color through, "
                 + "white blocks it, and the values between give partial coverage."
        case .textClip:
            return "Setting the text drawing mode to clip turns the glyph outlines into a clipping path, "
                 + "so the gradient drawn afterwards only lands inside the letters."
        }
    }

    func draw(in context: CGContext, size: CGSize) {
        switch self {
        case .strokeAndFill:  drawStrokeAndFill(in: context, size: size)
        case .windingRules:   drawWindingRules(in: context, size: size)
        case .lineAttributes: drawLineAttributes(in: context, size: size)
        case .transforms:     drawTransforms(in: context, size: size)
        case .clipping:       drawClipping(in: context, size: size)
        case .gradients:      drawGradients(in: context, size: size)
        case .shading:        drawShading(in: context, size: size)
        case .pattern:        drawPattern(in: context, size: size)
        case .blendModes:     drawBlendModes(in: context, size: size)
        case .shadows:        drawShadows(in: context, size: size)
        case .rawBitmap:      drawRawBitmap(in: context, size: size)
        case .imageMask:      drawImageMask(in: context, size: size)
        case .textClip:       drawTextClip(in: context, size: size)
        }
    }
}

/// Shared palette, built once. A color space is not free to create, and rebuilding one
/// inside a drawing loop is a classic way to make simple drawing code slow.
enum Palette {
    static let space = CGColorSpaceCreateDeviceRGB()
    static let ink      = CGColor(red: 0.10, green: 0.11, blue: 0.16, alpha: 1)
    static let paper    = CGColor(red: 0.97, green: 0.96, blue: 0.93, alpha: 1)
    static let coral    = CGColor(red: 0.93, green: 0.35, blue: 0.33, alpha: 1)
    static let teal     = CGColor(red: 0.13, green: 0.60, blue: 0.60, alpha: 1)
    static let amber    = CGColor(red: 0.96, green: 0.70, blue: 0.19, alpha: 1)
    static let indigo   = CGColor(red: 0.29, green: 0.31, blue: 0.68, alpha: 1)
}

/// Fills the whole canvas so every demo starts from the same backdrop.
func paintBackground(in context: CGContext, size: CGSize) {
    context.setFillColor(Palette.paper)
    context.fill(CGRect(origin: .zero, size: size))
}
