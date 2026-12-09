import SwiftUI

/// The glass: a back layer (inner far wall, far rim) and a front layer. Glass uses the
/// illustrators' cheat: almost no body, a painted rim and a few bold highlight strokes. Metal and
/// ceramic vessels get an opaque painted body instead.
enum GlassPainting {
  // MARK: Back

  static func back(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let v = s.vessel
    let rimW = max(0.8, s.w * 0.01)
    if v.isOpaque {
      // The dark inside of the cup, seen over the front rim.
      let inside = body(v.finish).scaled(0.28).mixed(Ink.teal, 0.2)
      p.context.fill(s.ellipse(0, inset: s.wall), with: .color(inside.color))
    } else {
      var c = p.context
      c.clip(to: s.silhouette)
      // Clear glass still has a body: a faint sheen, brighter on the lamp side.
      let box = s.silhouette.boundingRect
      c.fill(
        s.silhouette,
        with: .linearGradient(
          Gradient(colors: [
            Ink.ivory.opacity(0.1).color, Ink.teal.opacity(0.06).color,
            Ink.ivory.opacity(0.05).color,
          ]), startPoint: CGPoint(x: box.minX, y: box.midY),
          endPoint: CGPoint(x: box.maxX, y: box.midY)))
      // Faint reflections on the inside of the far wall.
      let bowl = min(s.bowlBottom, 0.9)
      for (x, a) in [(-0.62, 0.12), (0.5, 0.08)] as [(CGFloat, Double)] {
        p.stroke(
          CGPoint(x: s.cx + x * s.half(0.04), y: s.y(0.04)),
          CGPoint(x: s.cx + x * s.half(bowl * 0.85) * 0.95, y: s.y(bowl * 0.85)),
          width: max(1.5, s.w * 0.05), color: x < 0 ? Ink.tungsten : Ink.blueGray, opacity: a,
          stamp: 4, in: c)
      }
    }
    // Far rim: the back half of the rim ellipse, dim, warm on the lamp side.
    let back = s.arc(0, from: .pi, to: 2 * .pi, steps: 22)
    let rim =
      v.isOpaque ? body(v.finish).mixed(Ink.tungsten, 0.3) : Ink.ivory.mixed(Ink.tungsten, 0.3)
    p.strokeAlong(
      back, width: { _ in rimW }, color: { t in rim.mixed(Ink.blueGray, t) },
      opacity: { t in 0.6 - 0.35 * t }, rng: &rng)
    if s.base.rim { saltRim(p, s, from: .pi, to: 2 * .pi, &rng) }
  }

  // MARK: Front

  static func front(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let v = s.vessel
    if v.isOpaque {
      opaqueBody(p, s, &rng)
    } else {
      if v.isStemmed { stemAndFoot(p, s, &rng) } else { heavyBase(p, s, &rng) }
      if v.facets != nil { facets(p, s, &rng) }
      highlights(p, s, &rng)
    }
    if v.handle { handle(p, s, &rng) }
    frontRim(p, s, &rng)
    if s.base.rim { saltRim(p, s, from: 0, to: .pi, &rng) }
  }

  static func body(_ finish: Vessel.Finish) -> RGBA {
    switch finish {
    case .silver: RGBA(hex: 0xBDB8AE)
    case .copper: RGBA(hex: 0xB8602C)
    case .glaze: RGBA(hex: 0x6A3A1E)
    case .clay: RGBA(hex: 0xA04C26)
    case .glass, .cutGlass: Ink.ivory
    }
  }

  /// Heavy tumbler base: the drink refracted into thick glass, a hot crescent at the foot, and
  /// cut flutes on the old-fashioned.
  static func heavyBase(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let t = LiquidPainting.tones(s)
    let top = s.bowlBottom
    var base = Path()
    base.addLines(s.arc(top, from: .pi, to: 0, steps: 30))
    for y in stride(from: Double(top), through: 1, by: 0.02) {
      base.addLine(to: CGPoint(x: s.cx + s.half(CGFloat(y)), y: s.y(CGFloat(y))))
    }
    base.addLines(s.arc(1, from: 0, to: .pi, steps: 30))
    base.closeSubpath()
    let cut = s.vessel.finish == .cutGlass
    let height = s.baseY - s.y(top)
    p.fill(
      base, spacing: s.w * 0.035, length: max(4, height * 0.7), width: s.w * 0.06,
      angle: .pi / 2, angleJitter: 0.04, stamps: [2, 5, 0], rng: &rng
    ) { pt, rng in
      let u = Double((pt.x - s.cx) / s.half(1))
      // Flutes: alternating light and dark facets, foreshortened toward the sides.
      let facet =
        s.vessel.facets == nil
        ? Int(((asin(max(-1, min(1, u))) + .pi / 2) / .pi * 14).rounded(.down))
        : s.vessel.facetAngles.filter { cos($0) < u }.count * 2 + (u > 0 ? 1 : 0)
      let light = 0.55 - 0.5 * u + (cut ? (facet.isMultiple(of: 2) ? 0.15 : -0.15) : 0)
      let tone = band(light, [0.35, 0.7], wobble: 0.08, rng: &rng)
      let colors = [
        Ink.teal.mixed(t.deep, 0.4), t.body.mixed(Ink.umber, 0.3), t.glow.mixed(Ink.tungsten, 0.3),
      ]
      return (colors[tone], 0.35 * (0.4 + 0.6 * t.density))
    }
    footArc(p, s, &rng)
    let baseRim = s.arc(top, inset: s.wall, from: .pi * 0.92, to: .pi * 0.3, steps: 12)
    p.strokeAlong(
      baseRim, width: { _ in max(1, s.w * 0.012) }, color: { _ in t.lit },
      opacity: { k in 0.55 - 0.4 * k }, stamps: BrushStamps.dry, rng: &rng)
  }

  static func footArc(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let r = s.half(1)
    let foot = s.arc(1, inset: r * 0.02, from: .pi * 0.98, to: .pi * 0.35, steps: 14)
    p.strokeAlong(
      foot, width: { t in max(1, r * (0.04 - 0.025 * t)) },
      color: { t in Ink.ivory.mixed(Ink.tungsten, 0.3 + 0.5 * t) }, opacity: { t in 0.9 - 0.5 * t },
      rng: &rng)
  }

  /// Stem and foot: a thin lit line down the stem, a painted disc for the foot.
  static func stemAndFoot(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    guard let stemTop = s.vessel.stemTop else { return }
    let r = s.half(1)
    // Foot disc: a faint teal plane with the drink's color caught in it.
    var disc = p.context
    disc.opacity = 0.16
    disc.fill(s.ellipse(1), with: .color(Ink.teal.mixed(Ink.ivory, 0.15).color))
    let back = s.arc(1, from: .pi * 1.1, to: .pi * 1.9, steps: 10)
    p.strokeAlong(
      back, width: { _ in max(1, r * 0.03) }, color: { _ in Ink.blueGray }, opacity: { _ in 0.4 },
      stamps: BrushStamps.dry, rng: &rng)
    footArc(p, s, &rng)
    // Stem: lit on the left, a teal shadow on the right.
    let footTop = s.vessel.profile.last { $0.x < 0.06 }?.y ?? 0.9
    let x = s.half((stemTop + footTop) / 2)
    p.stroke(
      CGPoint(x: s.cx - x * 0.3, y: s.y(stemTop)),
      CGPoint(x: s.cx - x * 0.3, y: s.y(footTop + 0.02)),
      width: max(1, x * 0.6), color: Ink.ivory.mixed(Ink.tungsten, 0.35), opacity: 0.75, stamp: 2)
    p.stroke(
      CGPoint(x: s.cx + x * 0.5, y: s.y(stemTop + 0.02)),
      CGPoint(x: s.cx + x * 0.5, y: s.y(footTop)),
      width: max(1, x * 0.45), color: Ink.ember.mixed(Ink.blueGray, 0.4), opacity: 0.5, stamp: 5)
    // The drink glows in the joint where the bowl meets the stem.
    let t = LiquidPainting.tones(s)
    let joint = CGPoint(x: s.cx, y: s.y(stemTop))
    p.dab(
      at: joint, length: max(3, x * 3), width: max(2, x * 2), angle: .pi / 2, color: t.glow,
      opacity: 0.5 * t.density, stamp: 2)
  }

  /// Cut glass: the facets facing us as flat planes, alternately catching the lamp, with a crisp
  /// edge down each corner (bright on the lamp side, cool on the far side).
  static func facets(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let front = s.vessel.facetAngles.filter { sin($0) > 0.01 }.sorted { cos($0) > cos($1) }
    let corners = [0.0] + front + [Double.pi]
    let ys = stride(from: 0.0, through: 1.0, by: 0.05).map { CGFloat($0) }
    func x(_ a: Double, _ y: CGFloat) -> CGFloat { s.cx + s.half(y) * CGFloat(cos(a)) }
    for i in 0..<(corners.count - 1) {
      let a0 = corners[i]
      let a1 = corners[i + 1]
      var plane = Path()
      plane.addLines(
        ys.map { CGPoint(x: x(a0, $0), y: s.y($0) + s.half($0) * s.k * CGFloat(sin(a0))) })
      plane.addLines(
        ys.reversed().map {
          CGPoint(x: x(a1, $0), y: s.y($0) + s.half($0) * s.k * CGFloat(sin(a1)))
        })
      plane.closeSubpath()
      // Facets turned toward the lamp (left) are lit; alternate a little so each reads as a plane.
      let mid = (cos(a0) + cos(a1)) / 2
      let lit = mid < -0.2
      let tone = lit ? Ink.tungsten.mixed(Ink.ivory, 0.4) : (mid > 0.5 ? Ink.blueGray : Ink.teal)
      var c = p.context
      c.opacity = lit ? (i.isMultiple(of: 2) ? 0.1 : 0.05) : (i.isMultiple(of: 2) ? 0.08 : 0.03)
      c.fill(plane, with: .color(tone.color))
    }
    for a in front {
      let lamp = cos(a) < 0
      let pts = ys.filter { $0 > 0.02 && $0 < 0.99 }.map {
        CGPoint(x: x(a, $0), y: s.y($0) + s.half($0) * s.k * CGFloat(sin(a)))
      }
      p.strokeAlong(
        Array(stride(from: 0, to: pts.count, by: 4).map { pts[$0] }) + [pts[pts.count - 1]],
        width: { _ in max(1, s.w * (lamp ? 0.012 : 0.008)) },
        color: { _ in lamp ? Ink.tungsten.mixed(Ink.ivory, 0.3) : Ink.blueGray.mixed(Ink.ivory, 0.3)
        },
        opacity: { t in (lamp ? 0.75 : 0.4) * (1 - 0.4 * t) }, stamps: BrushStamps.tapered,
        overlap: 1.25, rng: &rng)
    }
  }

  /// Bold highlights: two strokes down the lit flank, one thin one on the shadow side, and edges.
  static func highlights(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let bowl = s.vessel.isStemmed ? s.bowlBottom : min(0.92, s.bowlBottom + 0.06)
    func flank(_ x: CGFloat, from y0: CGFloat, to y1: CGFloat) -> [CGPoint] {
      stride(from: Double(y0), through: Double(y1), by: max(0.02, Double(y1 - y0) / 4)).map { y in
        let yy = CGFloat(y)
        return CGPoint(x: s.cx + x * s.half(yy) / 0.5, y: s.y(yy))
      }
    }
    let big = max(1.5, s.w * 0.032)
    p.strokeAlong(
      flank(-0.4, from: 0.05, to: bowl * 0.9), width: { t in big * (1 - 0.5 * t) },
      color: { t in Ink.ivory.mixed(Ink.tungsten, 0.25 + 0.3 * t) },
      opacity: { t in 0.7 - 0.4 * t },
      stamps: BrushStamps.tapered, overlap: 1.3, rng: &rng)
    p.strokeAlong(
      flank(-0.31, from: 0.08, to: bowl * 0.5), width: { _ in big * 0.36 },
      color: { _ in Ink.ivory }, opacity: { t in 0.7 - 0.4 * t }, stamps: BrushStamps.tapered,
      overlap: 1.3, rng: &rng)
    p.strokeAlong(
      flank(0.39, from: 0.08, to: bowl * 0.75), width: { _ in big * 0.28 },
      color: { _ in Ink.blueGray.mixed(Ink.ivory, 0.4) }, opacity: { t in 0.45 - 0.25 * t },
      stamps: BrushStamps.dry, overlap: 1.3, rng: &rng)
    // Edges: a warm rim light down the right side, the left contour nearly lost.
    let end = s.vessel.isStemmed ? s.bowlBottom : 0.98
    let right = stride(from: 0.02, through: Double(end), by: Double(end) / 6).map { y in
      CGPoint(x: s.cx + s.half(CGFloat(y)) - s.wall * 0.4, y: s.y(CGFloat(y)))
    }
    p.strokeAlong(
      right, width: { _ in max(0.8, s.w * 0.009) },
      color: { _ in Ink.ember.mixed(Ink.ivory, 0.3) },
      opacity: { t in 0.55 - 0.25 * t }, stamps: BrushStamps.tapered, rng: &rng)
    let left = stride(from: 0.02, through: Double(end), by: Double(end) / 6).map { y in
      CGPoint(x: s.cx - s.half(CGFloat(y)) + s.wall * 0.4, y: s.y(CGFloat(y)))
    }
    p.strokeAlong(
      left, width: { _ in max(0.8, s.w * 0.008) },
      color: { _ in Ink.ivory.mixed(Ink.tungsten, 0.4) },
      opacity: { t in 0.45 - 0.3 * t }, stamps: BrushStamps.dry, rng: &rng)
  }

  /// Front rim: the near half of the rim ellipse, hot on the lamp side, lost toward the right.
  static func frontRim(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let w = max(1, s.w * 0.013)
    let rim = s.arc(0, from: .pi, to: 0, steps: 26)
    let cool = s.vessel.isOpaque ? body(s.vessel.finish) : Ink.ember
    p.strokeAlong(
      rim, width: { t in w * (1 - 0.5 * t) },
      color: { t in
        t < 0.4 ? Ink.ivory.mixed(Ink.tungsten, 0.3) : Ink.ivory.mixed(cool, (t - 0.4) * 1.2)
      },
      opacity: { t in t < 0.25 || t > 0.85 ? 0.95 : 0.6 },
      stamps: BrushStamps.opaque, overlap: 1.4, rng: &rng)
    // The glint where the rim turns toward the lamp.
    let glint = s.arc(0, from: .pi * 0.86, to: .pi * 0.7, steps: 1)
    p.stroke(glint[0], glint[1], width: w * 1.6, color: Ink.ivory, opacity: 1, stamp: 2)
  }

  /// Salt or sugar: a broken line of ivory dabs around the rim.
  static func saltRim(
    _ p: Painter, _ s: DrinkStage, from: Double, to: Double, _ rng: inout PaintRNG
  ) {
    let points = s.arc(0, from: from, to: to, steps: 30)
    for (i, pt) in points.enumerated() where rng.unit() < 0.75 {
      let lit = from < .pi ? Double(i) / 30 : 1 - Double(i) / 30
      p.dab(
        at: CGPoint(x: pt.x, y: pt.y + CGFloat(rng.signed()) * s.w * 0.008),
        length: s.w * 0.06, width: max(1.5, s.w * 0.024), angle: rng.signed() * 0.4,
        color: lit > 0.5 ? Ink.ivory : Ink.ivory.mixed(Ink.blueGray, 0.5), opacity: 0.9,
        stamp: BrushStamps.dry[i % 2])
    }
  }

  // MARK: Opaque vessels

  static func opaqueBody(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let finish = s.vessel.finish
    let c = body(finish)
    let path = s.frontBody
    let shadow = c.scaled(0.35).mixed(Ink.teal, 0.35)
    let mid = c.scaled(0.75)
    let lit = c.mixed(Ink.tungsten, 0.45)
    let hot = c.mixed(Ink.ivory, 0.6)
    p.context.fill(path, with: .color(shadow.color))
    switch finish {
    case .silver:
      // Polished silver: long vertical bands of reflected warm light and cool shadow.
      p.fill(
        path, spacing: s.w * 0.07, length: s.h * 0.45, width: s.w * 0.09, angle: .pi / 2,
        angleJitter: 0.02, stamps: [0, 3, 2], rng: &rng
      ) { pt, rng in
        let u = Double((pt.x - s.cx) / s.w) * 2
        let bands = 0.5 + 0.5 * cos(u * 5.5 + 0.8)
        let light = s.cylinderLight(x: pt.x, at: (pt.y - s.top) / s.h) * 0.6 + bands * 0.5
        let tone = band(light, [0.3, 0.55, 0.85], wobble: 0.05, rng: &rng)
        return (
          [
            shadow, Ink.blueGray.mixed(c, 0.4), mid.mixed(Ink.tungsten, 0.2),
            hot.mixed(Ink.tungsten, 0.25),
          ][tone], 0.95
        )
      }
    case .copper:
      // Hammered copper: many small facets, the one place where small planes are right.
      p.fill(
        path, spacing: s.w * 0.07, length: s.w * 0.16, width: s.w * 0.11, angle: .pi / 2,
        angleJitter: 0.35, stamps: [2, 5, 0], rng: &rng
      ) { pt, rng in
        let light = s.cylinderLight(x: pt.x, at: (pt.y - s.top) / s.h) + rng.signed() * 0.08
        let tone = band(light, [0.25, 0.5, 0.82], wobble: 0.04, rng: &rng)
        return ([shadow, mid, lit, hot][tone], 0.95)
      }
    case .glaze, .clay:
      // Glazed or matte ceramic in a few big warm/cool planes, with carved rings on the tiki.
      p.fill(
        path, spacing: s.w * 0.06, length: s.h * 0.25, width: s.w * 0.1, angle: .pi / 2 - 0.1,
        angleJitter: 0.06, stamps: [0, 2, 3], rng: &rng
      ) { pt, rng in
        let light = s.cylinderLight(x: pt.x, at: (pt.y - s.top) / s.h)
        let tone = band(light, [0.25, 0.55, 0.85], wobble: 0.06, rng: &rng)
        return ([shadow, mid, lit, finish == .glaze ? hot : lit][tone], 0.95)
      }
      if finish == .glaze {
        for y in [0.22, 0.48, 0.74] as [CGFloat] {
          let groove = s.arc(y, inset: -1, from: .pi * 0.92, to: .pi * 0.08, steps: 16)
          p.strokeAlong(
            groove, width: { _ in max(1.5, s.w * 0.03) }, color: { _ in shadow.scaled(0.6) },
            opacity: { _ in 0.85 }, stamps: BrushStamps.opaque, rng: &rng)
          let ridge = s.arc(y - 0.03, inset: -1, from: .pi * 0.95, to: .pi * 0.45, steps: 10)
          p.strokeAlong(
            ridge, width: { _ in max(1, s.w * 0.014) }, color: { _ in hot },
            opacity: { t in 0.8 - 0.6 * t },
            stamps: BrushStamps.tapered, rng: &rng)
        }
      }
    case .glass, .cutGlass: break
    }
    // A thin warm rim light down the right edge; the left flank takes the hot highlight.
    let right = stride(from: 0.02, through: 0.98, by: 0.04).map { y in
      CGPoint(x: s.cx + s.half(CGFloat(y)) - 1, y: s.y(CGFloat(y)))
    }
    p.strokeAlong(
      right, width: { _ in max(1, s.w * 0.014) }, color: { _ in Ink.ember }, opacity: { _ in 0.6 },
      stamps: BrushStamps.tapered, rng: &rng)
    footArc(p, s, &rng)
  }

  static func handle(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let y0: CGFloat = s.vessel.isStemmed ? 0.1 : 0.15
    let y1: CGFloat = s.vessel.isStemmed ? 0.5 : 0.65
    let a = CGPoint(x: s.cx + s.half(y0) - s.wall, y: s.y(y0))
    let b = CGPoint(x: s.cx + s.half(y1) - s.wall, y: s.y(y1))
    let reach = s.w * 0.24
    let points = (0...16).map { i -> CGPoint in
      let t = CGFloat(i) / 16
      let bulge = sin(t * .pi) * reach
      return CGPoint(x: a.x + (b.x - a.x) * t + bulge, y: a.y + (b.y - a.y) * t)
    }
    let opaque = s.vessel.isOpaque
    let c = opaque ? body(s.vessel.finish) : Ink.ivory
    p.strokeAlong(
      points, width: { _ in s.w * (opaque ? 0.075 : 0.03) },
      color: { _ in opaque ? c.scaled(0.55).mixed(Ink.teal, 0.25) : Ink.blueGray },
      opacity: { _ in opaque ? 1 : 0.5 }, stamps: BrushStamps.opaque, rng: &rng)
    p.strokeAlong(
      Array(points.prefix(10)), width: { _ in s.w * (opaque ? 0.025 : 0.014) },
      color: { _ in opaque ? c.mixed(Ink.tungsten, 0.5) : Ink.tungsten },
      opacity: { t in 0.9 - 0.6 * t }, stamps: BrushStamps.tapered, rng: &rng)
  }
}
