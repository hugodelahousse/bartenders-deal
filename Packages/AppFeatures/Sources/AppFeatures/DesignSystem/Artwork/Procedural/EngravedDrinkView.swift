import SwiftUI

/// Spike for #113 direction A, "engraved": the drink as a fine-line engraving, like an old bar
/// menu or a banknote. Cream and gold linework on black, the drink's colour the one fill, a
/// guilloche rosette behind the glass and a hatched bar top under it. Same geometry as
/// `DrinkPainter` (glass profile, perspective rings, liquid level); only the rendering differs.
///
/// Tone comes from line weight, as in a real engraving: vertical hatching across the liquid gets
/// heavier toward the shadow side. Line spacing scales with the art, clamped, so cards get fewer,
/// bolder lines than the hero instead of mush.
struct EngravedDrinkView: View {
  let drink: ProceduralDrink

  var body: some View {
    Canvas(opaque: true, rendersAsynchronously: true) { context, size in
      EngravedPainter(drink: drink, size: size).paint(&context)
    }
    .accessibilityHidden(true)
  }
}

struct EngravedPainter {
  let g: DrinkPainter
  let drink: ProceduralDrink
  let size: CGSize
  /// Hatch spacing.
  let s: CGFloat
  /// Hairline.
  let hair: CGFloat

  static let gold = RGBA(hex: 0xD8B676)
  static let cream = Palette.text

  init(drink: ProceduralDrink, size: CGSize) {
    g = DrinkPainter(drink: drink, size: size)
    self.drink = drink
    self.size = size
    s = min(3.2, max(1.9, g.m * 0.0085))
    hair = max(0.5, g.m * 0.0022)
  }

  var cx: CGFloat { g.cx }
  var m: CGFloat { g.m }
  var ink: RGBA { drink.liquid.alpha < 0.55 ? drink.liquid.mix(Self.gold, 0.35) : drink.liquid }

  func paint(_ context: inout GraphicsContext) {
    let frame = CGRect(origin: .zero, size: size)
    context.fill(Path(frame), with: .color(.black))
    paintRosette(&context)
    paintBarTop(&context)
    if g.profile.body != nil {
      // Opaque cups (tiki, julep, copper, clay) aren't engraved in the spike.
      g.paintOpaqueBody(&context)
      g.paintInGlassGarnishes(&context)
    } else {
      if let foot = g.profile.foot { paintStem(foot: foot, &context) }
      paintGlassBack(&context)
      paintLiquid(&context)
      paintIce(&context)
      paintSurface(&context)
      g.paintInGlassGarnishes(&context)
      paintGlassFront(&context)
    }
    paintRimGarnishes(&context)
    // Below the bar edge everything falls to black for the title.
    context.fill(
      Path(frame),
      with: .linearGradient(
        Gradient(colors: [.clear, .black]),
        startPoint: CGPoint(x: 0, y: barFront),
        endPoint: CGPoint(x: 0, y: barFront + m * 0.09)))
    context.fill(
      Path(frame),
      with: .radialGradient(
        Gradient(colors: [.clear, .black.opacity(0.85)]),
        center: CGPoint(x: cx, y: rosetteCenter.y), startRadius: m * 0.4,
        endRadius: max(size.width, size.height) * 0.8))
  }

  // MARK: Backdrop

  var rosetteCenter: CGPoint { CGPoint(x: cx, y: (g.top + g.baseY) / 2 - g.gh * 0.04) }
  var rosetteRadius: CGFloat {
    min(m * 0.47, max(g.gw, g.gh) * 0.8, rosetteCenter.y - max(0, g.top - g.gh) - 2)
  }

  /// A guilloche rosette: rotated copies of a wavy circle, tinted by the drink.
  func paintRosette(_ context: inout GraphicsContext) {
    let c = rosetteCenter
    let r = rosetteRadius
    let tint = ink.mix(Self.gold, 0.45)
    context.fill(
      Path(CGRect(origin: .zero, size: size)),
      with: .radialGradient(
        Gradient(colors: [ink.opacity(0.16).color, .clear]), center: c, startRadius: 0,
        endRadius: r * 1.1))
    let copies = 22
    let lobes = 9.0
    var rosette = Path()
    for k in 0..<copies {
      let phase = Double(k) / Double(copies) * 2 * .pi / lobes
      for i in 0...180 {
        let t = Double(i) / 180 * 2 * .pi
        let rad = r * (0.04 + 0.88 * (0.5 + 0.5 * cos(lobes * (t + phase))))
        let p = CGPoint(x: c.x + cos(t) * rad, y: c.y + sin(t) * rad)
        if i == 0 { rosette.move(to: p) } else { rosette.addLine(to: p) }
      }
    }
    context.stroke(rosette, with: .color(tint.opacity(0.22).color), lineWidth: hair * 0.8)
    for (k, scale) in [0.96, 1.0].enumerated() {
      let rr = r * scale
      context.stroke(
        Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)),
        with: .color(Self.gold.opacity(k == 0 ? 0.18 : 0.3).color), lineWidth: hair)
    }
  }

  // MARK: Bar top

  var barBack: CGFloat { g.baseY - m * 0.045 }
  var barFront: CGFloat { g.baseY + m * 0.05 }

  /// The bar top: a hatched plane from its back edge to a crisp front edge, and a short hatched
  /// edge face below it.
  func paintBarTop(_ context: inout GraphicsContext) {
    let x0: CGFloat = 0
    let x1 = size.width
    context.fill(
      Path(CGRect(x: x0, y: barBack, width: x1, height: barFront - barBack)),
      with: .color(.black))
    var lines = Path()
    var y = barBack
    var k = 0
    while y < barFront {
      lines.move(to: CGPoint(x: x0, y: y))
      lines.addLine(to: CGPoint(x: x1, y: y))
      k += 1
      // Lines open up toward the viewer.
      y += s * (0.7 + 0.08 * CGFloat(k))
    }
    context.stroke(lines, with: .color(Self.gold.opacity(0.22).color), lineWidth: hair * 0.8)
    // Light pool where the glass stands.
    var pool = context
    pool.translateBy(x: cx, y: g.baseY)
    pool.scaleBy(x: 1, y: 0.18)
    let reach = max(g.gw, (g.profile.foot ?? 0) * g.gw * 2) * 1.4
    pool.fill(
      Path(ellipseIn: CGRect(x: -reach, y: -reach, width: reach * 2, height: reach * 2)),
      with: .radialGradient(
        Gradient(colors: [ink.mix(Self.gold, 0.5).opacity(0.3).color, .clear]),
        center: .zero, startRadius: 0, endRadius: reach))
    context.stroke(
      Path { p in
        p.move(to: CGPoint(x: x0, y: barBack))
        p.addLine(to: CGPoint(x: x1, y: barBack))
      }, with: .color(Self.gold.opacity(0.3).color), lineWidth: hair)
    context.stroke(
      Path { p in
        p.move(to: CGPoint(x: x0, y: barFront))
        p.addLine(to: CGPoint(x: x1, y: barFront))
      }, with: .color(Self.cream.opacity(0.55).color), lineWidth: hair * 1.4)
    var face = Path()
    var fy = barFront + s * 0.8
    while fy < barFront + m * 0.03 {
      face.move(to: CGPoint(x: x0, y: fy))
      face.addLine(to: CGPoint(x: x1, y: fy))
      fy += s * 0.6
    }
    context.stroke(face, with: .color(Self.gold.opacity(0.14).color), lineWidth: hair * 0.7)
    // Contact shadow.
    var shadow = context
    shadow.translateBy(x: cx, y: g.baseY)
    shadow.scaleBy(x: 1, y: 0.16)
    let foot = (g.profile.foot.map { $0 * g.gw } ?? g.halfWidth(g.bowlBottom)) * 1.05
    shadow.fill(
      Path(ellipseIn: CGRect(x: -foot, y: -foot, width: foot * 2, height: foot * 2)),
      with: .radialGradient(
        Gradient(colors: [.black.opacity(0.8), .clear]), center: .zero, startRadius: foot * 0.5,
        endRadius: foot))
  }

  // MARK: Glass

  func paintStem(foot: CGFloat, _ context: inout GraphicsContext) {
    let footR = foot * g.gw
    let footRect = CGRect(
      x: cx - footR, y: g.baseY - footR * DrinkPainter.tilt * 2, width: footR * 2,
      height: footR * DrinkPainter.tilt * 2)
    context.fill(Path(ellipseIn: footRect), with: .color(.black))
    // Concentric rings on the foot.
    for k in 1...3 {
      let inset = footRect.insetBy(
        dx: footR * 0.18 * CGFloat(k), dy: footRect.height / 2 * 0.18 * CGFloat(k))
      context.stroke(
        Path(ellipseIn: inset), with: .color(Self.gold.opacity(0.25).color), lineWidth: hair * 0.8)
    }
    context.stroke(
      Path(ellipseIn: footRect), with: .color(Self.cream.opacity(0.75).color), lineWidth: hair * 1.2
    )
    let stemW = max(hair * 4, m * 0.012)
    let stemTop = g.y(g.bowlBottom)
    let stemBottom = footRect.midY
    for (x, alpha) in [(cx - stemW / 2, 0.8), (cx + stemW / 2, 0.45)] {
      context.stroke(
        Path { p in
          p.move(to: CGPoint(x: x, y: stemTop))
          p.addLine(to: CGPoint(x: x, y: stemBottom))
        }, with: .color(Self.cream.opacity(alpha).color), lineWidth: hair)
    }
    // A knot where the stem meets the bowl.
    let knot = CGRect(
      x: cx - stemW * 0.9, y: stemTop - stemW * 0.2, width: stemW * 1.8, height: stemW * 1.1)
    context.fill(Path(ellipseIn: knot), with: .color(.black))
    context.stroke(
      Path(ellipseIn: knot), with: .color(Self.cream.opacity(0.6).color), lineWidth: hair)
  }

  func paintGlassBack(_ context: inout GraphicsContext) {
    // The glass body is black so the rosette doesn't show through as noise.
    context.fill(g.bowlPath, with: .color(.black.opacity(0.75)))
    context.stroke(
      g.polyline(g.arc(g.ring(0), .pi, 2 * .pi, steps: 24)),
      with: .color(Self.cream.opacity(0.4).color), lineWidth: hair)
  }

  /// Shadow amount across the glass for a point `u` in -1 (left, lit) … 1 (right, shadow).
  func shade(_ u: CGFloat) -> CGFloat {
    min(1, max(0, 0.18 + 0.55 * u + 0.25 * u * u))
  }

  /// Vertical hatching clipped to `path`, heavier toward the shadow side.
  func hatch(
    _ path: Path, color: RGBA, alpha: Double, weight: CGFloat, spacing: CGFloat,
    _ context: inout GraphicsContext
  ) {
    var inside = context
    inside.clip(to: path)
    let box = path.boundingRect
    let half = max(1, g.halfWidth(g.bowlBottom * 0.5))
    var x = box.minX + spacing / 2
    while x < box.maxX {
      let u = (x - cx) / half
      let w = spacing * weight * shade(u)
      if w > hair * 0.35 {
        inside.stroke(
          Path { p in
            p.move(to: CGPoint(x: x, y: box.minY))
            p.addLine(to: CGPoint(x: x, y: box.maxY))
          }, with: .color(color.opacity(alpha).color), lineWidth: w)
      }
      x += spacing
    }
  }

  func paintLiquid(_ context: inout GraphicsContext) {
    let liquid = g.liquidPath
    let box = liquid.boundingRect
    let a = max(0.55, drink.liquid.alpha)
    context.fill(
      liquid,
      with: .linearGradient(
        Gradient(colors: [
          ink.mix(.white, 0.12).opacity(a).color, ink.mix(.black, 0.35).opacity(a).color,
        ]), startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.maxY)))
    context.fill(
      liquid,
      with: .radialGradient(
        Gradient(colors: [ink.mix(.white, 0.35).opacity(0.55).color, .clear]),
        center: CGPoint(x: cx - box.width * 0.28, y: box.minY + box.height * 0.3), startRadius: 0,
        endRadius: box.width * 0.55))
    hatch(liquid, color: .black, alpha: 0.7, weight: 0.6, spacing: s, &context)
    // Contour lines near the bottom: the curve of the glass.
    var inside = context
    inside.clip(to: liquid)
    let v0 = g.liquidTopUnit
    let v1 = g.innerBottomUnit
    for k in 0..<4 {
      let v = v1 - (v1 - v0) * (0.06 + 0.07 * CGFloat(k))
      inside.stroke(
        g.polyline(g.arc(g.ring(v, inset: g.wall), 0.1, .pi - 0.1, steps: 18)),
        with: .color(RGBA.black.opacity(0.45 - 0.08 * Double(k)).color),
        lineWidth: hair * (1.4 - 0.2 * CGFloat(k)))
    }
    if drink.sparkling { paintBubbles(&inside) }
  }

  func paintBubbles(_ context: inout GraphicsContext) {
    var rng = SeededRandom(drink.seed &+ 7)
    let v0 = g.liquidTopUnit
    let v1 = g.innerBottomUnit
    for _ in 0..<22 {
      let v = v0 + (v1 - v0) * CGFloat(rng.next())
      let half = g.halfWidth(v) - g.wall * 2
      let x = cx + half * CGFloat(rng.next() * 1.6 - 0.8)
      let r = s * CGFloat(0.25 + rng.next() * 0.3)
      context.stroke(
        Path(ellipseIn: CGRect(x: x - r, y: g.y(v) - r, width: r * 2, height: r * 2)),
        with: .color(Self.cream.opacity(0.55).color), lineWidth: hair * 0.7)
    }
  }

  func paintSurface(_ context: inout GraphicsContext) {
    let ring = g.ring(g.liquidTopUnit, inset: g.wall)
    let surface = Path(ellipseIn: ring)
    context.fill(surface, with: .color(ink.mix(.white, 0.3).opacity(0.85).color))
    var inside = context
    inside.clip(to: surface)
    var lines = Path()
    var y = ring.minY + s * 0.5
    while y < ring.maxY {
      lines.move(to: CGPoint(x: ring.minX, y: y))
      lines.addLine(to: CGPoint(x: ring.maxX, y: y))
      y += s * 0.75
    }
    inside.stroke(lines, with: .color(RGBA.black.opacity(0.25).color), lineWidth: hair * 0.7)
    context.stroke(
      g.polyline(g.arc(ring, 0, .pi, steps: 24)), with: .color(Self.cream.opacity(0.7).color),
      lineWidth: hair)
  }

  // MARK: Ice

  func paintIce(_ context: inout GraphicsContext) {
    let inner = g.halfWidth(g.liquidTopUnit) - g.wall
    let topY = g.liquidTop
    let bottom = g.innerBottom
    var cubes: [(CGPoint, CGFloat, Double)] = []
    switch drink.ice {
    case .none: return
    case .bigCube:
      let a = inner * 0.95
      cubes = [(CGPoint(x: cx - inner * 0.05, y: topY + a * 0.35), a, -0.12)]
    case .cubes:
      let a = inner * 0.78
      var y = topY - a * 0.15
      var k = 0
      while y + a * 0.6 < bottom {
        cubes.append(
          (
            CGPoint(x: cx + (k % 2 == 0 ? -1 : 1) * inner * 0.12, y: y + a * 0.5), a,
            k % 2 == 0 ? -0.2 : 0.15
          ))
        y += a * 0.82
        k += 1
      }
    case .crushed, .cracked:
      var rng = SeededRandom(drink.seed &+ 3)
      let a = inner * 0.32
      var y = topY
      while y < bottom - a * 0.5 {
        var x = cx - inner + a * 0.6
        while x < cx + inner - a * 0.5 {
          cubes.append((CGPoint(x: x, y: y + a * CGFloat(rng.next() * 0.4)), a, rng.next() - 0.5))
          x += a * 1.05
        }
        y += a * 0.95
      }
    }
    var inside = context
    inside.clip(to: g.vessel(from: 0, to: g.innerBottomUnit, inset: g.wall))
    for (c, a, turn) in cubes { paintCube(at: c, size: a, turn: turn, &inside) }
  }

  /// A cube seen a little from above: top face, front face, side face, each its own tone,
  /// outlined with cream hairlines and hatched on the shadow side.
  func paintCube(at c: CGPoint, size a: CGFloat, turn: Double, _ context: inout GraphicsContext) {
    let h = a * 0.5
    let dx = CGFloat(turn) * a * 0.35
    let depth = a * 0.28
    let tl = CGPoint(x: c.x - h + dx, y: c.y - h)
    let tr = CGPoint(x: c.x + h + dx, y: c.y - h)
    let bl = CGPoint(x: c.x - h + dx, y: c.y + h * 0.9)
    let br = CGPoint(x: c.x + h + dx, y: c.y + h * 0.9)
    let back = CGPoint(x: depth * 0.9, y: -depth)
    let tl2 = CGPoint(x: tl.x + back.x, y: tl.y + back.y)
    let tr2 = CGPoint(x: tr.x + back.x, y: tr.y + back.y)
    let br2 = CGPoint(x: br.x + back.x, y: br.y + back.y)
    let front = Path { p in
      p.addLines([tl, tr, br, bl]); p.closeSubpath()
    }
    let top = Path { p in
      p.addLines([tl, tl2, tr2, tr]); p.closeSubpath()
    }
    let side = Path { p in
      p.addLines([tr, tr2, br2, br]); p.closeSubpath()
    }
    context.fill(front, with: .color(ink.mix(.white, 0.4).opacity(0.35).color))
    context.fill(top, with: .color(Self.cream.mix(ink, 0.2).opacity(0.22).color))
    context.fill(side, with: .color(ink.mix(.black, 0.3).opacity(0.6).color))
    hatch(side, color: .black, alpha: 0.5, weight: 0.5, spacing: s * 0.8, &context)
    let edges = Path { p in
      p.addLines([bl, tl, tr, br, bl])
      p.move(to: tl)
      p.addLine(to: tl2)
      p.addLine(to: tr2)
      p.addLine(to: tr)
      p.move(to: tr2)
      p.addLine(to: br2)
      p.addLine(to: br)
    }
    context.stroke(edges, with: .color(Self.cream.opacity(0.6).color), lineWidth: hair * 0.9)
    // A glint on the lit edge.
    context.stroke(
      Path { p in
        p.move(to: tl)
        p.addLine(to: CGPoint(x: (tl.x + bl.x) / 2, y: (tl.y + bl.y) / 2))
      }, with: .color(Self.cream.opacity(0.9).color), lineWidth: hair * 1.6)
  }

  // MARK: Glass front

  func paintGlassFront(_ context: inout GraphicsContext) {
    let bowl = g.bowlPath
    // Empty glass above the drink: sparse vertical lines at the edges give it volume.
    var glass = context
    glass.clip(to: g.vessel(from: 0, to: g.liquidTopUnit))
    let half = g.rimHalf
    var x = cx - half
    while x < cx + half {
      let u = abs((x - cx) / half)
      if u > 0.72 {
        glass.stroke(
          Path { p in
            p.move(to: CGPoint(x: x, y: g.top - half))
            p.addLine(to: CGPoint(x: x, y: g.liquidTop + half))
          }, with: .color(Self.cream.opacity(0.18 * Double(u)).color), lineWidth: hair * 0.7)
      }
      x += s
    }
    // Thick base with cut flutes for tumblers.
    if g.profile.base > 0 {
      paintFlutes(&context)
    }
    // Inner wall lines.
    for sign: CGFloat in [-1, 1] {
      var inner = Path()
      for k in 0...16 {
        let v = g.bowlBottom * CGFloat(k) / 16 * 0.98
        let p = CGPoint(x: cx + sign * (g.halfWidth(v) - g.wall), y: g.y(v))
        if k == 0 { inner.move(to: p) } else { inner.addLine(to: p) }
      }
      context.stroke(inner, with: .color(Self.cream.opacity(0.22).color), lineWidth: hair * 0.7)
    }
    context.stroke(
      g.wallLine(-1), with: .color(Self.cream.opacity(0.95).color),
      style: StrokeStyle(lineWidth: hair * 1.5, lineCap: .round))
    context.stroke(
      g.wallLine(1), with: .color(Self.cream.opacity(0.55).color),
      style: StrokeStyle(lineWidth: hair * 1.1, lineCap: .round))
    context.stroke(
      g.polyline(g.arc(g.ring(g.bowlBottom), 0, .pi, steps: 24)),
      with: .color(Self.cream.opacity(0.7).color), lineWidth: hair * 1.2)
    // Highlight streak on the lit side.
    let v0 = g.bowlBottom * 0.12
    let v1 = g.bowlBottom * 0.7
    var streak = Path()
    for k in 0...10 {
      let v = v0 + (v1 - v0) * CGFloat(k) / 10
      let p = CGPoint(x: cx - g.halfWidth(v) * 0.78, y: g.y(v))
      if k == 0 { streak.move(to: p) } else { streak.addLine(to: p) }
    }
    context.stroke(
      streak, with: .color(Self.cream.opacity(0.55).color),
      style: StrokeStyle(lineWidth: hair * 1.6, lineCap: .round))
    // Rim.
    let rim = g.ring(0)
    context.stroke(
      g.polyline(g.arc(rim, 0, .pi, steps: 28)), with: .color(Self.cream.opacity(0.95).color),
      lineWidth: hair * 1.3)
    _ = bowl
  }

  /// Cut-glass flutes around the front of a tumbler's base.
  func paintFlutes(_ context: inout GraphicsContext) {
    let v1 = g.bowlBottom
    let v0 = v1 - g.bowlBottom * 0.26
    let ring = g.ring(v1)
    let count = 11
    var flutes = Path()
    for k in 1..<count {
      let a = Double(k) / Double(count) * .pi
      let x = ring.midX + cos(a) * ring.width / 2
      let yb = ring.midY + sin(a) * ring.height / 2
      let half = g.halfWidth(v0)
      let xt = cx + (x - cx) * half / max(1, ring.width / 2)
      flutes.move(to: CGPoint(x: x, y: yb))
      flutes.addLine(to: CGPoint(x: xt, y: g.y(v0) + sin(a) * ring.height / 2 * 0.6))
    }
    context.stroke(flutes, with: .color(Self.cream.opacity(0.35).color), lineWidth: hair * 0.8)
    context.stroke(
      g.polyline(g.arc(g.ring(g.innerBottomUnit, inset: g.wall), 0, .pi, steps: 20)),
      with: .color(Self.cream.opacity(0.4).color), lineWidth: hair)
  }

  // MARK: Garnishes

  func paintRimGarnishes(_ context: inout GraphicsContext) {
    for (index, garnish) in drink.garnishes.enumerated()
    where !garnish.isInGlass(stemmed: g.stemmed) {
      let side = g.side(index)
      switch garnish {
      case .wheel(let color): paintWheel(color, side: side, wedge: false, &context)
      case .wedge(let color): paintWheel(color, side: side, wedge: true, &context)
      case .twist(let color): paintTwist(color, side: side, &context)
      default: g.paintGarnish(garnish, side: side, &context)
      }
    }
  }

  /// A citrus wheel (or half wheel) notched onto the rim: rind, pith ring, segments, hatched
  /// on its shadow half; the rim's front line crosses it so it reads as sitting on the glass.
  func paintWheel(_ color: RGBA, side: CGFloat, wedge: Bool, _ context: inout GraphicsContext) {
    let r = m * 0.07
    let edge = g.rimEdge(side)
    let c = CGPoint(x: edge.x - side * r * 0.15, y: edge.y - r * (wedge ? 0.05 : 0.55))
    let squash = CGAffineTransform(translationX: -c.x, y: -c.y)
      .concatenating(.init(scaleX: 0.78, y: 1))
      .concatenating(.init(rotationAngle: side * 0.22))
      .concatenating(.init(translationX: c.x, y: c.y))
    func disc(_ radius: CGFloat) -> Path {
      if wedge {
        return Path { p in
          p.move(to: c)
          p.addArc(
            center: c, radius: radius, startAngle: .degrees(0), endAngle: .degrees(180),
            clockwise: true)
          p.closeSubpath()
        }.applying(squash)
      }
      return Path(
        ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)
      )
      .applying(squash)
    }
    let tone = color.saturated(0.85)
    context.fill(disc(r), with: .color(tone.mix(.black, 0.25).color))
    context.fill(disc(r * 0.86), with: .color(Self.cream.mix(tone, 0.25).color))
    context.fill(disc(r * 0.78), with: .color(tone.mix(.white, 0.1).color))
    var segments = Path()
    let start = wedge ? 180.0 : 0
    let count = wedge ? 5 : 10
    for k in 0..<count {
      let deg =
        wedge
        ? start + 180 * (Double(k) + 0.5) / Double(count) : 360 * Double(k) / Double(count) + 8
      let a = deg * .pi / 180
      segments.move(to: CGPoint(x: c.x + cos(a) * r * 0.1, y: c.y + sin(a) * r * 0.1))
      segments.addLine(to: CGPoint(x: c.x + cos(a) * r * 0.76, y: c.y + sin(a) * r * 0.76))
    }
    context.stroke(
      segments.applying(squash), with: .color(Self.cream.opacity(0.75).color), lineWidth: hair)
    var shaded = context
    shaded.clip(to: disc(r))
    var lines = Path()
    var x = c.x - r
    while x < c.x + r * 1.2 {
      lines.move(to: CGPoint(x: x, y: c.y - r))
      lines.addLine(to: CGPoint(x: x + r * 0.5, y: c.y + r))
      x += s * 0.9
    }
    shaded.clip(
      to: Path(CGRect(x: c.x - r * 0.1, y: c.y - r * 0.2, width: r * 1.3, height: r * 1.3)))
    shaded.stroke(lines, with: .color(RGBA.black.opacity(0.35).color), lineWidth: hair * 0.8)
    context.stroke(disc(r), with: .color(Self.cream.opacity(0.85).color), lineWidth: hair * 1.1)
    // The rim passes in front of the part inside the glass.
    let rim = g.ring(0)
    var notch = context
    notch.clip(to: disc(r * 1.05))
    notch.stroke(
      g.polyline(g.arc(rim, side > 0 ? 0 : .pi * 0.75, side > 0 ? .pi * 0.25 : .pi, steps: 8)),
      with: .color(Self.cream.opacity(0.95).color), lineWidth: hair * 2)
  }

  /// A corkscrew peel hooked over the rim and hanging down the outside of the glass: a ribbon
  /// that turns as it spirals, wide where its face is toward us and thin where it's edge-on,
  /// contour-hatched on the back-facing turns.
  func paintTwist(_ color: RGBA, side: CGFloat, _ context: inout GraphicsContext) {
    let edge = g.rimEdge(side)
    let drop = min(m * 0.2, g.gh * 0.55)
    let amp = m * 0.022
    let turns = 2.2
    let n = 40
    let tone = color.saturated(0.9)
    var pts: [CGPoint] = []
    var faces: [CGFloat] = []
    // The hook over the rim, then the spiral.
    for k in 0...n {
      let t = CGFloat(k) / CGFloat(n)
      let phase = Double(t) * turns * 2 * .pi
      let x = edge.x + side * (amp * 0.6 + amp * CGFloat(sin(phase)))
      let y = edge.y - m * 0.012 + drop * t
      pts.append(CGPoint(x: x, y: y))
      faces.append(CGFloat(cos(phase)))
    }
    let hook = Path { p in
      p.move(to: CGPoint(x: edge.x - side * m * 0.03, y: edge.y + m * 0.004))
      p.addQuadCurve(
        to: pts[0], control: CGPoint(x: edge.x - side * m * 0.005, y: edge.y - m * 0.03))
    }
    context.stroke(
      hook, with: .color(tone.color), style: StrokeStyle(lineWidth: m * 0.012, lineCap: .round))
    context.stroke(hook, with: .color(Self.cream.opacity(0.7).color), lineWidth: hair * 0.8)
    let width = m * 0.016
    for i in 0..<(pts.count - 1) {
      let a = pts[i]
      let b = pts[i + 1]
      let d = CGPoint(x: b.x - a.x, y: b.y - a.y)
      let l = max(0.001, hypot(d.x, d.y))
      let nrm = CGPoint(x: -d.y / l, y: d.x / l)
      let taper = 1 - 0.55 * CGFloat(i) / CGFloat(pts.count)
      let wa = width * taper * (0.2 + 0.8 * abs(faces[i]))
      let wb = width * taper * (0.2 + 0.8 * abs(faces[i + 1]))
      let quad = Path { p in
        p.move(to: CGPoint(x: a.x + nrm.x * wa, y: a.y + nrm.y * wa))
        p.addLine(to: CGPoint(x: b.x + nrm.x * wb, y: b.y + nrm.y * wb))
        p.addLine(to: CGPoint(x: b.x - nrm.x * wb, y: b.y - nrm.y * wb))
        p.addLine(to: CGPoint(x: a.x - nrm.x * wa, y: a.y - nrm.y * wa))
        p.closeSubpath()
      }
      // The pith side faces us on half the turns.
      let front = faces[i] >= 0
      context.fill(quad, with: .color((front ? tone : Self.cream.mix(tone, 0.3)).color))
      if !front {
        context.stroke(
          Path { p in
            p.move(to: CGPoint(x: a.x + nrm.x * wa, y: a.y + nrm.y * wa))
            p.addLine(to: CGPoint(x: a.x - nrm.x * wa, y: a.y - nrm.y * wa))
          }, with: .color(RGBA.black.opacity(0.35).color), lineWidth: hair * 0.7)
      }
    }
    // Hairline edges.
    let edgeA = g.polyline(pts.map { CGPoint(x: $0.x - width * 0.9, y: $0.y) })
    _ = edgeA
  }
}
