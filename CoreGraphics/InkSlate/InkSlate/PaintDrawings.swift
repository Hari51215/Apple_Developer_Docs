import CoreGraphics

// MARK: - Paint

/// Clipping to a path, then painting through the hole it leaves.
func drawClipping(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    let star = CGMutablePath()
    let centre = CGPoint(x: size.width / 2, y: size.height / 2)
    for point in 0..<10 {
        let radius: CGFloat = point.isMultiple(of: 2) ? 110 : 45
        let angle = CGFloat(point) * .pi / 5 - .pi / 2
        let vertex = CGPoint(x: centre.x + cos(angle) * radius,
                             y: centre.y + sin(angle) * radius)
        point == 0 ? star.move(to: vertex) : star.addLine(to: vertex)
    }
    star.closeSubpath()

    context.saveGState()
    context.addPath(star)
    context.clip()
    // Everything from here on is confined to the star, including the stripes below.
    context.setFillColor(Palette.teal)
    context.fill(CGRect(origin: .zero, size: size))
    context.setFillColor(Palette.amber)
    for row in stride(from: 0, to: size.height, by: 26) {
        context.fill(CGRect(x: 0, y: row, width: size.width, height: 13))
    }
    context.restoreGState()   // the clip is part of the state, so this is how you get rid of it

    context.setStrokeColor(Palette.ink)
    context.setLineWidth(3)
    context.addPath(star)
    context.strokePath()
}

/// An axial gradient above, a radial one below.
func drawGradients(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    let stops: [CGFloat] = [0, 0.55, 1]
    guard let ramp = CGGradient(colorsSpace: Palette.space,
                                colors: [Palette.indigo, Palette.coral, Palette.amber] as CFArray,
                                locations: stops) else { return }

    context.saveGState()
    context.clip(to: CGRect(x: 0, y: 0, width: size.width, height: size.height / 2))
    context.drawLinearGradient(ramp,
                               start: CGPoint(x: 30, y: 0),
                               end: CGPoint(x: size.width - 30, y: 0),
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    context.restoreGState()

    context.saveGState()
    context.clip(to: CGRect(x: 0, y: size.height / 2, width: size.width, height: size.height / 2))
    let focus = CGPoint(x: size.width / 2, y: size.height * 0.72)
    context.drawRadialGradient(ramp,
                               startCenter: focus, startRadius: 8,
                               endCenter: focus, endRadius: size.width * 0.42,
                               options: .drawsAfterEndLocation)
    context.restoreGState()
}

/// A shading: the color ramp comes from a callback rather than a list of stops.
func drawShading(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    // The callback is a C function pointer, so it cannot capture anything from here.
    var callbacks = CGFunctionCallbacks(
        version: 0,
        evaluate: { _, input, output in
            let t = input[0]
            let pulse = abs(sin(t * .pi * 3))   // three bands instead of a linear ramp
            output[0] = 0.10 + 0.85 * pulse
            output[1] = 0.35 + 0.30 * (1 - pulse)
            output[2] = 0.62 - 0.30 * pulse
            output[3] = 1
        },
        releaseInfo: nil)

    let domain: [CGFloat] = [0, 1]
    let range: [CGFloat] = [0, 1, 0, 1, 0, 1, 0, 1]
    guard let ramp = CGFunction(info: nil,
                                domainDimension: 1, domain: domain,
                                rangeDimension: 4, range: range,
                                callbacks: &callbacks),
          let shading = CGShading(axialSpace: Palette.space,
                                  start: CGPoint(x: 20, y: 20),
                                  end: CGPoint(x: size.width - 20, y: size.height - 20),
                                  function: ramp,
                                  extendStart: true, extendEnd: true) else { return }

    context.saveGState()
    context.addEllipse(in: CGRect(x: 25, y: 25, width: size.width - 50, height: size.height - 50))
    context.clip()
    context.drawShading(shading)   // a shading paints the clip region; it has no path of its own
    context.restoreGState()
}

/// An uncolored pattern. The cell draws shapes; the fill color is supplied at paint time.
func drawPattern(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    var callbacks = CGPatternCallbacks(
        version: 0,
        drawPattern: { _, cellContext in
            // No color is set here on purpose: an uncolored pattern only contributes shape.
            cellContext.fillEllipse(in: CGRect(x: 2, y: 2, width: 10, height: 10))
            cellContext.fill(CGRect(x: 14, y: 14, width: 6, height: 6))
        },
        releaseInfo: nil)

    let cell = CGRect(x: 0, y: 0, width: 24, height: 24)
    guard let pattern = CGPattern(info: nil,
                                  bounds: cell,
                                  matrix: .identity,
                                  xStep: cell.width, yStep: cell.height,
                                  tiling: .constantSpacing,
                                  isColored: false,
                                  callbacks: &callbacks),
          let patternSpace = CGColorSpace(patternBaseSpace: Palette.space) else { return }

    context.saveGState()
    context.setFillColorSpace(patternSpace)
    var components: [CGFloat] = [0.29, 0.31, 0.68, 1.0]   // base-space components plus alpha
    context.setFillPattern(pattern, colorComponents: &components)
    context.fill(CGRect(x: 20, y: 20, width: size.width - 40, height: (size.height - 50) / 2))

    components = [0.93, 0.35, 0.33, 1.0]                  // same stencil, different paint
    context.setFillPattern(pattern, colorComponents: &components)
    context.fill(CGRect(x: 20, y: size.height / 2 + 5,
                        width: size.width - 40, height: (size.height - 50) / 2))
    context.restoreGState()
}

/// The same circle over the same backdrop, under six different blend modes.
func drawBlendModes(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    let modes: [(CGBlendMode, String)] = [
        (.normal, "normal"), (.multiply, "multiply"), (.screen, "screen"),
        (.overlay, "overlay"), (.difference, "difference"), (.luminosity, "luminosity")
    ]
    let tile = CGSize(width: size.width / 3, height: size.height / 2)

    for (index, entry) in modes.enumerated() {
        let origin = CGPoint(x: CGFloat(index % 3) * tile.width,
                             y: CGFloat(index / 3) * tile.height)
        let frame = CGRect(origin: origin, size: tile).insetBy(dx: 6, dy: 6)

        context.setBlendMode(.normal)
        context.setFillColor(Palette.teal)
        context.fill(frame)
        context.setFillColor(Palette.amber)
        context.fill(frame.divided(atDistance: frame.height / 2, from: .minYEdge).slice)

        context.setBlendMode(entry.0)
        context.setFillColor(Palette.coral)
        context.fillEllipse(in: frame.insetBy(dx: frame.width * 0.18, dy: frame.height * 0.18))
    }
    context.setBlendMode(.normal)
}

/// Three shadows cast individually, then one shadow cast by a group.
func drawShadows(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    let shadow = CGColor(red: 0.10, green: 0.11, blue: 0.16, alpha: 0.45)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 4, height: 6), blur: 9, color: shadow)
    for index in 0..<3 {
        context.setFillColor(index == 1 ? Palette.coral : Palette.teal)
        let frame = CGRect(x: 30 + CGFloat(index) * 70, y: 35, width: 58, height: 80)
        context.addPath(CGPath(roundedRect: frame, cornerWidth: 12, cornerHeight: 12,
                               transform: nil))
        context.fillPath()
    }
    context.restoreGState()

    context.saveGState()
    context.setShadow(offset: CGSize(width: 4, height: 6), blur: 9, color: shadow)
    // Inside a transparency layer the three shapes are composited first, then the whole
    // result gets one shadow, so the overlaps do not show their neighbours' shadows.
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    for index in 0..<3 {
        context.setFillColor(index == 1 ? Palette.amber : Palette.indigo)
        let frame = CGRect(x: 30 + CGFloat(index) * 52, y: 155, width: 76, height: 80)
        context.addPath(CGPath(roundedRect: frame, cornerWidth: 12, cornerHeight: 12,
                               transform: nil))
        context.fillPath()
    }
    context.endTransparencyLayer()
    context.restoreGState()
}
