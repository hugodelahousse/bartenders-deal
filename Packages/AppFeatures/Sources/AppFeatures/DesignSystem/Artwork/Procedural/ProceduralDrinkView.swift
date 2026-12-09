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
    // Same box as the painted art: base at ~82% of the master. Every glass is on one height
    // scale (a highball is 0.6 of the master width tall), so a rocks glass stays shorter than a
    // highball, and the rim of even the shortest glass lands in the top ~60% of the card crop.
    // Wide glasses are capped to keep side margins for rim garnishes.
    baseY = master.minY + master.height * 0.815
    var h = m * 0.6 * profile.height
    var w = h * profile.aspect
    if w > m * 0.48 {
      w = m * 0.48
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
    // The foot and the pool of light dissolve into black, as in the paintings, so the title
    // over the bottom of a card stays clean.
    context.fill(
      Path(frame),
      with: .linearGradient(
        Gradient(stops: [
          .init(color: .clear, location: 0), .init(color: .black.opacity(0.55), location: 0.55),
          .init(color: .black.opacity(0.92), location: 1),
        ]), startPoint: CGPoint(x: 0, y: baseY - gh * 0.3),
        endPoint: CGPoint(x: 0, y: baseY + m * 0.04)))
    // Edges fall off to black.
    context.fill(
      Path(frame),
      with: .radialGradient(
        Gradient(colors: [.clear, .black.opacity(0.9)]),
        center: CGPoint(x: cx, y: (top + baseY) / 2),
        startRadius: m * 0.42, endRadius: max(size.width, size.height, m) * 0.85))
  }

  /// A soft pool of warm light on the bar where the glass stands, tinted by the drink, and a
  /// contact shadow under the base. Both are radial gradients squashed into ellipses, so they
  /// have no edge.
  func paintFloor(_ context: inout GraphicsContext) {
    let reach = max(gw, (profile.foot ?? 0) * gw * 2) * 1.3
    let glow = (profile.body ?? drink.liquid).mix(Self.lamp, 0.5)
    var pool = context
    pool.translateBy(x: cx - reach * 0.1, y: baseY)
    pool.scaleBy(x: 1, y: 0.22)
    pool.fill(
      Path(CGRect(x: -reach * 1.5, y: -reach * 1.5, width: reach * 3, height: reach * 3)),
      with: .radialGradient(
        Gradient(colors: [glow.opacity(0.22).color, glow.opacity(0.06).color, .clear]),
        center: .zero, startRadius: 0, endRadius: reach))
    let footR = profile.foot.map { $0 * gw } ?? halfWidth(bowlBottom)
    var shadow = context
    shadow.translateBy(x: cx, y: baseY - footR * Self.tilt * 0.4)
    shadow.scaleBy(x: 1, y: Self.tilt)
    shadow.fill(
      Path(
        ellipseIn: CGRect(x: -footR * 1.4, y: -footR * 1.4, width: footR * 2.8, height: footR * 2.8)
      ),
      with: .radialGradient(
        Gradient(colors: [.black.opacity(0.6), .clear]), center: .zero, startRadius: footR * 0.7,
        endRadius: footR * 1.4))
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
      with: .color(Palette.text.opacity(0.5).color),
      style: StrokeStyle(lineWidth: line * 1.1, lineCap: .round))
  }

  /// One reflection of the lamp on the lit side, and a warm band along the inside of that wall.
  /// The far side only gets the cool fill.
  func paintHighlights(_ context: inout GraphicsContext) {
    let v0 = bowlBottom * 0.1
    let v1 = bowlBottom * (profile.foot == nil ? 0.75 : 0.6)
    var band = context
    band.clip(to: bowlPath)
    band.stroke(
      wallLine(-1), with: .color(Self.lamp.opacity(0.1).color),
      style: StrokeStyle(lineWidth: wall * 4, lineCap: .round))
    var streak = Path()
    let steps = 10
    let left = (0...steps).map { k -> CGPoint in
      let v = v0 + (v1 - v0) * CGFloat(k) / CGFloat(steps)
      return CGPoint(x: cx - halfWidth(v) * 0.74, y: y(v))
    }
    streak.addLines(left)
    for (k, p) in left.enumerated().reversed() {
      let taper = sin(Double(k) / Double(steps) * .pi)
      streak.addLine(to: CGPoint(x: p.x + m * 0.016 * taper, y: p.y))
    }
    streak.closeSubpath()
    context.fill(
      streak,
      with: .linearGradient(
        Gradient(colors: [Palette.text.opacity(0.28).color, Self.lamp.opacity(0.04).color]),
        startPoint: CGPoint(x: 0, y: y(v0)), endPoint: CGPoint(x: 0, y: y(v1))))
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
          .clear,
          drink.liquid.mix(.black, 0.6).mix(Self.teal, 0.25).opacity(0.25 + 0.3 * alpha).color,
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
    // A few broad, faint brush strokes so the liquid isn't a flat fill.
    var random = SeededRandom(drink.seed &+ 9)
    var light = Path()
    var dark = Path()
    for k in 0..<6 {
      let y0 = liquidTop + depth * random.in(0.1...0.9)
      let x0 = cx + gw * random.in(-0.45...0.2)
      var stroke = Path()
      stroke.move(to: CGPoint(x: x0, y: y0))
      stroke.addLine(
        to: CGPoint(x: x0 + gw * random.in(0.15...0.35), y: y0 - depth * random.in(0.05...0.2)))
      if k.isMultiple(of: 2) { light.addPath(stroke) } else { dark.addPath(stroke) }
    }
    let brush = StrokeStyle(lineWidth: m * 0.025, lineCap: .round)
    liquid.stroke(light, with: .color(Self.lamp.opacity(0.07).color), style: brush)
    liquid.stroke(dark, with: .color(RGBA.black.opacity(0.1).color), style: brush)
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

  /// A chunk of ice cut into a few planes: pale where it faces the lamp, teal-grey in shadow,
  /// tinted by the drink when submerged, with one crisp lit edge.
  func paintChunk(
    center c: CGPoint, radius r: CGFloat, _ random: inout SeededRandom,
    _ context: inout GraphicsContext
  ) {
    let start = random.in(0...1.0)
    let points = (0..<6).map { k -> CGPoint in
      let a = (Double(k) + start) / 6 * 2 * .pi
      let d = r * random.in(0.72...1.0)
      return CGPoint(x: c.x + cos(a) * d, y: c.y + sin(a) * d * 0.82)
    }
    let q = CGPoint(x: c.x - r * 0.18, y: c.y - r * 0.22)
    let submerged = c.y > liquidTop
    let base = submerged ? drink.liquid.mix(.white, 0.5) : RGBA(hex: 0xDDE4E2)
    let a = submerged ? 0.28 + 0.12 * drink.liquid.alpha : 0.4
    var lit = Path()
    var mid = Path()
    var dark = Path()
    var litEdge = Path()
    for k in 0..<6 {
      let p0 = points[k]
      let p1 = points[(k + 1) % 6]
      var facet = Path()
      facet.addLines([q, p0, p1])
      facet.closeSubpath()
      let mx = (p0.x + p1.x) / 2 - c.x
      let my = (p0.y + p1.y) / 2 - c.y
      if mx < 0 && my < r * 0.1 {
        lit.addPath(facet)
        litEdge.move(to: p0)
        litEdge.addLine(to: p1)
      } else if mx > r * 0.2 {
        dark.addPath(facet)
      } else {
        mid.addPath(facet)
      }
    }
    context.fill(mid, with: .color(base.opacity(a).color))
    context.fill(
      lit, with: .color(base.mix(.white, 0.45).mix(Self.lamp, 0.1).opacity(a + 0.1).color))
    context.fill(dark, with: .color(Self.teal.mix(base, 0.35).opacity(a).color))
    context.stroke(
      litEdge, with: .color(Self.lamp.mix(.white, 0.5).opacity(0.65).color),
      style: StrokeStyle(lineWidth: line * 0.9, lineCap: .round))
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
    case .crushed, .cracked:
      // A few large faceted pieces, not speckle.
      let r = min(inner * (drink.ice == .crushed ? 0.5 : 0.6), depth * 0.3)
      let count = min(6, max(3, Int(depth / (r * 1.3))))
      for k in 0..<count {
        let t = (CGFloat(k) + 0.5) / CGFloat(count)
        let v = innerBottomUnit - (innerBottomUnit - liquidTopUnit) * t
        let w = halfWidth(v) - wall - r * 0.6
        let x = (k.isMultiple(of: 2) ? -1 : 1) * max(0, w) * random.in(0.2...0.6)
        paintChunk(center: CGPoint(x: cx + x, y: y(v)), radius: r, &random, &context)
      }
      if drink.ice == .crushed { paintIceMound(&context) }
    }
  }

  /// Crushed ice heaped above the rim: a low pale dome with a few large pieces on it.
  func paintIceMound(_ context: inout GraphicsContext) {
    let rim = ring(0, inset: wall)
    let height = min(m * 0.06, rim.width * 0.22)
    var dome = Path()
    dome.addLines(arc(rim, 0, .pi, steps: 10))
    dome.addQuadCurve(
      to: CGPoint(x: rim.maxX, y: rim.midY),
      control: CGPoint(x: rim.midX, y: rim.minY - height * 2))
    dome.closeSubpath()
    context.fill(dome, with: shaded(RGBA(hex: 0xB8C4C2), alpha: 0.5, across: rim.width / 2))
    var random = SeededRandom(drink.seed &+ 7)
    let r = rim.width * 0.15
    for x in [-0.55, 0.5, -0.1, 0.2] as [CGFloat] {
      let lift = (1 - x * x) * height * 0.8
      paintChunk(
        center: CGPoint(x: rim.midX + x * rim.width / 2, y: rim.midY - lift), radius: r,
        &random, &context)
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
      // Carved bands and a low relief, read from the light alone.
      for v in [0.16, 0.84] {
        inside.fill(
          Path(CGRect(x: cx - gw, y: y(v), width: gw * 2, height: gh * 0.02)),
          with: .color(.black.opacity(0.3)))
        inside.fill(
          Path(CGRect(x: cx - gw, y: y(v) - gh * 0.006, width: gw * 2, height: gh * 0.006)),
          with: .color(Self.lamp.opacity(0.18).color))
      }
      // Carved vertical grooves between the bands.
      var grooves = Path()
      for x in [-0.28, -0.1, 0.08, 0.26] as [CGFloat] {
        grooves.move(to: point(x, 0.24))
        grooves.addLine(to: point(x, 0.8))
      }
      inside.stroke(grooves, with: .color(.black.opacity(0.22)), lineWidth: line * 1.6)
      inside.stroke(
        grooves.offsetBy(dx: -line * 1.4, dy: 0), with: .color(Self.lamp.opacity(0.1).color),
        lineWidth: line * 0.8)
    case .julepCup:
      // Polished silver in long vertical bands.
      for (x, a) in [(-0.34, 0.4), (-0.18, 0.14), (0.12, 0.08), (0.3, 0.14)] as [(CGFloat, Double)]
      {
        inside.fill(
          Path(CGRect(x: cx + x * gw, y: top, width: gw * 0.07, height: gh)),
          with: .color(Palette.text.opacity(a).color))
      }
      inside.fill(
        Path(CGRect(x: cx - gw, y: y(0.88), width: gw * 2, height: gh * 0.02)),
        with: .color(.black.opacity(0.25)))
    case .copperMug:
      // Hammered copper: faint facets catching the lamp on the lit side.
      var random = SeededRandom(drink.seed &+ 13)
      var facets = Path()
      for _ in 0..<12 {
        let p = point(random.in(-0.42...0.05), random.in(0.1...0.9))
        let r = gw * random.in(0.035...0.055)
        facets.addEllipse(in: CGRect(x: p.x - r, y: p.y - r * 0.8, width: r * 2, height: r * 1.6))
      }
      inside.fill(facets, with: .color(Self.lamp.opacity(0.07).color))
    default:
      break
    }
    // Specular streak.
    inside.fill(
      Path(CGRect(x: cx - gw * 0.3, y: top + gh * 0.06, width: gw * 0.05, height: gh * 0.8)),
      with: .linearGradient(
        Gradient(colors: [.white.opacity(0.28), .clear]), startPoint: CGPoint(x: 0, y: top),
        endPoint: CGPoint(x: 0, y: top + gh * 0.9)))
    // The opening: the drink, mostly hidden, and crushed ice heaped above it.
    let opening = ring(0, inset: wall)
    context.fill(Path(ellipseIn: ring(0)), with: .color(body.mix(.black, 0.5).color))
    context.fill(
      Path(ellipseIn: opening),
      with: shaded(drink.liquid.mix(.black, 0.45), alpha: 1, across: opening.width / 2))
    context.stroke(
      Path(ellipseIn: ring(0)), with: lightAcross(0.8), style: StrokeStyle(lineWidth: line * 1.2))
    if drink.ice == .crushed { paintIceMound(&context) }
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

  /// Salt or sugar crusted on the outside of the rim: a broken ivory band.
  func paintRim(_ context: inout GraphicsContext) {
    let rim = ring(0)
    let band = m * 0.016
    let lower = rim.offsetBy(dx: 0, dy: band * 0.5)
    context.stroke(
      polyline(arc(lower, .pi * 1.05, .pi * 1.95, steps: 20)),
      with: .color(Palette.text.opacity(0.25).color),
      style: StrokeStyle(lineWidth: band * 0.7, lineCap: .round, dash: [m * 0.03, m * 0.012]))
    context.stroke(
      polyline(arc(lower, 0.02, .pi - 0.02, steps: 24)),
      with: lightAcross(0.9, half: rim.width / 2),
      style: StrokeStyle(
        lineWidth: band, lineCap: .round, dash: [m * 0.045, m * 0.014, m * 0.02, m * 0.01]))
    context.stroke(
      polyline(arc(lower, 0.02, .pi - 0.02, steps: 24)),
      with: .color(Palette.text.opacity(0.6).color),
      style: StrokeStyle(
        lineWidth: band, lineCap: .round, dash: [m * 0.045, m * 0.014, m * 0.02, m * 0.01]))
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
