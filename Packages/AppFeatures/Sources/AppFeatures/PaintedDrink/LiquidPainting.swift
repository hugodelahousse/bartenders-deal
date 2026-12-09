import SwiftUI

/// The drink: one painted wash with depth, tinted from the recipe's color and clipped to the
/// glass's liquid mask. Optional foam, bubbles, and a floated or sunk second tone.
enum LiquidPainting {
  struct Tones {
    var deep: RGBA
    var body: RGBA
    var glow: RGBA
    var lit: RGBA
    /// 0 (clear) … 1 (opaque): how much of the glass behind shows through.
    var density: Double
  }

  static func tones(_ color: RGBA) -> Tones {
    let c = color.opacity(1).saturated(1.12)
    let density = color.alpha
    let clear = 1 - density
    // Pale drinks keep their shadows light and warm instead of going muddy.
    let luma = c.red * 0.3 + c.green * 0.59 + c.blue * 0.11
    let lift = max(clear, luma)
    return Tones(
      deep: c.scaled(0.2 + 0.45 * lift).mixed(Ink.violet, 0.2 * (1 - lift)),
      body: c.scaled(0.66 + 0.2 * clear),
      glow: c.mixed(Ink.ember, 0.2 * density).scaled(1.08).saturated(1.12),
      lit: c.mixed(Ink.tungsten, 0.45),
      density: density)
  }

  static func tones(_ s: DrinkStage) -> Tones { tones(s.base.liquid) }

  static func paint(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let t = tones(s)
    // Opaque vessels hide the body; only the surface inside the rim shows.
    if !s.vessel.isOpaque {
      wash(p, s, s.liquid(), t, &rng)
      if let tone = s.drink.secondTone { secondTone(p, s, tone, &rng) }
      if s.base.sparkling { bubbles(p, s, t, &rng) }
    }
    surface(p, s, s.base.foam.map { tones($0.opacity(1)) } ?? topTones(s, t), &rng)
    if let foam = s.base.foam, !s.vessel.isOpaque { foamBand(p, s, foam, &rng) }
  }

  /// The surface takes the floated layer's color when there is one.
  static func topTones(_ s: DrinkStage, _ t: Tones) -> Tones {
    if case .top(let c) = s.drink.secondTone { return tones(c) }
    return t
  }

  // MARK: Wash

  static func wash(_ p: Painter, _ s: DrinkStage, _ body: Path, _ t: Tones, _ rng: inout PaintRNG) {
    let bottom = s.y(s.bowlBottom)
    let opacity = 0.4 + 0.55 * t.density
    var base = p.context
    base.opacity = opacity
    base.fill(body, with: .color(t.deep.color))
    let r = max(4, s.liquidRX * 2)
    // Calm, near-vertical planes that follow the curve of the glass.
    p.fill(
      body, spacing: r * 0.06, length: min(r * 0.4, s.liquidDepth * 0.6),
      width: r * 0.13, angle: .pi / 2 - 0.08, angleJitter: 0.05, stamps: [2, 5, 2], rng: &rng
    ) { pt, rng in
      let unitY = (pt.y - s.top) / s.h
      let depth = Double((pt.y - s.fillY) / max(1, bottom - s.fillY))
      let u = Double((pt.x - s.cx) / max(1, s.innerHalf(unitY)))
      // Lit like the illustrated drinks: the lamp passes through the drink, so it glows in a
      // core low and a little left of center; the surface, the walls and the far side go deep.
      let core = max(0, 1 - hypot((u + 0.15) * 1.1, (depth - 0.65) * 1.6))
      let lit = 0.25 * s.cylinderLight(x: pt.x, at: unitY) + 0.9 * core
      if core > 0.82 + rng.signed() * 0.05 {
        return (rng.unit() < 0.3 ? t.lit : t.glow, 0.85 * opacity)
      }
      let tone = band(lit, [0.3, 0.62], wobble: 0.05, rng: &rng)
      return ([t.deep, t.body, t.glow][tone], 0.85 * opacity)
    }
    // A lost edge on the shadow side: the right wall dissolves into the dark.
    p.fill(
      body, spacing: r * 0.08, length: min(r * 0.5, s.liquidDepth * 0.7), width: r * 0.1,
      angle: .pi / 2 + 0.05, stamps: BrushStamps.dry, rng: &rng
    ) { pt, _ in
      let unitY = (pt.y - s.top) / s.h
      let u = (pt.x - s.cx) / max(1, s.innerHalf(unitY))
      guard u > 0.7 else { return nil }
      return (t.deep.mixed(Ink.teal, 0.3), 0.5 * opacity)
    }
    // Lit edge down the lamp side, inside the wall.
    let edge = stride(
      from: Double(s.fillUnit) + 0.02, through: Double(s.bowlBottom) - 0.03, by: 0.03
    )
    .map { y in CGPoint(x: s.cx - s.innerHalf(CGFloat(y)) + s.wall * 1.5, y: s.y(CGFloat(y))) }
    if edge.count > 1 {
      p.strokeAlong(
        edge, width: { _ in max(1.5, r * 0.03) }, color: { _ in t.lit },
        opacity: { k in (0.7 - 0.5 * k) * opacity }, stamps: BrushStamps.tapered, rng: &rng)
    }
  }

  // MARK: Second tone

  static func secondTone(
    _ p: Painter, _ s: DrinkStage, _ tone: PaintedDrink.Tone, _ rng: inout PaintRNG
  ) {
    let r = max(4, s.liquidRX * 2)
    switch tone {
    case .top(let color):
      // A floated layer: a band under the surface with a soft painted underside.
      let t = tones(color)
      let depth = min(s.liquidDepth * 0.22, s.h * 0.08)
      let region = s.liquid(from: s.fillUnit, to: s.unit(below: depth))
      wash(p, s, region, t, &rng)
      let underside = s.arc(
        s.unit(below: depth), inset: s.wall, from: .pi * 0.05, to: .pi * 0.95, steps: 12)
      p.strokeAlong(
        underside, width: { _ in depth * 0.5 }, color: { _ in t.body }, opacity: { _ in 0.5 },
        stamps: BrushStamps.dry, rng: &rng)
    case .bottom(let color):
      // Sunk to the bottom, fading up through the drink in ragged strokes.
      let t = tones(color)
      let from = s.unit(below: s.liquidDepth * 0.35)
      let body = s.liquid(from: from)
      let fromY = s.y(from)
      let bottom = s.y(s.bowlBottom)
      p.fill(
        s.liquid(from: s.unit(below: s.liquidDepth * 0.15)), spacing: r * 0.05, length: r * 0.3,
        width: r * 0.12, angle: .pi / 2, angleJitter: 0.1, stamps: [2, 5], rng: &rng
      ) { pt, rng in
        let rise = Double((bottom - pt.y) / max(1, bottom - fromY))
        guard rng.unit() > rise * 0.8 else { return nil }
        let lit = s.cylinderLight(x: pt.x, at: (pt.y - s.top) / s.h)
        return (lit > 0.45 ? t.glow : t.body, 0.85)
      }
      var c = p.context
      c.clip(to: body)
      c.fill(
        body,
        with: .linearGradient(
          Gradient(colors: [.clear, t.deep.opacity(0.7).color]),
          startPoint: CGPoint(x: s.cx, y: fromY), endPoint: CGPoint(x: s.cx, y: bottom)))
    }
  }

  // MARK: Surface, foam, bubbles

  static func surface(_ p: Painter, _ s: DrinkStage, _ t: Tones, _ rng: inout PaintRNG) {
    guard s.liquidRX > 2 else { return }
    var base = p.context
    base.opacity = 0.5 + 0.45 * t.density
    base.fill(s.surface, with: .color(t.body.color))
    p.fill(
      s.surface, spacing: s.liquidRY * 0.4, length: s.liquidRX * 0.7, width: s.liquidRY * 0.6,
      angle: 0, angleJitter: 0.05, rng: &rng
    ) { pt, rng in
      let u = Double((pt.x - s.cx) / s.liquidRX)
      let v = Double((pt.y - s.fillY) / s.liquidRY)
      let light = 0.6 - 0.35 * u - 0.3 * v
      let tone = band(light, [0.35, 0.7], wobble: 0.08, rng: &rng)
      return ([t.body, t.glow, t.lit][tone], 0.6 + 0.35 * t.density)
    }
    // Meniscus: a found edge on the far side, lost in front.
    let far = s.arc(s.fillUnit, inset: s.wall, from: .pi * 1.05, to: .pi * 1.95, steps: 18)
    p.strokeAlong(
      far, width: { _ in max(1.2, s.liquidRX * 0.028) },
      color: { k in Ink.tungsten.mixed(Ink.ember, k) },
      opacity: { k in 0.9 - 0.5 * k }, rng: &rng)
  }

  static func foamBand(_ p: Painter, _ s: DrinkStage, _ foam: RGBA, _ rng: inout PaintRNG) {
    let depth = min(s.liquidDepth * 0.25, s.h * 0.06)
    let region = s.liquid(from: s.fillUnit, to: s.unit(below: depth))
    let shadow = foam.scaled(0.8).mixed(Ink.umber, 0.18)
    p.fill(
      region, spacing: depth * 0.3, length: s.liquidRX * 0.5, width: depth * 0.45, angle: 0,
      angleJitter: 0.06, stamps: BrushStamps.opaque, rng: &rng
    ) { pt, rng in
      let lit = s.cylinderLight(x: pt.x, at: (pt.y - s.top) / s.h)
      let tone = band(lit, [0.4], wobble: 0.1, rng: &rng)
      return ([shadow, foam][tone], 0.95)
    }
  }

  static func bubbles(_ p: Painter, _ s: DrinkStage, _ t: Tones, _ rng: inout PaintRNG) {
    let bottom = s.y(s.bowlBottom)
    let streams = 5 + rng.pick(3)
    for _ in 0..<streams {
      let u = CGFloat(rng.signed()) * 0.75
      var y = bottom - CGFloat(rng.unit()) * s.liquidDepth * 0.2
      var size = max(1, s.w * 0.012)
      while y > s.fillY + size * 2 {
        let unitY = (y - s.top) / s.h
        let x = s.cx + u * s.innerHalf(unitY)
        let dot = Path(
          ellipseIn: CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size))
        p.context.fill(dot, with: .color(t.lit.mixed(Ink.ivory, 0.5).opacity(0.55).color))
        y -= size * CGFloat(rng.range(2.5...4.5))
        size = min(size * 1.04, s.w * 0.025)
      }
    }
  }
}
