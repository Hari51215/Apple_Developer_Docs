import CoreGraphics
import CoreText
import Foundation

// MARK: - Images and glyphs

/// Builds an 8x8 image out of bytes, then blows it up with interpolation off.
func drawRawBitmap(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    let side = 8
    let bytesPerRow = side * 4
    var pixels = [UInt8](repeating: 0, count: bytesPerRow * side)

    // Row 0 is the top row of the finished image. Values are premultiplied, so a
    // half-transparent pixel has to have its color components halved as well.
    for row in 0..<side {
        for column in 0..<side {
            let offset = row * bytesPerRow + column * 4
            let onDiagonal = row == column || row + column == side - 1
            let alpha: UInt8 = onDiagonal ? 255 : 200
            let red: UInt8 = onDiagonal ? 240 : UInt8(30 + column * 24)
            let green: UInt8 = onDiagonal ? 90 : UInt8(90 + row * 16)
            let blue: UInt8 = onDiagonal ? 70 : 170
            pixels[offset + 0] = UInt8(Int(red) * Int(alpha) / 255)
            pixels[offset + 1] = UInt8(Int(green) * Int(alpha) / 255)
            pixels[offset + 2] = UInt8(Int(blue) * Int(alpha) / 255)
            pixels[offset + 3] = alpha
        }
    }

    // `makeImage()` copies the buffer, so the pointer does not have to outlive this call.
    let image: CGImage? = pixels.withUnsafeMutableBytes { buffer in
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let bitmap = CGContext(data: buffer.baseAddress,
                                     width: side, height: side,
                                     bitsPerComponent: 8,
                                     bytesPerRow: bytesPerRow,
                                     space: Palette.space,
                                     bitmapInfo: info) else { return nil }
        return bitmap.makeImage()
    }
    guard let image else { return }

    let frame = CGRect(x: 30, y: 30, width: size.width - 60, height: size.height - 60)
    context.saveGState()
    context.interpolationQuality = .none   // show the samples instead of smoothing them
    drawUpright(image, in: frame, context: context)
    context.restoreGState()

    context.setStrokeColor(Palette.ink)
    context.setLineWidth(2)
    context.stroke(frame)
}

/// A grayscale stencil used as a mask for solid paint, and the same mask applied to an image.
func drawImageMask(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    let side = 64
    var gray = [UInt8](repeating: 255, count: side * side)
    let centre = Double(side) / 2
    for row in 0..<side {
        for column in 0..<side {
            let distance = hypot(Double(row) - centre, Double(column) - centre)
            // 0 lets paint through, 255 blocks it; the ramp in between gives soft edges.
            let value = min(255, max(0, (distance - 10) * 12))
            gray[row * side + column] = UInt8(value)
        }
    }

    guard let provider = CGDataProvider(data: Data(gray) as CFData),
          let mask = CGImage(maskWidth: side, height: side,
                             bitsPerComponent: 8, bitsPerPixel: 8,
                             bytesPerRow: side,
                             provider: provider,
                             decode: nil,
                             shouldInterpolate: true) else { return }

    // Clipping to a mask means later paint is filtered through it.
    let left = CGRect(x: 20, y: 60, width: 110, height: 110)
    context.saveGState()
    context.clip(to: left, mask: mask)
    context.setFillColor(Palette.coral)
    context.fill(left)
    context.restoreGState()

    let right = CGRect(x: 150, y: 60, width: 110, height: 110)
    context.saveGState()
    context.clip(to: right, mask: mask)
    guard let ramp = CGGradient(colorsSpace: Palette.space,
                                colors: [Palette.indigo, Palette.amber] as CFArray,
                                locations: [0, 1]) else {
        context.restoreGState()
        return
    }
    context.drawLinearGradient(ramp,
                               start: CGPoint(x: right.minX, y: right.minY),
                               end: CGPoint(x: right.maxX, y: right.maxY),
                               options: [])
    context.restoreGState()
}

/// Glyph outlines turned into a clipping path, then a gradient poured through them.
func drawTextClip(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, 52, nil)
    // Core Text's own attribute key, so this file never has to reach into UIKit.
    let fontKey = kCTFontAttributeName as NSAttributedString.Key
    let line = CTLineCreateWithAttributedString(
        NSAttributedString(string: "QUARTZ", attributes: [fontKey: font]))

    context.saveGState()
    // Core Text expects the y axis to point up, which is the opposite of what a UIKit
    // image renderer hands you, so the whole block is drawn in a flipped space.
    context.translateBy(x: 0, y: size.height)
    context.scaleBy(x: 1, y: -1)
    context.textMatrix = .identity
    context.setTextDrawingMode(.clip)
    context.textPosition = CGPoint(x: 22, y: size.height / 2 - 18)
    CTLineDraw(line, context)

    guard let ramp = CGGradient(colorsSpace: Palette.space,
                                colors: [Palette.indigo, Palette.coral, Palette.amber] as CFArray,
                                locations: [0, 0.5, 1]) else {
        context.restoreGState()
        return
    }
    context.drawLinearGradient(ramp,
                               start: CGPoint(x: 0, y: 0),
                               end: CGPoint(x: size.width, y: size.height),
                               options: [])
    context.restoreGState()
}

/// Draws a `CGImage` the way you meant it.
///
/// `draw(_:in:)` lays the image's first row along the +y side of the rect. In a UIKit
/// image renderer the y axis already points down, so the picture lands upside down unless
/// the rect is flipped first. This is the single most common Core Graphics surprise.
func drawUpright(_ image: CGImage, in rect: CGRect, context: CGContext) {
    context.saveGState()
    context.translateBy(x: 0, y: rect.midY * 2)
    context.scaleBy(x: 1, y: -1)
    context.draw(image, in: rect)
    context.restoreGState()
}
