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

  /// Parallel hatching clipped to `path`, heavier toward the shadow side. `angle` 0 is
  /// vertical; tone comes from line weight, as in an engraving.
  func hatch(
    _ path: Path, color: RGBA, alpha: Double, weight: CGFloat, spacing: CGFloat,
    angle: CGFloat = 0, from: CGFloat = -2, _ context: inout GraphicsContext
  ) {
    var inside = context
    inside.clip(to: path)
    let box = path.boundingRect
    let half = max(1, g.halfWidth(g.bowlBottom * 0.5))
    let slant = tan(angle) * box.height
    // Lines are grouped into a few weights so each group is one stroke.
    let buckets = 5
    var groups = [Path](repeating: Path(), count: buckets)
    var x = box.minX - abs(slant) + spacing / 2
    while x < box.maxX + abs(slant) {
      let mid = x + slant / 2
      let u = (mid - cx) / half
      let tone = shade(u)
      if u > from, spacing * weight * tone > hair * 0.35 {
        let b = min(buckets - 1, Int(tone * CGFloat(buckets)))
        groups[b].move(to: CGPoint(x: x, y: box.minY))
        groups[b].addLine(to: CGPoint(x: x + slant, y: box.maxY))
      }
      x += spacing
    }
    for (b, lines) in groups.enumerated() where !lines.isEmpty {
      let w = spacing * weight * (CGFloat(b) + 0.5) / CGFloat(buckets)
      inside.stroke(lines, with: .color(color.opacity(alpha).color), lineWidth: w)
    }
  }

  /// The drink: dark at the walls, glowing toward the middle, vertical hatching that thickens
  /// into the shadow and a second, crossing hatch on the shadow side.
  func paintLiquid(_ context: inout GraphicsContext) {
    let liquid = g.liquidPath
    let box = liquid.boundingRect
    let a = max(0.6, drink.liquid.alpha)
    context.fill(liquid, with: .color(ink.mix(.black, 0.5).opacity(a).color))
    context.fill(
      liquid,
      with: .radialGradient(
        Gradient(colors: [
          ink.saturated(1.2).mix(.white, 0.12).opacity(0.95).color, ink.opacity(0.6).color,
          .clear,
        ]),
        center: CGPoint(x: cx - box.width * 0.08, y: box.midY - box.height * 0.05),
        startRadius: 0, endRadius: max(box.width, box.height) * 0.62))
    hatch(liquid, color: .black, alpha: 0.6, weight: 0.55, spacing: s, &context)
    hatch(
      liquid, color: .black, alpha: 0.45, weight: 0.45, spacing: s * 1.15, angle: 0.6, from: 0.15,
      &context)
    hatch(
      liquid, color: .black, alpha: 0.4, weight: 0.4, spacing: s * 1.15, angle: -0.6, from: 0.55,
      &context)
    // Contour lines near the bottom: the curve of the glass.
    var inside = context
    inside.clip(to: liquid)
    let v0 = g.liquidTopUnit
    let v1 = g.innerBottomUnit
    for k in 0..<4 {
      let v = v1 - (v1 - v0) * (0.05 + 0.06 * CGFloat(k))
      inside.stroke(
        g.polyline(g.arc(g.ring(v, inset: g.wall), 0.1, .pi - 0.1, steps: 18)),
        with: .color(RGBA.black.opacity(0.5 - 0.1 * Double(k)).color),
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
      var rng = SeededRandom(drink.seed &+ 11)
      var y = topY - inner * 0.12
      var k = 0
      while y + inner * 0.45 < bottom {
        let a = inner * CGFloat(0.66 + rng.next() * 0.16)
        let x = cx + inner * CGFloat((k % 2 == 0 ? -0.14 : 0.1) + rng.next() * 0.12 - 0.06)
        cubes.append((CGPoint(x: x, y: y + a * 0.5), a, rng.next() * 0.7 - 0.35))
        y += a * CGFloat(0.78 + rng.next() * 0.12)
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

  /// An engraved cube, seen a little from above. Each face is hatched at its own density (the
  /// top lightest, the shadow side densest) over the drink, which shows through dimmed. Only
  /// the visible edges are drawn: a bright one on the lit side, faint ones elsewhere.
  func paintCube(at c: CGPoint, size a: CGFloat, turn: Double, _ context: inout GraphicsContext) {
    let h = a * 0.5
    let dx = CGFloat(turn) * a * 0.3
    let depth = a * 0.26
    let tl = CGPoint(x: c.x - h + dx, y: c.y - h)
    let tr = CGPoint(x: c.x + h * 0.8 + dx, y: c.y - h * 1.05)
    let bl = CGPoint(x: c.x - h * 0.95 + dx, y: c.y + h * 0.85)
    let br = CGPoint(x: c.x + h * 0.82 + dx, y: c.y + h * 0.8)
    let back = CGPoint(x: depth * 0.95, y: -depth * 0.85)
    let tl2 = CGPoint(x: tl.x + back.x, y: tl.y + back.y)
    let tr2 = CGPoint(x: tr.x + back.x, y: tr.y + back.y)
    let br2 = CGPoint(x: br.x + back.x, y: br.y + back.y)
    let front = Path { p in
      p.addLines([tl, tr, br, bl])
      p.closeSubpath()
    }
    let top = Path { p in
      p.addLines([tl, tl2, tr2, tr])
      p.closeSubpath()
    }
    let side = Path { p in
      p.addLines([tr, tr2, br2, br])
      p.closeSubpath()
    }
    let whole = Path { p in
      p.addLines([tl, tl2, tr2, br2, br, bl])
      p.closeSubpath()
    }
    // The cube dims the drink behind it and occludes cubes further back.
    // Clear ice: paler than the drink, which shows through it, tinted and dimmed.
    context.fill(whole, with: .color(ink.mix(Self.cream, 0.45).opacity(0.4).color))
    context.fill(
      front,
      with: .linearGradient(
        Gradient(colors: [
          Self.cream.mix(ink, 0.3).opacity(0.35).color, ink.mix(Self.cream, 0.2).opacity(0.1).color,
        ]), startPoint: tl, endPoint: br))
    context.fill(top, with: .color(Self.cream.opacity(0.5).color))
    context.fill(side, with: .color(ink.mix(.black, 0.45).opacity(0.55).color))
    var faces = context
    faces.clip(to: top)
    var lines = Path()
    var y = min(tl2.y, tr2.y)
    while y < max(tl.y, tr.y) {
      lines.move(to: CGPoint(x: tl.x - a, y: y))
      lines.addLine(to: CGPoint(x: tr2.x + a, y: y - a * 0.1))
      y += s * 0.9
    }
    faces.stroke(lines, with: .color(Self.cream.opacity(0.45).color), lineWidth: hair * 0.6)
    hatch(
      front, color: .black, alpha: 0.2, weight: 0.22, spacing: s * 1.3, angle: 0.25, from: 0.1,
      &context)
    hatch(side, color: .black, alpha: 0.6, weight: 0.8, spacing: s * 0.75, &context)
    // Edges: bright on the lit side and the top, faint on the shadow side, no back edges.
    context.stroke(
      Path { p in
        p.move(to: bl)
        p.addLine(to: tl)
        p.addLine(to: tl2)
      }, with: .color(Self.cream.opacity(0.95).color),
      style: StrokeStyle(lineWidth: hair * 1.5, lineCap: .round))
    context.stroke(
      Path { p in
        p.move(to: tl)
        p.addLine(to: tr)
        p.addLine(to: tr2)
      }, with: .color(Self.cream.opacity(0.6).color), lineWidth: hair)
    context.stroke(
      Path { p in
        p.move(to: tr)
        p.addLine(to: br)
        p.addLine(to: bl)
      }, with: .color(Self.cream.opacity(0.25).color), lineWidth: hair * 0.8)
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
      context.stroke(
        inner, with: .color(Self.cream.opacity(sign < 0 ? 0.45 : 0.25).color),
        lineWidth: hair * 0.9)
    }
    context.stroke(
      g.wallLine(-1), with: .color(Self.cream.opacity(0.95).color),
      style: StrokeStyle(lineWidth: hair * 2.1, lineCap: .round))
    context.stroke(
      g.wallLine(1), with: .color(Self.cream.opacity(0.6).color),
      style: StrokeStyle(lineWidth: hair * 1.6, lineCap: .round))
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
      lineWidth: hair * 1.8)
    _ = bowl
  }

  /// A cut-crystal base: the solid glass under the drink, faceted into tall prisms around the
  /// front, alternately catching the light and falling into shadow.
  func paintFlutes(_ context: inout GraphicsContext) {
    let v1 = g.bowlBottom
    let v0 = g.innerBottomUnit
    let bottom = g.ring(v1)
    let count = 12
    var base = context
    base.clip(to: g.vessel(from: v0, to: v1))
    base.fill(g.vessel(from: g.innerBottomUnit, to: v1), with: .color(.black.opacity(0.6)))
    for k in 0..<count {
      let a0 = Double(k) / Double(count) * .pi
      let a1 = Double(k + 1) / Double(count) * .pi
      func at(_ a: Double, _ v: CGFloat, _ rect: CGRect) -> CGPoint {
        CGPoint(x: rect.midX + cos(a) * rect.width / 2, y: rect.midY + sin(a) * rect.height / 2)
      }
      let topRing = g.ring(v0)
      let facet = Path { p in
        p.addLines([
          at(a0, v1, bottom), at(a1, v1, bottom), at(a1, v0, topRing), at(a0, v0, topRing),
        ])
        p.closeSubpath()
      }
      // Lit facets face the lamp (left), dark ones turn away.
      let facing = cos((a0 + a1) / 2)
      let lit = k % 2 == 0
      base.fill(
        facet,
        with: .color(
          (lit
            ? Self.cream.opacity(0.08 + 0.2 * max(0, -facing))
            : RGBA.black.opacity(0.35 + 0.2 * max(0, facing))).color))
      if lit {
        base.stroke(
          Path { p in
            p.move(to: at(a0, v1, bottom))
            p.addLine(to: at(a0, v0, topRing))
          }, with: .color(Self.cream.opacity(0.4 * max(0.3, -facing + 0.5)).color),
          lineWidth: hair * 0.8)
      }
    }
    context.stroke(
      g.polyline(g.arc(g.ring(g.innerBottomUnit, inset: g.wall), 0, .pi, steps: 20)),
      with: .color(Self.cream.opacity(0.55).color), lineWidth: hair)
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

  /// A citrus wheel (or half wheel) slotted onto the rim: the cut sits on the glass so the rim
  /// passes in front of its lower part, and the part inside the glass is seen through it,
  /// dimmed. Rind, pith ring, fine segments, hatched on its shadow half.
  func paintWheel(_ color: RGBA, side: CGFloat, wedge: Bool, _ context: inout GraphicsContext) {
    let r = m * 0.05
    let edge = g.rimEdge(side)
    let c = CGPoint(x: edge.x - side * r * 0.2, y: edge.y - r * (wedge ? -0.05 : 0.3))
    let squash = CGAffineTransform(translationX: -c.x, y: -c.y)
      .concatenating(.init(scaleX: 0.8, y: 1))
      .concatenating(.init(rotationAngle: side * 0.12))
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
      ).applying(squash)
    }
    let tone = color.saturated(0.85)
    context.fill(disc(r), with: .color(tone.mix(.black, 0.2).color))
    context.fill(disc(r * 0.88), with: .color(Self.cream.mix(tone, 0.2).color))
    context.fill(
      disc(r * 0.8),
      with: .radialGradient(
        Gradient(colors: [tone.mix(.white, 0.3).color, tone.color]), center: c, startRadius: 0,
        endRadius: r * 0.8))
    var segments = Path()
    let count = wedge ? 4 : 8
    for k in 0..<count {
      let deg =
        wedge ? 180 + 180 * (Double(k) + 0.5) / Double(count) : 360 * Double(k) / Double(count) + 10
      let a = deg * .pi / 180
      segments.move(to: CGPoint(x: c.x + cos(a) * r * 0.14, y: c.y + sin(a) * r * 0.14))
      segments.addLine(to: CGPoint(x: c.x + cos(a) * r * 0.74, y: c.y + sin(a) * r * 0.74))
    }
    context.stroke(
      segments.applying(squash), with: .color(Self.cream.opacity(0.55).color),
      lineWidth: hair * 0.6)
    var shaded = context
    shaded.clip(to: disc(r))
    shaded.clip(
      to: Path(CGRect(x: c.x - r * 0.05, y: c.y - r * 0.1, width: r * 1.2, height: r * 1.2)))
    var lines = Path()
    var x = c.x - r
    while x < c.x + r * 1.2 {
      lines.move(to: CGPoint(x: x, y: c.y - r))
      lines.addLine(to: CGPoint(x: x + r * 0.5, y: c.y + r))
      x += s * 0.8
    }
    shaded.stroke(lines, with: .color(RGBA.black.opacity(0.35).color), lineWidth: hair * 0.7)
    context.stroke(disc(r), with: .color(Self.cream.opacity(0.8).color), lineWidth: hair)
    // Seen through the glass: the part inside the bowl, below the rim, is dimmed.
    var through = context
    through.clip(to: disc(r))
    through.clip(to: g.vessel(from: 0, to: g.bowlBottom))
    through.fill(disc(r), with: .color(.black.opacity(0.35)))
    // The rim crosses the wheel where it's slotted on.
    let rim = g.ring(0)
    through = context
    through.clip(to: disc(r * 1.02))
    through.stroke(
      g.polyline(g.arc(rim, side > 0 ? 0 : .pi * 0.7, side > 0 ? .pi * 0.3 : .pi, steps: 10)),
      with: .color(Self.cream.opacity(0.95).color), lineWidth: hair * 1.8)
    through.stroke(
      g.wallLine(side, from: 0, to: g.bowlBottom * 0.3),
      with: .color(Self.cream.opacity(0.8).color),
      lineWidth: hair * 1.6)
  }

  /// A wide, flat peel draped over the rim in a gentle S: it starts inside the glass, crosses
  /// the rim and hangs down the outside. Contour-hatched across its width, with a cream pith
  /// edge along the top and the rim passing in front of the part inside the glass.
  func paintTwist(_ color: RGBA, side: CGFloat, _ context: inout GraphicsContext) {
    let edge = g.rimEdge(side)
    let p0 = CGPoint(x: edge.x - side * m * 0.06, y: edge.y + m * 0.03)
    let p1 = CGPoint(x: edge.x - side * m * 0.012, y: edge.y - m * 0.05)
    let p2 = CGPoint(x: edge.x + side * m * 0.08, y: edge.y - m * 0.01)
    let p3 = CGPoint(x: edge.x + side * m * 0.025, y: edge.y + min(m * 0.17, g.gh * 0.6))
    let n = 28
    var pts: [CGPoint] = []
    for k in 0...n {
      let t = CGFloat(k) / CGFloat(n)
      let u = 1 - t
      pts.append(
        CGPoint(
          x: u * u * u * p0.x + 3 * u * u * t * p1.x + 3 * u * t * t * p2.x + t * t * t * p3.x,
          y: u * u * u * p0.y + 3 * u * u * t * p1.y + 3 * u * t * t * p2.y + t * t * t * p3.y))
    }
    let width = m * 0.0125
    var upper: [CGPoint] = []
    var lower: [CGPoint] = []
    for i in pts.indices {
      let a = pts[max(0, i - 1)]
      let b = pts[min(pts.count - 1, i + 1)]
      let d = CGPoint(x: b.x - a.x, y: b.y - a.y)
      let l = max(0.001, hypot(d.x, d.y))
      var nrm = CGPoint(x: -d.y / l, y: d.x / l)
      if nrm.y > 0 || (abs(nrm.y) < 0.2 && nrm.x * side < 0) { nrm = CGPoint(x: -nrm.x, y: -nrm.y) }
      let t = CGFloat(i) / CGFloat(n)
      let w = width * (0.3 + 0.7 * sin(min(1, t * 1.15) * .pi))
      upper.append(CGPoint(x: pts[i].x + nrm.x * w, y: pts[i].y + nrm.y * w))
      lower.append(CGPoint(x: pts[i].x - nrm.x * w, y: pts[i].y - nrm.y * w))
    }
    let ribbon = Path { p in
      p.addLines(upper + lower.reversed())
      p.closeSubpath()
    }
    let tone = color.saturated(0.85)
    context.fill(ribbon, with: .color(tone.mix(.black, 0.1).color))
    var inside = context
    inside.clip(to: ribbon)
    // Contour hatching across the peel, heavier toward its lower edge.
    for i in stride(from: 1, to: pts.count - 1, by: 1) {
      let mid = CGPoint(x: (upper[i].x + lower[i].x) / 2, y: (upper[i].y + lower[i].y) / 2)
      inside.stroke(
        Path { p in
          p.move(to: mid)
          p.addLine(to: lower[i])
        }, with: .color(RGBA.black.opacity(0.4).color), lineWidth: hair * 0.75)
    }
    inside.stroke(
      g.polyline(pts), with: .color(tone.mix(.white, 0.35).opacity(0.6).color),
      lineWidth: hair * 0.6)
    // Pith edge along the top, rind edge below.
    context.stroke(
      g.polyline(upper), with: .color(Self.cream.opacity(0.9).color), lineWidth: hair * 1.3)
    context.stroke(
      g.polyline(lower), with: .color(tone.mix(.black, 0.45).color), lineWidth: hair)
    // Inside the glass the peel is behind the front of the rim and seen through the glass.
    var through = context
    through.clip(to: ribbon)
    through.clip(to: g.vessel(from: 0, to: g.bowlBottom))
    through.fill(ribbon, with: .color(.black.opacity(0.35)))
    through = context
    through.clip(to: ribbon)
    through.stroke(
      g.polyline(g.arc(g.ring(0), side > 0 ? 0 : .pi * 0.6, side > 0 ? .pi * 0.4 : .pi, steps: 12)),
      with: .color(Self.cream.opacity(0.95).color), lineWidth: hair * 1.8)
  }
}
