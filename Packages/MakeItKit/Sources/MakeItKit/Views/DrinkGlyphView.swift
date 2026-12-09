import SwiftUI

/// The drink as a tiny glass silhouette: cream outline, filled with the drink's color. Drawn
/// from `DrinkGlyph` alone so the widget extension needs no art assets.
public struct DrinkGlyphView: View {
  let glyph: DrinkGlyph

  public init(_ glyph: DrinkGlyph) {
    self.glyph = glyph
  }

  public var body: some View {
    Canvas { context, size in
      let s = min(size.width, size.height)
      let rect = CGRect(x: (size.width - s) / 2, y: (size.height - s) / 2, width: s, height: s)
      let shape = GlassShape(vessel: glyph.vessel, rect: rect)
      context.fill(shape.liquid, with: .color(Color(hex: glyph.color)))
      context.stroke(
        shape.outline, with: .color(MakeItStyle.primary),
        style: StrokeStyle(lineWidth: max(1, s * 0.06), lineCap: .round, lineJoin: .round))
    }
    .aspectRatio(1, contentMode: .fit)
    .accessibilityHidden(true)
  }
}

/// Outline and liquid paths of a vessel inside a square.
private struct GlassShape {
  var outline = Path()
  var liquid = Path()

  init(vessel: DrinkGlyph.Vessel, rect r: CGRect) {
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
    }
    func stem(from y: CGFloat) {
      outline.move(to: p(0.5, y))
      outline.addLine(to: p(0.5, 0.92))
      outline.move(to: p(0.32, 0.92))
      outline.addLine(to: p(0.68, 0.92))
    }
    switch vessel {
    case .coupe:
      outline.move(to: p(0.14, 0.12))
      outline.addLine(to: p(0.86, 0.12))
      outline.addLine(to: p(0.5, 0.52))
      outline.closeSubpath()
      stem(from: 0.52)
      liquid.move(to: p(0.22, 0.2))
      liquid.addLine(to: p(0.78, 0.2))
      liquid.addLine(to: p(0.5, 0.52))
      liquid.closeSubpath()
    case .bowl:
      outline.move(to: p(0.24, 0.08))
      outline.addCurve(to: p(0.5, 0.58), control1: p(0.14, 0.42), control2: p(0.3, 0.58))
      outline.addCurve(to: p(0.76, 0.08), control1: p(0.7, 0.58), control2: p(0.86, 0.42))
      outline.closeSubpath()
      stem(from: 0.58)
      liquid.move(to: p(0.19, 0.28))
      liquid.addCurve(to: p(0.5, 0.58), control1: p(0.2, 0.48), control2: p(0.32, 0.58))
      liquid.addCurve(to: p(0.81, 0.28), control1: p(0.68, 0.58), control2: p(0.8, 0.48))
      liquid.closeSubpath()
    case .flute:
      outline.move(to: p(0.38, 0.06))
      outline.addLine(to: p(0.36, 0.5))
      outline.addQuadCurve(to: p(0.5, 0.64), control: p(0.38, 0.64))
      outline.addQuadCurve(to: p(0.64, 0.5), control: p(0.62, 0.64))
      outline.addLine(to: p(0.62, 0.06))
      outline.closeSubpath()
      stem(from: 0.64)
      liquid.addRect(
        CGRect(origin: p(0.37, 0.16), size: CGSize(width: r.width * 0.26, height: r.height * 0.4)))
      liquid = liquid.intersection(outline)
    case .tumbler:
      outline.move(to: p(0.16, 0.24))
      outline.addLine(to: p(0.2, 0.86))
      outline.addLine(to: p(0.8, 0.86))
      outline.addLine(to: p(0.84, 0.24))
      liquid.move(to: p(0.19, 0.44))
      liquid.addLine(to: p(0.21, 0.86))
      liquid.addLine(to: p(0.79, 0.86))
      liquid.addLine(to: p(0.81, 0.44))
      liquid.closeSubpath()
    case .tall:
      outline.move(to: p(0.28, 0.06))
      outline.addLine(to: p(0.3, 0.94))
      outline.addLine(to: p(0.7, 0.94))
      outline.addLine(to: p(0.72, 0.06))
      liquid.move(to: p(0.285, 0.2))
      liquid.addLine(to: p(0.3, 0.94))
      liquid.addLine(to: p(0.7, 0.94))
      liquid.addLine(to: p(0.715, 0.2))
      liquid.closeSubpath()
    case .mug:
      let body = Path(
        roundedRect: CGRect(
          origin: p(0.14, 0.2), size: CGSize(width: r.width * 0.56, height: r.height * 0.68)),
        cornerRadius: r.width * 0.08)
      outline.addPath(body)
      outline.move(to: p(0.7, 0.36))
      outline.addCurve(to: p(0.7, 0.72), control1: p(0.92, 0.36), control2: p(0.92, 0.72))
      liquid.addRect(
        CGRect(origin: p(0.14, 0.34), size: CGSize(width: r.width * 0.56, height: r.height * 0.54)))
      liquid = liquid.intersection(body)
    }
  }
}
