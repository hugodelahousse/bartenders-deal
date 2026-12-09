import SwiftUI

/// Draws a `ProceduralDrink` in the Low Light look: true black, one warm lamp upper left that
/// catches the rim and the lit side of the glass and drink, a teal fill on the shadow side, a
/// pool of light where the glass stands, edges falling off to black. One `Canvas`, no images.
///
/// The drink is laid out in a virtual 2:3 master and framed like a painted illustration
/// (`CocktailIllustration.layout`), so procedural and painted drinks sit at the same place and
/// scale in every slot: the whole master in a 2:3 hero, the 1:1 card crop in Browse.
struct ProceduralDrinkView: View {
  let drink: ProceduralDrink

  var body: some View {
    Canvas(opaque: true, rendersAsynchronously: true) { context, size in
      DrinkPainter(drink: drink, size: size).paint(&context)
    }
    .accessibilityHidden(true)
  }
}

struct DrinkPainter {
  let drink: ProceduralDrink
  let size: CGSize
  let profile: GlassProfile
  /// The right wall of the bowl, unit space, rim → bottom.
  let side: [CGPoint]
  /// Width of the 2:3 master. Garnishes scale with it, not with the glass, so a lime wheel is
  /// the same size on every glass.
  let m: CGFloat
  let cx: CGFloat
  let top: CGFloat
  let gw: CGFloat
  let gh: CGFloat
  /// Where the glass stands.
  let baseY: CGFloat
  /// Hairline that scales with the art.
  let line: CGFloat
  /// Glass wall thickness.
  let wall: CGFloat

  static let lamp = Palette.tungsten
  static let teal = RGBA(hex: 0x3C6A70)
  /// Vertical squash of horizontal circles (rims, liquid surfaces): the camera is a little
  /// above the rim.
  static let tilt: CGFloat = 0.17

  init(drink: ProceduralDrink, size: CGSize) {
    self.drink = drink
    self.size = size
    profile = GlassProfile.of(drink.glass, vShaped: drink.vShaped)
    side = profile.side
    let master = CocktailIllustration.layout(
      imageSize: CGSize(width: 2, height: 3), in: size)
    m = master.width
    // Same box as the painted art: base at ~82% of the master, the glass and its garnish
    // inside 24–82%, as large as its weight allows.
    baseY = master.minY + master.height * 0.815
    let maxH = m * 0.62
    let maxW = m * 0.6
    var h = (m * m * 0.31 * profile.weight / profile.aspect).squareRoot()
    var w = h * profile.aspect
    if h > maxH {
      h = maxH
      w = h * profile.aspect
    }
    if w > maxW {
      w = maxW
      h = w / profile.aspect
    }
    gh = h
    gw = w
    cx = master.midX
    top = baseY - h
    line = max(0.6, m * 0.0035)
    wall = max(1, m * 0.011)
  }

  // MARK: Geometry

  func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: cx + x * gw, y: top + y * gh) }
  func y(_ v: CGFloat) -> CGFloat { top + v * gh }

  /// Half-width of the bowl at unit height `v`, in points.
  func halfWidth(_ v: CGFloat) -> CGFloat {
    guard let first = side.first else { return 0 }
    if v <= first.y { return first.x * gw }
    for i in 1..<side.count where side[i].y >= v {
      let a = side[i - 1]
      let b = side[i]
      let t = b.y == a.y ? 0 : (v - a.y) / (b.y - a.y)
      return (a.x + (b.x - a.x) * t) * gw
    }
    return (side.last?.x ?? 0) * gw
  }

  var rimHalf: CGFloat { halfWidth(0) }
  var bowlBottom: CGFloat { profile.bowlBottom }
  var liquidTopUnit: CGFloat {
    let fill = drink.ice == .crushed ? min(profile.fill, 0.07) : profile.fill
    return fill * bowlBottom
  }
  var innerBottomUnit: CGFloat { bowlBottom - max(profile.base, 0.012) }
  var liquidTop: CGFloat { y(liquidTopUnit) }
  var innerBottom: CGFloat { y(innerBottomUnit) }

  /// A horizontal circle of the glass at unit height `v`, seen from slightly above.
  func ring(_ v: CGFloat, inset: CGFloat = 0) -> CGRect {
    let r = max(0, halfWidth(v) - inset)
    return CGRect(x: cx - r, y: y(v) - r * Self.tilt, width: r * 2, height: r * 2 * Self.tilt)
  }

  /// Points along the ellipse of `rect` from angle `a0` to `a1` (0 = right, π/2 = front).
  func arc(_ rect: CGRect, _ a0: Double, _ a1: Double, steps: Int = 14) -> [CGPoint] {
    (0...steps).map { k in
      let a = a0 + (a1 - a0) * Double(k) / Double(steps)
      return CGPoint(
        x: rect.midX + cos(a) * rect.width / 2, y: rect.midY + sin(a) * rect.height / 2)
    }
  }

  /// The inside of the glass between two heights: the walls, the front of the bottom circle and
  /// the back of the top circle, so a liquid drawn with it shows its whole surface.
  func vessel(from v0: CGFloat, to v1: CGFloat, inset: CGFloat = 0) -> Path {
    let steps = 14
    let vs = (0...steps).map { v0 + (v1 - v0) * CGFloat($0) / CGFloat(steps) }
    let right = vs.map { CGPoint(x: cx + max(0, halfWidth($0) - inset), y: y($0)) }
    var path = Path()
    path.move(to: right[0])
    right.dropFirst().forEach { path.addLine(to: $0) }
    arc(ring(v1, inset: inset), 0, .pi).forEach { path.addLine(to: $0) }
    right.reversed().forEach { path.addLine(to: CGPoint(x: 2 * cx - $0.x, y: $0.y)) }
    arc(ring(v0, inset: inset), .pi, 2 * .pi).forEach { path.addLine(to: $0) }
    path.closeSubpath()
    return path
  }

  var bowlPath: Path { vessel(from: 0, to: bowlBottom) }
  var liquidPath: Path { vessel(from: liquidTopUnit, to: innerBottomUnit, inset: wall) }

  func wallLine(_ sign: CGFloat, from v0: CGFloat = 0, to v1: CGFloat? = nil) -> Path {
    let end = v1 ?? bowlBottom
    var path = Path()
    for k in 0...16 {
      let v = v0 + (end - v0) * CGFloat(k) / 16
      let p = CGPoint(x: cx + sign * halfWidth(v), y: y(v))
      if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    return path
  }

  func polyline(_ points: [CGPoint]) -> Path {
    var path = Path()
    path.addLines(points)
    return path
  }

  // MARK: Paint

  func paint(_ context: inout GraphicsContext) {
    let frame = CGRect(origin: .zero, size: size)
    context.fill(Path(frame), with: .color(.black))
    // The lamp, upper left of the master.
    context.fill(
      Path(frame),
      with: .radialGradient(
        Gradient(colors: [Self.lamp.opacity(0.2).color, Self.lamp.opacity(0.06).color, .clear]),
        center: CGPoint(x: cx - m * 0.42, y: top - m * 0.15), startRadius: 0,
        endRadius: m * 1.1))
    paintFloor(&context)
    if let foot = profile.foot { paintStem(foot: foot, &context) }
    if profile.body != nil {
      paintOpaqueBody(&context)
      paintInGlassGarnishes(&context)
    } else {
      paintGlassBack(&context)
      paintContents(&context)
      paintInGlassGarnishes(&context)
      paintGlassFront(&context)
    }
    if profile.handle { paintHandle(&context) }
    if drink.rim { paintRim(&context) }
    paintRimGarnishes(&context)
    // Edges fall off to black.
    context.fill(
      Path(frame),
      with: .radialGradient(
        Gradient(colors: [.clear, .black.opacity(0.9)]),
        center: CGPoint(x: cx, y: (top + baseY) / 2),
        startRadius: m * 0.42, endRadius: max(size.width, size.height, m) * 0.85))
  }

  /// A pool of warm light on the bar where the glass stands, tinted by the drink, and a
  /// contact shadow under the base.
  func paintFloor(_ context: inout GraphicsContext) {
    let reach = max(gw, (profile.foot ?? 0) * gw * 2) * 1.25
    let pool = CGRect(
      x: cx - reach, y: baseY - reach * 0.2, width: reach * 2, height: reach * 0.4)
    let glow = (profile.body ?? drink.liquid).mix(Self.lamp, 0.45)
    context.fill(
      Path(ellipseIn: pool),
      with: .radialGradient(
        Gradient(colors: [glow.opacity(0.3).color, glow.opacity(0.08).color, .clear]),
        center: CGPoint(x: cx - reach * 0.1, y: baseY), startRadius: 0, endRadius: reach))
    let footR = profile.foot.map { $0 * gw } ?? halfWidth(bowlBottom)
    context.fill(
      Path(
        ellipseIn: CGRect(
          x: cx - footR * 1.05, y: baseY - footR * Self.tilt * 0.9, width: footR * 2.1,
          height: footR * Self.tilt * 2.1)),
      with: .color(.black.opacity(0.55)))
  }

  /// Lit from the left: warmer and brighter on the left, cool teal and dark on the right.
  func shaded(_ color: RGBA, alpha: Double, across half: CGFloat? = nil) -> GraphicsContext.Shading
  {
    let h = half ?? gw / 2
    return .linearGradient(
      Gradient(stops: [
        .init(color: color.mix(Self.lamp, 0.35).opacity(alpha).color, location: 0),
        .init(color: color.opacity(alpha).color, location: 0.4),
        .init(
          color: color.mix(.black, 0.45).mix(Self.teal, 0.18).opacity(alpha).color, location: 1),
      ]), startPoint: CGPoint(x: cx - h, y: 0), endPoint: CGPoint(x: cx + h, y: 0))
  }

  /// Tungsten on the left fading to a cool, dim edge on the right.
  func lightAcross(_ strength: Double, half: CGFloat? = nil) -> GraphicsContext.Shading {
    let h = half ?? gw / 2
    return .linearGradient(
      Gradient(colors: [
        Self.lamp.opacity(strength).color, RGBA.white.opacity(strength * 0.3).color,
        Self.teal.mix(.white, 0.3).opacity(strength * 0.3).color,
      ]), startPoint: CGPoint(x: cx - h, y: 0), endPoint: CGPoint(x: cx + h, y: 0))
  }

  // MARK: Stemware

  func paintStem(foot: CGFloat, _ context: inout GraphicsContext) {
    let footR = foot * gw
    let footRect = CGRect(
      x: cx - footR, y: baseY - footR * Self.tilt * 2, width: footR * 2,
      height: footR * Self.tilt * 2)
    // Foot: a thin disc, lit along its front edge.
    context.fill(Path(ellipseIn: footRect), with: .color(.white.opacity(0.05)))
    context.stroke(
      polyline(arc(footRect, 0.15, .pi - 0.1)), with: lightAcross(0.75, half: footR),
      style: StrokeStyle(lineWidth: line * 1.3, lineCap: .round))
    context.stroke(
      polyline(arc(footRect, .pi + 0.2, 2 * .pi - 0.2)),
      with: .color(RGBA.white.opacity(0.14).color), lineWidth: line * 0.7)
    // Stem: a glass rod, lit on its left edge.
    let stemW = max(line * 2, m * 0.014)
    let stemTop = y(bowlBottom) - line
    let stem = CGRect(
      x: cx - stemW / 2, y: stemTop, width: stemW, height: footRect.midY - stemTop)
    var stemPath = Path(roundedRect: stem, cornerRadius: stemW / 2)
    // Flares into the foot and the bowl.
    stemPath.addEllipse(
      in: CGRect(
        x: cx - stemW * 1.6, y: footRect.midY - stemW * 0.9, width: stemW * 3.2,
        height: stemW * 1.4))
    context.fill(
      stemPath,
      with: .linearGradient(
        Gradient(colors: [
          Self.lamp.opacity(0.55).color, RGBA.white.opacity(0.12).color,
          Self.teal.opacity(0.2).color,
        ]), startPoint: CGPoint(x: stem.minX, y: 0), endPoint: CGPoint(x: stem.maxX, y: 0)))
  }

  // MARK: Glass

  func paintGlassBack(_ context: inout GraphicsContext) {
    let bowl = bowlPath
    // Faint glass body, a touch of teal in the shadow.
    context.fill(
      bowl,
      with: .linearGradient(
        Gradient(colors: [RGBA.white.opacity(0.05).color, Self.teal.opacity(0.08).color]),
        startPoint: CGPoint(x: cx - gw / 2, y: 0), endPoint: CGPoint(x: cx + gw / 2, y: 0)))
    // The back of the rim, seen through the glass.
    context.stroke(
      polyline(arc(ring(0), .pi, 2 * .pi, steps: 20)),
      with: .color(RGBA.white.opacity(0.22).color), lineWidth: line)
  }

  func paintGlassFront(_ context: inout GraphicsContext) {
    let bowl = bowlPath
    var inside = context
    inside.clip(to: bowl)
    // Wall thickness: a band along the inside of the walls.
    inside.stroke(bowl, with: .color(.white.opacity(0.06)), lineWidth: wall * 2)
    // Thick tumbler floor, tinted by the drink above it.
    if profile.base > 0 {
      let floor = vessel(from: innerBottomUnit, to: bowlBottom)
      inside.fill(
        floor, with: shaded(drink.liquid.mix(.white, 0.25), alpha: drink.liquid.alpha * 0.4))
      inside.stroke(
        polyline(arc(ring(innerBottomUnit, inset: wall), 0, .pi)),
        with: lightAcross(0.35), lineWidth: line)
    }
    // Walls: crisp where the lamp catches the left, lost in shadow on the right.
    context.stroke(
      wallLine(-1), with: .color(Self.lamp.opacity(0.75).color),
      style: StrokeStyle(lineWidth: line * 1.2, lineCap: .round))
    context.stroke(
      wallLine(1), with: .color(Self.teal.mix(.white, 0.35).opacity(0.35).color),
      style: StrokeStyle(lineWidth: line, lineCap: .round))
    // Bottom edge.
    context.stroke(
      polyline(arc(ring(bowlBottom), 0, .pi)), with: lightAcross(0.45),
      style: StrokeStyle(lineWidth: line, lineCap: .round))
    paintHighlights(&context)
    // Rim: the front edge, hottest near the lamp.
    let rim = ring(0)
    context.stroke(
      polyline(arc(rim, 0, .pi, steps: 20)), with: lightAcross(0.95),
      style: StrokeStyle(lineWidth: line * 1.3, lineCap: .round))
    context.stroke(
      polyline(arc(rim, .pi * 0.62, .pi * 0.95, steps: 8)),
      with: .color(Palette.text.opacity(0.7).color),
      style: StrokeStyle(lineWidth: line * 1.5, lineCap: .round))
  }

  /// Two reflections of the lamp: a long one on the lit side, a short one on the far side.
  func paintHighlights(_ context: inout GraphicsContext) {
    let v0 = bowlBottom * 0.1
    let v1 = bowlBottom * (profile.foot == nil ? 0.78 : 0.62)
    func streak(_ sign: CGFloat, _ inset: CGFloat, _ a: CGFloat, _ b: CGFloat, _ width: CGFloat)
      -> Path
    {
      var path = Path()
      let steps = 10
      let left = (0...steps).map { k -> CGPoint in
        let v = a + (b - a) * CGFloat(k) / CGFloat(steps)
        return CGPoint(x: cx + sign * halfWidth(v) * inset, y: y(v))
      }
      let right = left.enumerated().map { k, p in
        let taper = sin(Double(k) / Double(steps) * .pi)
        return CGPoint(x: p.x + width * taper, y: p.y)
      }
      path.addLines(left)
      right.reversed().forEach { path.addLine(to: $0) }
      path.closeSubpath()
      return path
    }
    context.fill(
      streak(-1, 0.72, v0, v1, m * 0.022),
      with: .linearGradient(
        Gradient(colors: [Palette.text.opacity(0.5).color, Self.lamp.opacity(0.12).color]),
        startPoint: CGPoint(x: 0, y: y(v0)), endPoint: CGPoint(x: 0, y: y(v1))))
    context.fill(
      streak(1, 0.8, v0 + (v1 - v0) * 0.1, v0 + (v1 - v0) * 0.45, -m * 0.01),
      with: .color(RGBA.white.opacity(0.16).color))
  }

  // MARK: Contents

  func paintContents(_ context: inout GraphicsContext) {
    var inside = context
    inside.clip(to: bowlPath)
    let liquidShape = liquidPath
    let surface = ring(liquidTopUnit, inset: wall)
    let alpha = drink.liquid.alpha
    var liquid = inside
    liquid.clip(to: liquidShape)
    liquid.fill(liquidShape, with: shaded(drink.liquid, alpha: alpha))
    // Depth: deeper and darker toward the bottom.
    liquid.fill(
      liquidShape,
      with: .linearGradient(
        Gradient(colors: [
          .clear, drink.liquid.mix(.black, 0.7).opacity(0.25 + 0.3 * alpha).color,
        ]), startPoint: CGPoint(x: 0, y: liquidTop), endPoint: CGPoint(x: 0, y: innerBottom)))
    if let sink = drink.sink {
      liquid.fill(
        liquidShape,
        with: .linearGradient(
          Gradient(colors: [.clear, sink.opacity(0.6).color, sink.mix(.black, 0.3).color]),
          startPoint: CGPoint(x: 0, y: liquidTop + (innerBottom - liquidTop) * 0.45),
          endPoint: CGPoint(x: 0, y: innerBottom)))
    }
    // The lamp passing through the drink: one broad, lighter plane on the lit side.
    var plane = Path()
    let depth = innerBottom - liquidTop
    plane.move(to: CGPoint(x: cx - gw * 0.38, y: liquidTop))
    plane.addLine(to: CGPoint(x: cx - gw * 0.02, y: liquidTop))
    plane.addLine(to: CGPoint(x: cx - gw * 0.16, y: liquidTop + depth * 0.95))
    plane.addLine(to: CGPoint(x: cx - gw * 0.42, y: liquidTop + depth * 0.7))
    plane.closeSubpath()
    liquid.fill(plane, with: .color(Self.lamp.opacity(0.1 + 0.08 * alpha).color))
    if drink.sparkling { paintBubbles(&liquid) }
    // Surface: lighter, catching the lamp at its far edge (the meniscus).
    let top = drink.float ?? drink.liquid
    if let float = drink.float {
      let band = vessel(
        from: liquidTopUnit, to: liquidTopUnit + (innerBottomUnit - liquidTopUnit) * 0.16,
        inset: wall)
      inside.fill(band, with: shaded(float, alpha: 0.95))
    }
    inside.fill(
      Path(ellipseIn: surface),
      with: shaded(
        top.mix(Self.lamp, 0.2), alpha: min(1, top.alpha + 0.1), across: surface.width / 2))
    paintIce(&inside)
    if let foam = drink.foam { paintFoam(foam, &inside) }
    if drink.foam == nil || drink.ice == .crushed {
      inside.stroke(
        polyline(arc(surface, .pi * 1.05, .pi * 1.7, steps: 10)),
        with: .color(Self.lamp.mix(.white, 0.3).opacity(0.75).color),
        style: StrokeStyle(lineWidth: line * 1.2, lineCap: .round))
      inside.stroke(
        polyline(arc(surface, 0.1, .pi - 0.1)), with: lightAcross(0.3),
        style: StrokeStyle(lineWidth: line * 0.8, lineCap: .round))
    }
  }

  func paintFoam(_ foam: RGBA, _ context: inout GraphicsContext) {
    let depth = max((innerBottomUnit - liquidTopUnit) * 0.16, 0.03)
    let band = vessel(from: liquidTopUnit, to: liquidTopUnit + depth, inset: wall)
    context.fill(
      band,
      with: .linearGradient(
        Gradient(colors: [foam.mix(Self.lamp, 0.12).color, foam.mix(drink.liquid, 0.45).color]),
        startPoint: CGPoint(x: 0, y: liquidTop),
        endPoint: CGPoint(x: 0, y: y(liquidTopUnit + depth))))
    let surface = ring(liquidTopUnit, inset: wall)
    context.fill(
      Path(ellipseIn: surface),
      with: shaded(foam.mix(Self.lamp, 0.1), alpha: 1, across: surface.width / 2))
    // A few soft bubbles in the foam.
    var random = SeededRandom(drink.seed &+ 5)
    var dots = Path()
    for _ in 0..<10 {
      let a = random.in(0...(2 * Double.pi))
      let d = random.in(0.1...0.85)
      let p = CGPoint(
        x: surface.midX + cos(a) * d * surface.width / 2,
        y: surface.midY + sin(a) * d * surface.height / 2)
      let r = m * random.in(0.003...0.007)
      dots.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
    context.fill(dots, with: .color(foam.mix(.black, 0.2).opacity(0.5).color))
  }

  // MARK: Ice and bubbles

  /// One cube, seen a little from above: front face, top face, and the shaded right face.
  func paintCube(
    center c: CGPoint, side s: CGFloat, angle: Double, _ context: inout GraphicsContext
  ) {
    let t = CGAffineTransform(rotationAngle: angle)
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: x, y: y).applying(t).applying(.init(translationX: c.x, y: c.y))
    }
    let h = s / 2
    let d = CGPoint(x: s * 0.2, y: -s * 0.3)
    let tl = p(-h, -h + s * 0.15)
    let tr = p(h * 0.8, -h + s * 0.15)
    let br = p(h * 0.8, h)
    let bl = p(-h, h)
    let tl2 = CGPoint(x: tl.x + d.x, y: tl.y + d.y)
    let tr2 = CGPoint(x: tr.x + d.x, y: tr.y + d.y)
    let br2 = CGPoint(x: br.x + d.x, y: br.y + d.y)
    func quad(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ e: CGPoint) -> Path {
      var path = Path()
      path.addLines([a, b, c, e])
      path.closeSubpath()
      return path
    }
    let submerged = c.y > liquidTop
    let tint = submerged ? drink.liquid.mix(.white, 0.45) : RGBA(hex: 0xDCE6E4)
    let a = submerged ? 0.22 + 0.15 * drink.liquid.alpha : 0.32
    context.fill(quad(tl, tr, br, bl), with: .color(tint.opacity(a).color))
    context.fill(
      quad(tl, tl2, tr2, tr), with: .color(tint.mix(.white, 0.5).opacity(a + 0.12).color))
    context.fill(quad(tr, tr2, br2, br), with: .color(Self.teal.mix(tint, 0.4).opacity(a).color))
    // One crisp highlight on the lit edges.
    context.stroke(
      polyline([bl, tl, tl2, tr2]), with: .color(Self.lamp.mix(.white, 0.4).opacity(0.7).color),
      style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
    context.stroke(
      polyline([tl, tr, br]), with: .color(RGBA.white.opacity(0.18).color),
      style: StrokeStyle(lineWidth: line * 0.7, lineJoin: .round))
  }

  /// Irregular pale chips, in three tones, as three paths.
  func paintChips(
    count: Int, radius: ClosedRange<CGFloat>, seed: UInt64, _ context: inout GraphicsContext,
    position: (inout SeededRandom) -> CGPoint
  ) {
    var random = SeededRandom(seed)
    var tones = [Path(), Path(), Path()]
    var edges = Path()
    for i in 0..<count {
      let c = position(&random)
      let r = random.in(radius)
      var chip = Path()
      let start = random.in(0...1.0)
      for k in 0..<5 {
        let a = (Double(k) + start) / 5 * 2 * .pi
        let d = r * random.in(0.65...1.1)
        let p = CGPoint(x: c.x + cos(a) * d, y: c.y + sin(a) * d * 0.85)
        if k == 0 { chip.move(to: p) } else { chip.addLine(to: p) }
        if k == 3 && i.isMultiple(of: 3) {
          edges.move(to: p)
          edges.addLine(to: CGPoint(x: c.x - r * 0.7, y: c.y - r * 0.4))
        }
      }
      chip.closeSubpath()
      tones[i % 3].addPath(chip)
    }
    context.fill(tones[0], with: .color(RGBA(hex: 0xE8EEEC, alpha: 0.42).color))
    context.fill(tones[1], with: .color(Self.teal.mix(.white, 0.55).opacity(0.3).color))
    context.fill(tones[2], with: .color(RGBA(hex: 0xC8C0D8, alpha: 0.24).color))
    context.stroke(
      edges, with: .color(Self.lamp.mix(.white, 0.5).opacity(0.7).color),
      style: StrokeStyle(lineWidth: line, lineCap: .round))
  }

  func paintIce(_ context: inout GraphicsContext) {
    var random = SeededRandom(drink.seed)
    let depth = innerBottom - liquidTop
    let inner = halfWidth((liquidTopUnit + innerBottomUnit) / 2) - wall
    switch drink.ice {
    case .none:
      break
    case .bigCube:
      let s = min(inner * 1.25, depth * 0.95)
      let c = CGPoint(x: cx - inner * 0.08, y: innerBottom - s * 0.5)
      paintCube(center: c, side: s, angle: random.in(-0.06...0.06), &context)
    case .cubes:
      let s = min(inner * 0.95, max(depth * 0.42, inner * 0.6))
      var yy = innerBottom - s * 0.5
      var flip = random.next() > 0.5 ? 1.0 : -1.0
      var cubes: [(CGPoint, Double)] = []
      while yy > liquidTop - s * 0.1 {
        cubes.append(
          (CGPoint(x: cx + flip * inner * random.in(0.1...0.32), y: yy), random.in(-0.3...0.3)))
        yy -= s * random.in(0.72...0.85)
        flip = -flip
      }
      for (c, a) in cubes.reversed() { paintCube(center: c, side: s, angle: a, &context) }
    case .crushed:
      let area = inner * 2 * depth
      let r = m * 0.022
      paintChips(
        count: min(70, max(14, Int(area / (r * r * 2.2)))), radius: (r * 0.6)...r,
        seed: drink.seed &+ 1, &context
      ) { random in
        let v = random.in(liquidTopUnit...innerBottomUnit)
        let w = halfWidth(v) - wall
        return CGPoint(x: cx + random.in(-1.0...1.0) * w * 0.9, y: y(v))
      }
      paintIceMound(&context)
    case .cracked:
      let count = max(4, Int(depth / (inner * 0.55)) * 2)
      var shards = [Path(), Path()]
      var edges = Path()
      for i in 0..<count {
        let r = inner * random.in(0.32...0.45)
        let c = CGPoint(
          x: cx + (i.isMultiple(of: 2) ? -1 : 1) * inner * random.in(0.15...0.45),
          y: innerBottom - r * 0.8 - CGFloat(i / 2) * depth / CGFloat(max(1, count / 2)))
        var shard = Path()
        var points: [CGPoint] = []
        for k in 0..<5 {
          let a = Double(k) / 5 * 2 * .pi + random.in(-0.3...0.3)
          let d = r * random.in(0.7...1.1)
          points.append(CGPoint(x: c.x + cos(a) * d, y: c.y + sin(a) * d))
        }
        shard.addLines(points)
        shard.closeSubpath()
        shards[i % 2].addPath(shard)
        edges.addLines([points[2], points[3], points[4]])
      }
      context.fill(shards[0], with: .color(drink.liquid.mix(.white, 0.5).opacity(0.3).color))
      context.fill(shards[1], with: .color(Self.teal.mix(.white, 0.5).opacity(0.24).color))
      context.stroke(
        edges, with: .color(Self.lamp.mix(.white, 0.4).opacity(0.6).color),
        style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
    }
  }

  /// Crushed ice heaped in a dome just above the rim.
  func paintIceMound(_ context: inout GraphicsContext) {
    let rim = ring(0, inset: wall)
    let height = m * 0.05
    var dome = Path()
    dome.addLines(arc(rim, 0, .pi, steps: 10))
    dome.addQuadCurve(
      to: CGPoint(x: rim.maxX, y: rim.midY),
      control: CGPoint(x: rim.midX, y: rim.minY - height * 2))
    dome.closeSubpath()
    context.fill(dome, with: shaded(RGBA(hex: 0xC8D2D0), alpha: 0.45, across: rim.width / 2))
    let r = m * 0.022
    paintChips(count: 22, radius: (r * 0.6)...r, seed: drink.seed &+ 7, &context) { random in
      let x = random.in(-0.9...0.9)
      let lift = (1 - x * x) * height * random.in(0.2...1.0)
      return CGPoint(x: rim.midX + x * rim.width / 2, y: rim.midY - lift)
    }
  }

  func paintBubbles(_ context: inout GraphicsContext) {
    var random = SeededRandom(drink.seed &+ 3)
    var bubbles = Path()
    let depth = innerBottom - liquidTop
    // A few streams rising from the bottom, bubbles growing as they rise.
    for _ in 0..<3 {
      let x = cx + random.in(-0.32...0.32) * gw
      let count = 6
      for k in 0..<count {
        let t = CGFloat(k) / CGFloat(count)
        let r = m * (0.003 + 0.004 * t) * random.in(0.8...1.2)
        let p = CGPoint(
          x: x + random.in(-0.01...0.01) * gw, y: innerBottom - depth * (0.05 + 0.9 * t))
        bubbles.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
      }
    }
    for _ in 0..<8 {
      let r = m * random.in(0.003...0.006)
      let p = CGPoint(
        x: cx + random.in(-0.4...0.4) * gw, y: random.in(liquidTop...max(liquidTop, innerBottom)))
      bubbles.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
    context.stroke(bubbles, with: .color(Palette.text.opacity(0.4).color), lineWidth: line * 0.7)
  }

  // MARK: Opaque vessels

  func paintOpaqueBody(_ context: inout GraphicsContext) {
    guard let body = profile.body else { return }
    let bowl = bowlPath
    context.fill(bowl, with: shaded(body, alpha: 1))
    var inside = context
    inside.clip(to: bowl)
    switch drink.glass {
    case .tiki:
      // Carved bands and a face.
      for v in [0.2, 0.8] {
        inside.fill(
          Path(CGRect(x: cx - gw, y: y(v), width: gw * 2, height: gh * 0.035)),
          with: .color(.black.opacity(0.35)))
        inside.fill(
          Path(CGRect(x: cx - gw, y: y(v) - gh * 0.008, width: gw * 2, height: gh * 0.01)),
          with: .color(Self.lamp.opacity(0.25).color))
      }
      for side in [-1.0, 1.0] {
        let eye = CGRect(
          x: cx + side * gw * 0.15 - gw * 0.08, y: y(0.4), width: gw * 0.16, height: gh * 0.06)
        inside.fill(Path(ellipseIn: eye), with: .color(.black.opacity(0.5)))
        inside.fill(
          Path(ellipseIn: eye.insetBy(dx: eye.width * 0.3, dy: eye.height * 0.25)),
          with: .color(Self.lamp.opacity(0.25).color))
      }
      inside.fill(
        Path(
          roundedRect: CGRect(x: cx - gw * 0.2, y: y(0.58), width: gw * 0.4, height: gh * 0.07),
          cornerRadius: gh * 0.03),
        with: .color(.black.opacity(0.45)))
      inside.fill(
        Path(CGRect(x: cx - gw * 0.04, y: y(0.43), width: gw * 0.08, height: gh * 0.12)),
        with: .color(body.mix(Self.lamp, 0.3).opacity(0.5).color))
    case .julepCup:
      // Polished silver in long vertical bands.
      for (x, a) in [(-0.34, 0.5), (-0.18, 0.18), (0.12, 0.12), (0.3, 0.2)] as [(CGFloat, Double)] {
        inside.fill(
          Path(CGRect(x: cx + x * gw, y: top, width: gw * 0.07, height: gh)),
          with: .color(Palette.text.opacity(a).color))
      }
      // Beaded foot.
      inside.fill(
        Path(CGRect(x: cx - gw, y: y(0.88), width: gw * 2, height: gh * 0.025)),
        with: .color(.black.opacity(0.3)))
    case .copperMug:
      // Hammered copper: small facets catching the lamp.
      var random = SeededRandom(drink.seed &+ 13)
      var facets = Path()
      for _ in 0..<16 {
        let p = point(random.in(-0.45...0.15), random.in(0.08...0.92))
        let r = gw * random.in(0.04...0.07)
        facets.addEllipse(in: CGRect(x: p.x - r, y: p.y - r * 0.8, width: r * 2, height: r * 1.6))
      }
      inside.fill(facets, with: .color(Self.lamp.opacity(0.16).color))
    default:
      break
    }
    // Specular streak.
    inside.fill(
      Path(CGRect(x: cx - gw * 0.3, y: top + gh * 0.06, width: gw * 0.06, height: gh * 0.8)),
      with: .linearGradient(
        Gradient(colors: [.white.opacity(0.4), .clear]), startPoint: CGPoint(x: 0, y: top),
        endPoint: CGPoint(x: 0, y: top + gh * 0.9)))
    // Bottom edge in shadow, lip lit.
    context.stroke(
      polyline(arc(ring(bowlBottom), 0, .pi)), with: .color(.black.opacity(0.5)),
      lineWidth: line * 1.5)
    // The opening: the drink, mostly hidden, then the ice.
    let opening = ring(0, inset: wall)
    context.fill(Path(ellipseIn: ring(0)), with: .color(body.mix(.black, 0.5).color))
    context.fill(
      Path(ellipseIn: opening),
      with: shaded(drink.liquid.mix(.black, 0.45), alpha: 1, across: opening.width / 2))
    context.stroke(
      Path(ellipseIn: ring(0)), with: lightAcross(0.9),
      style: StrokeStyle(lineWidth: line * 1.5))
    if drink.ice == .crushed {
      paintIceMound(&context)
    } else if drink.ice != .none {
      let s = opening.width * 0.32
      paintCube(
        center: CGPoint(x: opening.midX - s * 0.3, y: opening.midY - s * 0.15), side: s,
        angle: -0.2, &context)
    }
  }

  func paintHandle(_ context: inout GraphicsContext) {
    var handle = Path()
    let x = rimHalf / gw * 0.98
    let end: CGFloat = profile.body == nil ? 0.5 : 0.75
    handle.move(to: point(x - 0.02, 0.14))
    handle.addCurve(
      to: point(x - 0.02, end), control1: point(x + 0.4, 0.1), control2: point(x + 0.42, end - 0.08)
    )
    if let body = profile.body {
      context.stroke(
        handle, with: .color(body.mix(.black, 0.4).color),
        style: StrokeStyle(lineWidth: gw * 0.1, lineCap: .round))
      context.stroke(
        handle, with: .color(Self.lamp.opacity(0.4).color),
        style: StrokeStyle(lineWidth: line * 1.2, lineCap: .round))
    } else {
      context.stroke(
        handle, with: .color(RGBA.white.opacity(0.1).color),
        style: StrokeStyle(lineWidth: wall * 2.4, lineCap: .round))
      context.stroke(
        handle, with: .color(Self.lamp.opacity(0.45).color),
        style: StrokeStyle(lineWidth: line, lineCap: .round))
    }
  }

  /// Salt or sugar crusted on the outside of the rim: a broken band of ivory grains.
  func paintRim(_ context: inout GraphicsContext) {
    let rim = ring(0)
    let band = m * 0.018
    var random = SeededRandom(drink.seed &+ 17)
    var grains = Path()
    var back = Path()
    for k in 0..<110 {
      let a = Double(k) / 110 * 2 * .pi + random.in(-0.02...0.02)
      let drop = random.in(0...1.0) * band
      let p = CGPoint(
        x: rim.midX + cos(a) * rim.width / 2, y: rim.midY + sin(a) * rim.height / 2 + drop)
      let r = m * random.in(0.003...0.006)
      let grain = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
      if sin(a) >= 0 { grains.addEllipse(in: grain) } else { back.addEllipse(in: grain) }
    }
    context.fill(back, with: .color(Palette.text.opacity(0.35).color))
    context.fill(grains, with: lightAcross(1, half: rim.width / 2))
    context.fill(grains, with: .color(Palette.text.opacity(0.4).color))
  }
}

extension RGBA {
  static let white = RGBA(hex: 0xFFFFFF)
  static let black = RGBA(hex: 0x000000)

  /// Linear mix toward `other` by `amount` (0 = self). Keeps this color's alpha.
  func mix(_ other: RGBA, _ amount: Double) -> RGBA {
    RGBA(
      red: red + (other.red - red) * amount, green: green + (other.green - green) * amount,
      blue: blue + (other.blue - blue) * amount, alpha: alpha)
  }
}

/// Small deterministic generator (an LCG) so drawings are stable across launches.
struct SeededRandom {
  private var state: UInt64

  init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }

  mutating func next() -> Double {
    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return Double(state >> 11) / Double(UInt64(1) << 53)
  }

  mutating func `in`(_ range: ClosedRange<Double>) -> Double {
    range.lowerBound + next() * (range.upperBound - range.lowerBound)
  }

  mutating func `in`(_ range: ClosedRange<CGFloat>) -> CGFloat {
    CGFloat(self.in(Double(range.lowerBound)...Double(range.upperBound)))
  }
}
