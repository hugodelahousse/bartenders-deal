import SwiftUI

/// Garnishes, each with a fixed anchor on the glass: things that sit in the drink (peel twist,
/// half-wheel in a tumbler, olive pick, celery, a sunk cherry) paint behind the ice; things on
/// the rim or the surface (wheels, wedges, pineapple, mint, beans, berries) paint in front.
enum GarnishPainting {
  static func paint(_ p: Painter, _ s: DrinkStage, inDrink: Bool, _ rng: inout PaintRNG) {
    for (i, garnish) in s.base.garnishes.enumerated() where isInDrink(garnish, s) == inDrink {
      var g = PaintRNG(seed: s.seed, salt: UInt64(200 + i))
      draw(garnish, slot: i, p, s, &g)
    }
  }

  static func isInDrink(_ g: ProceduralDrink.Garnish, _ s: DrinkStage) -> Bool {
    switch g {
    case .twist, .olive, .celery: true
    case .wheel: wheelInDrink(s)
    case .cherry: s.base.ice == .none && s.vessel.isStemmed && s.base.foam == nil
    default: false
    }
  }

  /// In a short tumbler the slice goes into the drink; elsewhere it's slotted on the rim.
  static func wheelInDrink(_ s: DrinkStage) -> Bool {
    [.oldFashioned, .doubleRocks].contains(s.drink.vessel)
  }

  static func draw(
    _ g: ProceduralDrink.Garnish, slot: Int, _ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG
  ) {
    switch g {
    case .twist(let c): twist(p, s, color: c, &rng)
    case .wheel(let c):
      if wheelInDrink(s) {
        halfWheelInDrink(p, s, color: c, &rng)
      } else {
        rimWheel(p, s, color: c, slot: slot, &rng)
      }
    case .wedge(let c): wedge(p, s, color: c, slot: slot, &rng)
    case .cherry: cherry(p, s, slot: slot, &rng)
    case .olive: olivePick(p, s, &rng)
    case .mint: mint(p, s, &rng)
    case .coffeeBeans: beans(p, s, &rng)
    case .berries: berries(p, s, color: RGBA(hex: 0x3A1030), slot: slot, &rng)
    case .grapes: berries(p, s, color: RGBA(hex: 0xC8D08A), slot: slot, &rng)
    case .nutmeg: nutmeg(p, s, &rng)
    case .pineapple: pineapple(p, s, slot: slot, &rng)
    case .celery: celery(p, s, &rng)
    case .chili: chili(p, s, slot: slot, &rng)
    case .passionFruit: passionFruit(p, s, &rng)
    }
  }

  // MARK: Anchors

  /// Size of garnishes: the rim's width, with a floor for narrow glasses.
  static func scale(_ s: DrinkStage) -> CGFloat { max(s.half(0) * 2, s.w * 0.7) }

  /// Where a rim garnish sits; a second one goes on the other side.
  static func rimPoint(_ s: DrinkStage, slot: Int) -> CGPoint {
    let a = s.vessel.rimAngle
    return s.point(onEllipseAt: 0, angle: slot == 0 ? a : .pi - a)
  }

  /// The top of whatever is in the glass at screen x: the liquid, or the ice heap.
  static func topY(_ s: DrinkStage, x: CGFloat) -> CGFloat {
    if s.base.ice == .crushed {
      let rx = s.half(0)
      let u = min(1, abs((x - s.cx) / rx))
      return s.y(0) - min(s.h * 0.16, rx * 0.5) * sqrt(1 - u * u) * 0.9
    }
    return s.fillY
  }

  // MARK: Peel twist: rests in the drink against the far wall, rising over the rim.

  static func twist(_ p: Painter, _ s: DrinkStage, color: RGBA, _ rng: inout PaintRNG) {
    let t = LiquidPainting.tones(s)
    let zest = color.mixed(Ink.ember, 0.15).saturated(1.15)
    let pith = RGBA(hex: 0xF4E2B0)
    let rim = s.half(0)
    let rise = min(scale(s) * 0.38, s.h * 0.3)
    let inner = max(s.liquidRX, rim * 0.5)
    let start = CGPoint(
      x: s.cx + inner * 0.1, y: min(s.y(s.bowlBottom) - 2, s.fillY + max(s.liquidDepth * 0.55, 4)))
    let c1 = CGPoint(x: s.cx - inner * 0.95, y: s.fillY + s.liquidDepth * 0.15)
    let c2 = CGPoint(x: s.cx - rim * 0.95, y: s.y(0) - rise * 0.6)
    let end = CGPoint(x: s.cx - rim * 0.3, y: s.y(0) - rise)
    let width = min(scale(s) * 0.12, inner * 0.5)
    ribbon(
      p, s, start: start, c1: c1, c2: c2, end: end, width: width, twists: 2, zest: zest,
      pith: pith, under: t.body, &rng)
  }

  static func bezier(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint, _ u: CGFloat)
    -> CGPoint
  {
    let v = 1 - u
    return CGPoint(
      x: v * v * v * a.x + 3 * v * v * u * b.x + 3 * v * u * u * c.x + u * u * u * d.x,
      y: v * v * v * a.y + 3 * v * v * u * b.y + 3 * v * u * u * c.y + u * u * u * d.y)
  }

  /// A twisted strip of peel. The zest faces out almost all the way; the pale pith shows only as a
  /// thin cut edge where the strip turns, so it reads as citrus peel rather than a flat ribbon.
  static func ribbon(
    _ p: Painter, _ s: DrinkStage, start: CGPoint, c1: CGPoint, c2: CGPoint, end: CGPoint,
    width: CGFloat, twists: Double, zest: RGBA, pith: RGBA, under: RGBA, _ rng: inout PaintRNG
  ) {
    let steps = 80
    struct Slice {
      var left: CGPoint
      var right: CGPoint
      var center: CGPoint
      var turn: Double
      var light: Double
      var submerged: Bool
    }
    let slices: [Slice] = (0...steps).map { i in
      let u = CGFloat(i) / CGFloat(steps)
      let a = bezier(start, c1, c2, end, max(0, u - 0.005))
      let b = bezier(start, c1, c2, end, min(1, u + 0.005))
      let len = max(0.001, hypot(b.x - a.x, b.y - a.y))
      let n = CGPoint(x: -(b.y - a.y) / len, y: (b.x - a.x) / len)
      let phase = Double(u) * twists * 2 * .pi + 0.3
      // The strip never goes fully edge-on: a peel is stiff and curls rather than flips.
      let turn = abs(cos(phase))
      let ends = min(1, Double(u) / 0.05, Double(1 - u) / 0.08)
      let half = width / 2 * CGFloat(0.4 + 0.6 * turn) * CGFloat(0.4 + 0.6 * ends)
      let c = bezier(start, c1, c2, end, u)
      let light = 0.55 + 0.35 * sin(phase + 0.9) - Double((c.x - s.cx) / s.w) * 0.6
      return Slice(
        left: CGPoint(x: c.x + n.x * half, y: c.y + n.y * half),
        right: CGPoint(x: c.x - n.x * half, y: c.y - n.y * half), center: c, turn: turn,
        light: light,
        submerged: c.y > s.backWaterline(x: c.x) + 1 && c.y > s.fillY - s.liquidRY)
    }
    let tones = [
      zest.scaled(0.5).mixed(Ink.teal, 0.18), zest.scaled(0.85), zest.mixed(Ink.tungsten, 0.35),
    ]
    func color(_ sl: Slice, _ rng: inout PaintRNG) -> (RGBA, Double) {
      var c = tones[band(sl.light, [0.3, 0.62], wobble: 0.04, rng: &rng)]
      if sl.submerged { c = c.mixed(under, 0.35) }
      return (c, sl.submerged ? 0.8 : 1)
    }
    // Planes of the strip.
    for i in 1..<slices.count {
      let a = slices[i - 1]
      let b = slices[i]
      var quad = Path()
      quad.addLines([a.left, b.left, b.right, a.right])
      quad.closeSubpath()
      let (c, o) = color(b, &rng)
      var ctx = p.context
      ctx.opacity = o
      ctx.fill(quad, with: .color(c.color))
      ctx.stroke(quad, with: .color(c.color), lineWidth: 0.7)
    }
    // Brush texture along the strip, and the zest's pores.
    for i in stride(from: 2, to: steps - 5, by: 4) {
      let a = slices[i]
      let b = slices[i + 5]
      let (c, o) = color(a, &rng)
      let w = hypot(a.left.x - a.right.x, a.left.y - a.right.y) * 0.75
      p.stroke(
        a.center, b.center, width: w, color: c.scaled(1.1), opacity: 0.45 * o,
        stamp: BrushStamps.dry[i % 2])
      if !a.submerged, rng.unit() < 0.6 {
        let dot = CGPoint(
          x: a.center.x + CGFloat(rng.signed()) * w * 0.3,
          y: a.center.y + CGFloat(rng.signed()) * w * 0.3)
        let r = max(0.6, width * 0.04)
        p.context.fill(
          Path(ellipseIn: CGRect(x: dot.x - r, y: dot.y - r, width: r * 2, height: r * 2)),
          with: .color(zest.scaled(0.6).color.opacity(0.6)))
      }
    }
    // The pith: a thin pale cut edge on one side, wider where the strip turns toward us.
    var edge = p.context
    edge.clip(
      to: Path(
        CGRect(x: -100, y: -100, width: s.size.width + 200, height: s.fillY - s.liquidRY + 100)))
    for i in 1..<slices.count {
      let a = slices[i - 1]
      let b = slices[i]
      let w = max(0.8, width * CGFloat(0.05 + 0.2 * (1 - b.turn)))
      edge.stroke(
        Path {
          $0.move(to: a.left); $0.addLine(to: b.left)
        }, with: .color(pith.opacity(0.95).color),
        style: StrokeStyle(lineWidth: w, lineCap: .round))
    }
    // Shadow edge underneath, and the lamp catching the top of the curl.
    edge.stroke(
      Path { $0.addLines(slices.map(\.right)) }, with: .color(zest.scaled(0.3).color.opacity(0.6)),
      lineWidth: max(0.6, width * 0.06))
    for i in stride(from: 0, to: steps - 6, by: 6)
    where slices[i].light > 0.6 && !slices[i].submerged {
      p.stroke(
        slices[i].left, slices[i + 6].left, width: max(1, width * 0.12),
        color: Ink.tungsten.mixed(Ink.ivory, 0.3),
        opacity: 0.8, stamp: 2)
    }
  }

  // MARK: Citrus wheels and wedges

  /// A citrus disc, painted in strokes like everything else: a rind band lit upper-left, a dry
  /// pith line, translucent flesh in two or three tones, and only a hint of the segments.
  /// `squash` foreshortens it horizontally.
  static func disc(
    _ p: Painter, center: CGPoint, radius r: CGFloat, rotation: Double, squash: CGFloat,
    color: RGBA, half: Bool, _ rng: inout PaintRNG
  ) {
    var c = p.context
    c.translateBy(x: center.x, y: center.y)
    c.rotate(by: .radians(rotation))
    c.scaleBy(x: squash, y: 1)
    if half { c.clip(to: Path(CGRect(x: -r * 1.2, y: -r * 1.2, width: r * 2.4, height: r * 1.2))) }
    let q = Painter(context: c, stamps: p.stamps)
    // Muted toward the bar's palette, never a sticker orange.
    let rind = color.saturated(0.95).mixed(Ink.umber, 0.06)
    let pith = Ink.ivory.mixed(color, 0.3).scaled(0.85)
    let flesh = color.saturated(0.85).mixed(Ink.ivory, 0.12).mixed(Ink.umber, 0.06)
    /// Light from the upper left, 0...1.
    func light(_ a: Double) -> Double { 0.5 + 0.5 * cos(a - 1.25 * .pi) }
    func ring(_ rr: CGFloat, _ n: Int) -> [CGPoint] {
      (0...n).map { i in
        let a = Double(i) / Double(n) * 2 * .pi
        return CGPoint(x: cos(a) * rr, y: sin(a) * rr)
      }
    }
    // Flesh: short strokes radiating from the core, so the segments are implied, not drawn.
    let body = Path(
      ellipseIn: CGRect(x: -r * 0.86, y: -r * 0.86, width: r * 1.72, height: r * 1.72))
    var fc = c
    fc.clip(to: body)
    let fp = Painter(context: fc, stamps: p.stamps)
    fp.context.fill(body, with: .color(flesh.scaled(0.85).color))
    let spokes = 9
    for i in 0..<spokes {
      let a = (Double(i) + rng.signed() * 0.15) / Double(spokes) * 2 * .pi
      for (from, to) in [(0.15, 0.55), (0.45, 0.85)] {
        let mid = (from + to) / 2
        let at = CGPoint(x: cos(a) * r * mid, y: sin(a) * r * mid)
        let tone = band(light(a) * 0.8 + (1 - mid) * 0.2, [0.4, 0.68], wobble: 0.08, rng: &rng)
        let col = [flesh.scaled(0.75), flesh, flesh.mixed(Ink.tungsten, 0.35)][tone]
        fp.dab(
          at: at, length: r * (to - from) * 1.5, width: r * 0.36, angle: a + rng.signed() * 0.1,
          color: col, opacity: 0.85, stamp: BrushStamps.tapered[rng.pick(2)])
      }
    }
    // A few dry pith lines between segments, faint and broken.
    for i in 0..<5 {
      let a = (Double(i) * 1.9 + rng.signed() * 0.3)
      fp.stroke(
        CGPoint(x: cos(a) * r * 0.2, y: sin(a) * r * 0.2),
        CGPoint(x: cos(a) * r * 0.78, y: sin(a) * r * 0.78), width: r * 0.06, color: pith,
        opacity: 0.22, stamp: BrushStamps.dry[rng.pick(2)])
    }
    // Pith ring, then the rind band over it.
    q.strokeAlong(
      ring(r * 0.86, 16), width: { _ in r * 0.08 }, color: { _ in pith },
      opacity: { _ in 0.6 }, stamps: BrushStamps.dry, rng: &rng)
    let rimPoints = ring(r * 0.95, 18)
    q.strokeAlong(
      rimPoints, width: { _ in r * 0.2 },
      color: { t in
        let l = light(t * 2 * .pi)
        return l > 0.7
          ? rind.mixed(Ink.tungsten, 0.3) : l > 0.3 ? rind : rind.scaled(0.5).mixed(Ink.umber, 0.3)
      }, stamps: BrushStamps.tapered, rng: &rng)
  }

  /// A half slice sunk into the drink against the far left wall (Negroni, Americano): mostly
  /// under the surface and stained by the drink, only the rind's arc breaking out of it.
  static func halfWheelInDrink(_ p: Painter, _ s: DrinkStage, color: RGBA, _ rng: inout PaintRNG) {
    let t = LiquidPainting.tones(s)
    let r = min(s.liquidRX * 0.55, scale(s) * 0.27)
    let center = CGPoint(x: s.cx - s.liquidRX * 0.36, y: s.fillY + r * 0.4)
    let rotation = -0.35
    let squash: CGFloat = 0.62
    disc(
      p, center: center, radius: r, rotation: rotation, squash: squash, color: color, half: true,
      &rng)
    // Below the waterline the drink washes over the slice (only the slice, so no hard box).
    let shape = Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
      .applying(
        CGAffineTransform(scaleX: squash, y: 1).concatenating(
          CGAffineTransform(rotationAngle: rotation)
        )
        .concatenating(CGAffineTransform(translationX: center.x, y: center.y)))
    var c = p.context
    c.clip(to: shape)
    let waterline = s.backWaterline(x: center.x) + r * 0.08
    let below = Path(CGRect(x: center.x - r * 1.2, y: waterline, width: r * 2.4, height: r * 2))
    Painter(context: c, stamps: p.stamps).fill(
      below, spacing: r * 0.16, length: r * 0.6, width: r * 0.3, angle: -0.08,
      stamps: BrushStamps.tapered, rng: &rng
    ) { _, g in
      (g.unit() < 0.6 ? t.body : t.deep, 0.3 + g.unit() * 0.2)
    }
  }

  /// A wheel slotted on the rim.
  static func rimWheel(_ p: Painter, _ s: DrinkStage, color: RGBA, slot: Int, _ rng: inout PaintRNG)
  {
    let r = scale(s) * 0.22
    let at = rimPoint(s, slot: slot)
    disc(
      p, center: CGPoint(x: at.x, y: at.y - r * 0.35), radius: r,
      rotation: slot == 0 ? 0.15 : -0.15,
      squash: 0.7, color: color, half: false, &rng)
  }

  /// A wedge perched on the rim: rind underneath, the cut face up.
  static func wedge(_ p: Painter, _ s: DrinkStage, color: RGBA, slot: Int, _ rng: inout PaintRNG) {
    let r = scale(s) * 0.2
    let at = rimPoint(s, slot: slot)
    var c = p.context
    c.translateBy(x: at.x, y: at.y - r * 0.15)
    c.rotate(by: .radians(slot == 0 ? -0.35 : 0.35))
    var rind = Path()
    rind.move(to: CGPoint(x: -r, y: 0))
    rind.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 0, y: r * 1.25))
    rind.addQuadCurve(to: CGPoint(x: -r, y: 0), control: CGPoint(x: 0, y: r * 0.2))
    c.fill(rind, with: .color(color.scaled(0.8).color))
    var face = Path()
    face.move(to: CGPoint(x: -r * 0.95, y: 0))
    face.addQuadCurve(to: CGPoint(x: r * 0.95, y: 0), control: CGPoint(x: 0, y: -r * 0.55))
    face.addQuadCurve(to: CGPoint(x: -r * 0.95, y: 0), control: CGPoint(x: 0, y: r * 0.25))
    c.fill(face, with: .color(color.mixed(Ink.ivory, 0.3).mixed(Ink.tungsten, 0.25).color))
    for i in 1...4 {
      let x = -r * 0.95 + r * 1.9 * CGFloat(i) / 5
      c.stroke(
        Path {
          $0.move(to: CGPoint(x: x, y: r * 0.08)); $0.addLine(to: CGPoint(x: x * 0.8, y: -r * 0.2))
        },
        with: .color(RGBA(hex: 0xF4E6C0).opacity(0.8).color), lineWidth: max(0.6, r * 0.04))
    }
    c.stroke(
      rind, with: .color(color.mixed(Ink.tungsten, 0.4).color.opacity(0.6)),
      lineWidth: max(0.8, r * 0.06))
  }

  static func pineapple(_ p: Painter, _ s: DrinkStage, slot: Int, _ rng: inout PaintRNG) {
    let r = scale(s) * 0.24
    let at = rimPoint(s, slot: slot)
    // Leaves first, fanning up behind the wedge.
    for (i, a) in [-1.9, -1.55, -1.25].enumerated() {
      leaf(
        p, at: CGPoint(x: at.x + r * 0.2, y: at.y - r * 0.6), angle: a,
        length: r * (1.3 - 0.15 * Double(i)),
        width: r * 0.22, base: RGBA(hex: 0x3E5A28), &rng)
    }
    var c = p.context
    c.translateBy(x: at.x, y: at.y)
    c.rotate(by: .radians(-0.2))
    var flesh = Path()
    flesh.move(to: CGPoint(x: -r * 0.8, y: -r * 0.1))
    flesh.addLine(to: CGPoint(x: r * 0.8, y: -r * 0.1))
    flesh.addLine(to: CGPoint(x: r * 0.1, y: -r * 0.95))
    flesh.closeSubpath()
    c.fill(flesh, with: .color(RGBA(hex: 0xE8B83A).color))
    var lit = Path()
    lit.move(to: CGPoint(x: -r * 0.8, y: -r * 0.1))
    lit.addLine(to: CGPoint(x: r * 0.1, y: -r * 0.95))
    lit.addLine(to: CGPoint(x: -r * 0.1, y: -r * 0.1))
    lit.closeSubpath()
    c.fill(lit, with: .color(RGBA(hex: 0xF6D878).color))
    c.fill(
      Path(CGRect(x: -r * 0.85, y: -r * 0.12, width: r * 1.7, height: r * 0.22)),
      with: .color(RGBA(hex: 0x6A4A1E).color))
    for i in 0..<5 {
      let x = -r * 0.7 + CGFloat(i) * r * 0.35
      c.fill(
        Path(ellipseIn: CGRect(x: x, y: -r * 0.08, width: r * 0.14, height: r * 0.12)),
        with: .color(RGBA(hex: 0x9A7A30).color))
    }
  }

  // MARK: Fruit and picks

  /// A glossy sphere lit from the upper left.
  static func sphere(_ p: Painter, at c: CGPoint, r: CGFloat, color: RGBA) {
    func circle(_ center: CGPoint, _ rr: CGFloat) -> Path {
      Path(ellipseIn: CGRect(x: center.x - rr, y: center.y - rr, width: rr * 2, height: rr * 2))
    }
    p.context.fill(circle(c, r), with: .color(color.scaled(0.5).mixed(Ink.violet, 0.2).color))
    p.context.fill(
      circle(CGPoint(x: c.x - r * 0.18, y: c.y - r * 0.18), r * 0.75), with: .color(color.color))
    p.context.fill(
      circle(CGPoint(x: c.x - r * 0.35, y: c.y - r * 0.38), r * 0.22),
      with: .color(Ink.ivory.mixed(color, 0.2).color))
    p.context.stroke(
      Path {
        $0.addArc(
          center: c, radius: r * 0.92, startAngle: .degrees(-20), endAngle: .degrees(70),
          clockwise: false)
      },
      with: .color(Ink.ember.opacity(0.6).color), lineWidth: max(0.6, r * 0.1))
  }

  static func cherry(_ p: Painter, _ s: DrinkStage, slot: Int, _ rng: inout PaintRNG) {
    let r = max(2.5, scale(s) * 0.07)
    let red = RGBA(hex: 0xA8101E)
    let at: CGPoint
    if isInDrink(.cherry, s) {
      // Sunk in the bottom of the bowl, seen through the drink.
      at = CGPoint(x: s.cx + s.innerHalf(s.bowlBottom) * 0.2, y: s.y(s.bowlBottom) - r * 1.1)
    } else {
      let x = s.cx + s.half(0) * (slot == 0 ? 0.2 : -0.25)
      at = CGPoint(x: x, y: topY(s, x: x) - r * 0.6)
    }
    var stem = Path()
    stem.move(to: CGPoint(x: at.x, y: at.y - r * 0.8))
    stem.addQuadCurve(
      to: CGPoint(x: at.x + r * 1.4, y: at.y - r * 3),
      control: CGPoint(x: at.x + r * 0.2, y: at.y - r * 2.4))
    p.context.stroke(stem, with: .color(RGBA(hex: 0x4A3A1A).color), lineWidth: max(0.8, r * 0.18))
    sphere(p, at: at, r: r, color: red)
    if isInDrink(.cherry, s) {
      p.context.fill(
        Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
        with: .color(LiquidPainting.tones(s).body.opacity(0.4).color))
    }
  }

  static func olivePick(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let rim = s.half(0)
    let top = CGPoint(x: s.cx + rim * 0.75, y: s.y(0) - scale(s) * 0.28)
    let bottom = CGPoint(
      x: s.cx - s.liquidRX * 0.15, y: s.fillY + min(s.liquidDepth * 0.7, scale(s) * 0.35))
    p.stroke(
      top, bottom, width: max(1, scale(s) * 0.018), color: RGBA(hex: 0xC8A070), opacity: 1, stamp: 3
    )
    let r = max(2.5, min(s.liquidRX * 0.2, scale(s) * 0.075))
    let t = LiquidPainting.tones(s)
    for k in [0.55, 0.78] as [CGFloat] {
      let at = CGPoint(x: top.x + (bottom.x - top.x) * k, y: top.y + (bottom.y - top.y) * k)
      var c = p.context
      c.translateBy(x: at.x, y: at.y)
      c.rotate(by: .radians(atan2(bottom.y - top.y, bottom.x - top.x)))
      c.scaleBy(x: 1.25, y: 1)
      c.translateBy(x: -at.x, y: -at.y)
      Painter(context: c, stamps: p.stamps).sphere(at: at, r: r, color: RGBA(hex: 0x7A8A30))
      c.fill(
        Path(
          ellipseIn: CGRect(
            x: at.x + r * 0.55, y: at.y - r * 0.28, width: r * 0.5, height: r * 0.56)),
        with: .color(RGBA(hex: 0xC0301E).color))
      if at.y > s.fillY {
        c.fill(
          Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
          with: .color(t.body.mixed(Ink.ivory, 0.3).opacity(0.3).color))
      }
    }
  }

  static func berries(_ p: Painter, _ s: DrinkStage, color: RGBA, slot: Int, _ rng: inout PaintRNG)
  {
    let r = max(2, scale(s) * 0.055)
    for i in 0..<3 {
      let x = s.cx + s.half(0) * (slot == 0 ? 0.25 : -0.3) + CGFloat(i - 1) * r * 1.6
      let at = CGPoint(x: x, y: topY(s, x: x) - r * (i == 1 ? 1.4 : 0.6))
      sphere(p, at: at, r: r, color: color)
      // Drupelets.
      for _ in 0..<5 {
        let d = CGPoint(
          x: at.x + CGFloat(rng.signed()) * r * 0.6, y: at.y + CGFloat(rng.signed()) * r * 0.6)
        p.context.fill(
          Path(
            ellipseIn: CGRect(
              x: d.x - r * 0.12, y: d.y - r * 0.12, width: r * 0.24, height: r * 0.24)),
          with: .color(color.mixed(Ink.ivory, 0.35).opacity(0.7).color))
      }
    }
  }

  static func chili(_ p: Painter, _ s: DrinkStage, slot: Int, _ rng: inout PaintRNG) {
    let at = rimPoint(s, slot: slot)
    let l = scale(s) * 0.35
    var body = Path()
    body.move(to: at)
    body.addQuadCurve(
      to: CGPoint(x: at.x + l * 0.3, y: at.y + l),
      control: CGPoint(x: at.x + l * 0.35, y: at.y + l * 0.3))
    p.context.stroke(
      body, with: .color(RGBA(hex: 0xB0141A).color),
      style: StrokeStyle(lineWidth: l * 0.16, lineCap: .round))
    p.context.stroke(
      body, with: .color(RGBA(hex: 0xF0604A).color.opacity(0.8)),
      style: StrokeStyle(lineWidth: l * 0.04, lineCap: .round))
    p.context.fill(
      Path(
        ellipseIn: CGRect(x: at.x - l * 0.08, y: at.y - l * 0.12, width: l * 0.16, height: l * 0.14)
      ),
      with: .color(RGBA(hex: 0x4A6A20).color))
  }

  // MARK: Herbs and toppings

  static func leaf(
    _ p: Painter, at base: CGPoint, angle: Double, length: CGFloat, width: CGFloat,
    base color: RGBA, _ rng: inout PaintRNG
  ) {
    var c = p.context
    c.translateBy(x: base.x, y: base.y)
    c.rotate(by: .radians(angle))
    var shape = Path()
    shape.move(to: .zero)
    shape.addQuadCurve(to: CGPoint(x: length, y: 0), control: CGPoint(x: length * 0.45, y: -width))
    shape.addQuadCurve(to: .zero, control: CGPoint(x: length * 0.45, y: width))
    // Lit half / shadow half, split along the vein.
    let lit = cos(angle + .pi * 0.75) > 0
    c.fill(shape, with: .color((lit ? color.mixed(Ink.tungsten, 0.25) : color.scaled(0.75)).color))
    var upper = Path()
    upper.move(to: .zero)
    upper.addQuadCurve(to: CGPoint(x: length, y: 0), control: CGPoint(x: length * 0.45, y: -width))
    upper.closeSubpath()
    c.fill(
      upper,
      with: .color(
        (lit ? color.mixed(Ink.ivory, 0.3) : color.mixed(Ink.teal, 0.3).scaled(0.7)).color))
    c.stroke(
      Path {
        $0.move(to: .zero); $0.addLine(to: CGPoint(x: length * 0.9, y: 0))
      },
      with: .color(color.mixed(Ink.ivory, 0.4).opacity(0.7).color),
      lineWidth: max(0.5, width * 0.12))
  }

  static func mint(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let g = scale(s)
    let x = s.cx - s.half(0) * 0.25
    let at = CGPoint(x: x, y: topY(s, x: x) - g * 0.02)
    let green = RGBA(hex: 0x4E7A2C)
    // A bouquet: stems, then leaves fanning up and out, the front ones brightest.
    for i in 0..<9 {
      let a = -.pi / 2 + (Double(i) / 8 - 0.5) * 2.2 + rng.signed() * 0.15
      let reach = g * CGFloat(rng.range(0.1...0.28))
      let base = CGPoint(
        x: at.x + CGFloat(cos(a)) * reach * 0.6, y: at.y + CGFloat(sin(a)) * reach * 0.9)
      leaf(
        p, at: base, angle: a + rng.signed() * 0.3, length: g * CGFloat(rng.range(0.15...0.22)),
        width: g * 0.065, base: green.scaled(rng.range(0.8...1.15)), &rng)
    }
  }

  static func beans(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let r = max(2, s.liquidRX * 0.13)
    for i in 0..<3 {
      let a = Double(i) * 2.1 + 0.4
      let at = CGPoint(
        x: s.cx + CGFloat(cos(a)) * s.liquidRX * 0.3,
        y: s.fillY + CGFloat(sin(a)) * s.liquidRY * 0.3)
      var c = p.context
      c.translateBy(x: at.x, y: at.y)
      c.rotate(by: .radians(a))
      c.fill(
        Path(ellipseIn: CGRect(x: -r, y: -r * 0.6, width: r * 2, height: r * 1.2)),
        with: .color(RGBA(hex: 0x2A140A).color))
      c.fill(
        Path(ellipseIn: CGRect(x: -r * 0.8, y: -r * 0.55, width: r * 1.2, height: r * 0.6)),
        with: .color(RGBA(hex: 0x6A3A1A).color))
      c.stroke(
        Path {
          $0.move(to: CGPoint(x: -r * 0.8, y: 0));
          $0.addQuadCurve(to: CGPoint(x: r * 0.8, y: 0), control: CGPoint(x: 0, y: r * 0.25))
        },
        with: .color(RGBA(hex: 0x120804).color), lineWidth: max(0.5, r * 0.15))
    }
  }

  static func nutmeg(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    for _ in 0..<26 {
      let a = rng.unit() * 2 * .pi
      let d = sqrt(rng.unit()) * 0.7
      let at = CGPoint(
        x: s.cx + CGFloat(cos(a) * d) * s.liquidRX, y: s.fillY + CGFloat(sin(a) * d) * s.liquidRY)
      let r = max(0.5, s.liquidRX * CGFloat(rng.range(0.008...0.02)))
      p.context.fill(
        Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
        with: .color(RGBA(hex: 0x6A3A1A).color))
    }
  }

  static func passionFruit(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let rx = max(s.liquidRX, s.half(0) * 0.6) * 0.42
    let x = s.cx + s.half(0) * 0.1
    let at = CGPoint(x: x, y: topY(s, x: x) - rx * s.k * 0.6)
    let ry = rx * s.k * 1.6
    p.context.fill(
      Path(
        ellipseIn: CGRect(x: at.x - rx, y: at.y - ry, width: rx * 2, height: ry * 2 + rx * 0.25)),
      with: .color(RGBA(hex: 0x4A1A3A).color))
    p.context.fill(
      Path(
        ellipseIn: CGRect(
          x: at.x - rx * 0.88, y: at.y - ry * 0.85, width: rx * 1.76, height: ry * 1.7)),
      with: .color(RGBA(hex: 0xF0B020).color))
    for _ in 0..<14 {
      let a = rng.unit() * 2 * .pi
      let d = sqrt(rng.unit()) * 0.75
      let sp = CGPoint(
        x: at.x + CGFloat(cos(a) * d) * rx * 0.85, y: at.y + CGFloat(sin(a) * d) * ry * 0.8)
      p.context.fill(
        Path(
          ellipseIn: CGRect(
            x: sp.x - rx * 0.05, y: sp.y - rx * 0.035, width: rx * 0.1, height: rx * 0.07)),
        with: .color(RGBA(hex: 0x1A0A06).color))
    }
  }

  static func celery(_ p: Painter, _ s: DrinkStage, _ rng: inout PaintRNG) {
    let g = scale(s)
    let bottom = CGPoint(x: s.cx + s.liquidRX * 0.2, y: s.y(s.bowlBottom) - 4)
    let top = CGPoint(x: s.cx - s.half(0) * 0.55, y: s.y(0) - g * 0.5)
    let t = LiquidPainting.tones(s)
    let green = RGBA(hex: 0x9AB85A)
    p.stroke(bottom, top, width: g * 0.12, color: green.scaled(0.7), opacity: 1, stamp: 0)
    p.stroke(
      bottom, top, width: g * 0.06, color: green.mixed(Ink.ivory, 0.3), opacity: 0.9, stamp: 2)
    // Under the drink line it's stained and dimmer.
    var c = p.context
    c.clip(to: Path(CGRect(x: 0, y: s.fillY, width: s.size.width, height: s.size.height)))
    c.stroke(
      Path {
        $0.move(to: bottom); $0.addLine(to: top)
      }, with: .color(t.body.opacity(0.55).color), lineWidth: g * 0.13)
    for (i, a) in [-2.2, -1.7, -1.2, -0.8].enumerated() {
      leaf(
        p, at: CGPoint(x: top.x + CGFloat(i) * g * 0.02, y: top.y), angle: a, length: g * 0.2,
        width: g * 0.07,
        base: RGBA(hex: 0x5A8A2E), &rng)
    }
  }
}

extension Painter {
  func sphere(at c: CGPoint, r: CGFloat, color: RGBA) {
    GarnishPainting.sphere(self, at: c, r: r, color: color)
  }
}
