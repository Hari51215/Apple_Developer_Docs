import CoreGraphics

// MARK: - Paths

/// Two subpaths in one `CGPath`, then a fill and a stroke over the same geometry.
///
/// Note that `fillPath()` and `strokePath()` each clear the current path, which is why
/// the path is added to the context twice rather than once.
func drawStrokeAndFill(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    let path = CGMutablePath()
    // A closed subpath built by hand: two straight edges and one cubic curve back.
    path.move(to: CGPoint(x: 40, y: 60))
    path.addLine(to: CGPoint(x: 160, y: 60))
    path.addCurve(to: CGPoint(x: 40, y: 190),
                  control1: CGPoint(x: 230, y: 150),
                  control2: CGPoint(x: 110, y: 120))
    path.closeSubpath()
    // A second subpath. Shapes added this way are part of the same path object.
    path.addEllipse(in: CGRect(x: 150, y: 170, width: 90, height: 90))

    context.addPath(path)
    context.setFillColor(Palette.amber)
    context.fillPath()

    context.addPath(path)
    context.setStrokeColor(Palette.ink)
    context.setLineWidth(4)
    context.strokePath()
}

/// The same circle-inside-a-circle filled twice, once per fill rule.
func drawWindingRules(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    func ring(at origin: CGPoint) -> CGPath {
        let path = CGMutablePath()
        path.addEllipse(in: CGRect(x: origin.x, y: origin.y, width: 110, height: 110))
        path.addEllipse(in: CGRect(x: origin.x + 30, y: origin.y + 30, width: 50, height: 50))
        return path
    }

    context.setFillColor(Palette.indigo)
    context.addPath(ring(at: CGPoint(x: 20, y: 95)))
    context.fillPath(using: .winding)   // nonzero: inner circle is filled too

    context.setFillColor(Palette.coral)
    context.addPath(ring(at: CGPoint(x: 150, y: 95)))
    context.fillPath(using: .evenOdd)   // even-odd: inner circle becomes a hole
}

/// Cap styles, join styles and a dash pattern, all read out of the graphics state.
func drawLineAttributes(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    context.setStrokeColor(Palette.teal)
    context.setLineWidth(18)

    for (index, cap) in [CGLineCap.butt, .round, .square].enumerated() {
        context.setLineCap(cap)
        let y = CGFloat(40 + index * 36)
        context.strokeLineSegments(between: [CGPoint(x: 50, y: y), CGPoint(x: 130, y: y)])
    }

    context.setLineCap(.butt)
    context.setStrokeColor(Palette.coral)
    for (index, join) in [CGLineJoin.miter, .round, .bevel].enumerated() {
        context.setLineJoin(join)
        let x = CGFloat(170 + index * 36)
        context.move(to: CGPoint(x: x, y: 112))
        context.addLine(to: CGPoint(x: x + 14, y: 40))
        context.addLine(to: CGPoint(x: x + 28, y: 112))
        context.strokePath()
    }

    // A dash is a phase plus an array of alternating on/off lengths.
    context.setStrokeColor(Palette.ink)
    context.setLineWidth(6)
    context.setLineDash(phase: 0, lengths: [18, 8, 4, 8])
    context.move(to: CGPoint(x: 40, y: 200))
    context.addLine(to: CGPoint(x: 240, y: 200))
    context.strokePath()
    context.setLineDash(phase: 0, lengths: [])   // clearing the dash is a separate step
}

/// One rectangle, drawn repeatedly under different transforms.
func drawTransforms(in context: CGContext, size: CGSize) {
    paintBackground(in: context, size: size)

    let unit = CGRect(x: -45, y: -45, width: 90, height: 90)
    let centre = CGPoint(x: size.width / 2, y: size.height / 2)

    for step in 0..<6 {
        context.saveGState()
        context.translateBy(x: centre.x, y: centre.y)
        context.rotate(by: CGFloat(step) * .pi / 12)
        let scale = 1.0 - CGFloat(step) * 0.13
        context.scaleBy(x: scale, y: scale)

        context.setStrokeColor(step == 0 ? Palette.ink : Palette.indigo)
        context.setLineWidth(3 / scale)   // undo the scale so every outline reads the same weight
        context.stroke(unit)
        context.restoreGState()           // without this, every change would compound
    }
}
