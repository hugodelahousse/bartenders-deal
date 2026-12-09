import SwiftUI

/// Shared geometry for every layer of a painted drink: where the glass stands, its silhouette,
/// the liquid line and the ellipses of its horizontal cross-sections (seen from slightly above).
struct DrinkStage {
  enum Framing: Sendable { case hero, card }

  let drink: PaintedDrink
  let size: CGSize
  let framing: Framing
  let vessel: Vessel
  /// Glass width and height in points.
  let w: CGFloat
  let h: CGFloat
  let cx: CGFloat
  let top: CGFloat
  /// Height / width of every cross-section ellipse: how far above the glass we look from.
  let k: CGFloat = 0.28

  init(drink: PaintedDrink, size: CGSize, framing: Framing = .hero) {
    self.drink = drink
    self.size = size
    self.framing = framing
    vessel = Vessel.of(drink.vessel)
    let tallest = framing == .hero ? min(size.height * 0.5, size.width * 1.05) : size.height * 0.64
    var h = tallest * vessel.scale
    var w = h / vessel.aspect
    let widest = size.width * (framing == .hero ? 0.6 : 0.72)
    if w > widest {
      w = widest
      h = w * vessel.aspect
    }
    self.w = w
    self.h = h
    cx = size.width / 2
    // Every glass stands on the same bar line.
    top = size.height * (framing == .hero ? 0.68 : 0.86) - h
  }

  var base: ProceduralDrink { drink.base }
  var seed: UInt64 { drink.base.seed }
  var baseY: CGFloat { top + h }

  /// Outer half-width in points at unit height `y` (0 = rim, 1 = foot).
  func half(_ y: CGFloat) -> CGFloat { vessel.half(y) * w }
  func y(_ unit: CGFloat) -> CGFloat { top + unit * h }
  var wall: CGFloat { max(1.2, w * (vessel.isOpaque ? 0.03 : 0.02)) }
  /// Inner half-width (inside the glass wall).
  func innerHalf(_ y: CGFloat) -> CGFloat { max(0, half(y) - wall) }

  var fillUnit: CGFloat {
    let r = vessel.fill
    // Crushed ice is topped up to the brim.
    let full = base.ice == .crushed ? 1 : drink.fullness
    return r.upperBound - (r.upperBound - r.lowerBound) * CGFloat(full)
  }
  var fillY: CGFloat { y(fillUnit) }
  var bowlBottom: CGFloat { vessel.bowlBottom }
  var liquidRX: CGFloat { innerHalf(fillUnit) }
  var liquidRY: CGFloat { liquidRX * k }
  /// Depth of the liquid in points.
  var liquidDepth: CGFloat { y(bowlBottom) - fillY }

  func point(onEllipseAt unitY: CGFloat, angle a: Double, inset: CGFloat = 0) -> CGPoint {
    let rx = max(0, half(unitY) - inset)
    var u = cos(a)
    var v = sin(a)
    if let n = vessel.facets {
      // Straight edges between the polygon's corners.
      let step = 2 * .pi / Double(n)
      let i = (a / step).rounded(.down)
      let t = (a - i * step) / step
      let a0 = i * step
      let a1 = a0 + step
      u = cos(a0) + (cos(a1) - cos(a0)) * t
      v = sin(a0) + (sin(a1) - sin(a0)) * t
    }
    return CGPoint(x: cx + rx * CGFloat(u), y: y(unitY) + rx * k * CGFloat(v))
  }

  /// Points on the ellipse at unit height `y`, from angle `from` to `to` (π/2 = front, -π/2 = back).
  func arc(_ unitY: CGFloat, inset: CGFloat = 0, from: Double, to: Double, steps: Int = 40)
    -> [CGPoint]
  {
    (0...steps).map { i in
      point(onEllipseAt: unitY, angle: from + (to - from) * Double(i) / Double(steps), inset: inset)
    }
  }

  func ellipse(_ unitY: CGFloat, inset: CGFloat = 0) -> Path {
    var p = Path()
    p.addLines(arc(unitY, inset: inset, from: 0, to: 2 * .pi, steps: 48))
    p.closeSubpath()
    return p
  }

  private func samples(_ from: CGFloat, _ to: CGFloat, step: CGFloat = 0.01) -> [CGFloat] {
    var out: [CGFloat] = []
    var s = from
    while s < to {
      out.append(s)
      s += step
    }
    out.append(to)
    return out
  }

  /// The whole glass seen from the front: the rim's back arc, down the sides, the foot's front arc.
  var silhouette: Path {
    var p = Path()
    p.addLines(arc(0, from: .pi, to: 2 * .pi))
    for s in samples(0, 1) { p.addLine(to: CGPoint(x: cx + half(s), y: y(s))) }
    p.addLines(arc(1, from: 0, to: .pi))
    for s in samples(0, 1).reversed() { p.addLine(to: CGPoint(x: cx - half(s), y: y(s))) }
    p.closeSubpath()
    return p
  }

  /// The body below the front of the rim (opaque vessels hide everything inside it).
  var frontBody: Path {
    var p = Path()
    p.addLines(arc(0, from: .pi, to: 0))
    for s in samples(0, 1) { p.addLine(to: CGPoint(x: cx + half(s), y: y(s))) }
    p.addLines(arc(1, from: 0, to: .pi))
    for s in samples(0, 1).reversed() { p.addLine(to: CGPoint(x: cx - half(s), y: y(s))) }
    p.closeSubpath()
    return p
  }

  /// The liquid's volume between unit heights `from` and `to` (defaults: the liquid line and the
  /// bowl floor): the top ellipse's far half, down the inner walls, the bottom ellipse's near half.
  func liquid(from: CGFloat? = nil, to: CGFloat? = nil) -> Path {
    let a = from ?? fillUnit
    let b = to ?? bowlBottom
    var p = Path()
    for i in 0...40 {
      p.addLine(to: point(onEllipseAt: a, angle: .pi + .pi * Double(i) / 40, inset: wall))
    }
    for s in samples(a, b) { p.addLine(to: CGPoint(x: cx + innerHalf(s), y: y(s))) }
    for i in 0...40 {
      p.addLine(to: point(onEllipseAt: b, angle: .pi * Double(i) / 40, inset: wall))
    }
    for s in samples(a, b).reversed() { p.addLine(to: CGPoint(x: cx - innerHalf(s), y: y(s))) }
    p.closeSubpath()
    return p
  }

  /// The liquid's top surface (a full ellipse).
  var surface: Path {
    var p = Path()
    p.addLines(arc(fillUnit, inset: wall, from: 0, to: 2 * .pi, steps: 48))
    p.closeSubpath()
    return p
  }

  /// Screen y of the waterline at screen x on the far (back) side of the glass.
  func backWaterline(x: CGFloat) -> CGFloat {
    let u = min(1, abs((x - cx) / max(1, liquidRX)))
    return fillY - liquidRY * sqrt(1 - u * u)
  }

  /// How lit a point on a vertical cylinder of the glass is: the key comes from the upper left,
  /// so the left flank is brightest and the right flank turns to shadow. 0...1.
  func cylinderLight(x: CGFloat, at unitY: CGFloat) -> Double {
    let u = Double((x - cx) / max(1, half(unitY)))
    return min(1, max(0, 0.55 - 0.6 * u - 0.25 * u * u))
  }

  /// Glass-local 3D → screen. x right, y up from the liquid line, z toward the viewer.
  func project(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CGPoint {
    CGPoint(x: cx + x, y: fillY - y * 0.96 + z * k)
  }

  /// Unit height `dy` points below the liquid line.
  func unit(below dy: CGFloat) -> CGFloat { fillUnit + dy / h }
}
