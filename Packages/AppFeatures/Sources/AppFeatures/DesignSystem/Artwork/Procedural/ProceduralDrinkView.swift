import SwiftUI

/// Draws a `ProceduralDrink` in the Low Light look: true black, one warm lamp upper left that
/// catches the rim and the lit side of the glass and drink, a faint glow where the drink sits,
/// edges falling off to black. One `Canvas`, no images, cheap enough for a 1000-card grid.
struct ProceduralDrinkView: View {
  let drink: ProceduralDrink

  var body: some View {
    Canvas(opaque: true, rendersAsynchronously: true) { context, size in
      DrinkPainter(drink: drink, size: size).paint(&context)
    }
    .accessibilityHidden(true)
  }
}

private struct DrinkPainter {
  let drink: ProceduralDrink
  let size: CGSize
  let profile: GlassProfile
  let cx: CGFloat
  let top: CGFloat
  let gw: CGFloat
  let gh: CGFloat
  /// Line weight that scales with the glass.
  let line: CGFloat
  /// Garnish scale: the glass width, capped for tall, narrow glasses.
  let g: CGFloat

  static let lamp = Palette.tungsten

  init(drink: ProceduralDrink, size: CGSize) {
    self.drink = drink
    self.size = size
    profile = GlassProfile.of(drink.glass)
    let unit = min(size.height * 0.5, size.width * 0.75)
    var gh = unit * profile.scale
    var gw = gh * profile.aspect
    if gw > size.width * 0.5 {
      gh *= size.width * 0.5 / gw
      gw = size.width * 0.5
    }
    self.gh = gh
    self.gw = gw
    cx = size.width / 2
    // Every glass stands on the same bar line: a little below center in cards, low in tall heroes
    // (clear of the status bar and nav buttons).
    let bar =
      size.height > size.width * 1.15 ? size.height * 0.74 : size.height * 0.46 + unit * 0.36
    top = bar - gh
    line = max(0.75, gh / 220)
    g = min(gw, gh * 0.6)
  }

  func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: cx + x * gw, y: top + y * gh) }

  var barY: CGFloat { top + gh }
  var liquidTopUnit: CGFloat {
    let fill = drink.ice == .crushed ? min(profile.fill, 0.06) : profile.fill
    return fill * profile.bowlBottom
  }
  var innerBottomUnit: CGFloat { profile.bowlBottom - max(profile.base, 0.01) }
  var liquidTop: CGFloat { top + liquidTopUnit * gh }
  var innerBottom: CGFloat { top + innerBottomUnit * gh }
  var rimHalf: CGFloat { profile.bowl[0].x }

  // MARK: Paths

  /// Adds a smooth line through `points` (already at points[0]).
  func addSmooth(_ points: [CGPoint], to path: inout Path) {
    guard points.count > 2 else {
      points.dropFirst().forEach { path.addLine(to: $0) }
      return
    }
    for i in 1..<(points.count - 1) {
      let mid = CGPoint(
        x: (points[i].x + points[i + 1].x) / 2, y: (points[i].y + points[i + 1].y) / 2)
      path.addQuadCurve(to: i == points.count - 2 ? points[i + 1] : mid, control: points[i])
    }
  }

  var bowlPath: Path {
    var path = Path()
    let right = profile.bowl.map { point($0.x, $0.y) }
    let left = profile.bowl.reversed().map { point(-$0.x, $0.y) }
    path.move(to: right[0])
    addSmooth(right, to: &path)
    path.addLine(to: left[0])
    addSmooth(left, to: &path)
    path.closeSubpath()
    return path
  }

  /// Bowl plus stem and foot: the outline that gets lit.
  var silhouette: Path {
    guard let foot = profile.foot else { return bowlPath }
    let stem = max(0.022, 1.2 * line / gw)
    let b = profile.bowlBottom
    let rightUnits =
      profile.bowl + [
        CGPoint(x: stem, y: b), CGPoint(x: stem, y: 0.955), CGPoint(x: foot, y: 0.985),
        CGPoint(x: foot, y: 1),
      ]
    var path = Path()
    let right = rightUnits.map { point($0.x, $0.y) }
    let left = rightUnits.reversed().map { point(-$0.x, $0.y) }
    path.move(to: right[0])
    addSmooth(Array(right.prefix(profile.bowl.count)), to: &path)
    right.dropFirst(profile.bowl.count).forEach { path.addLine(to: $0) }
    left.prefix(rightUnits.count - profile.bowl.count).forEach { path.addLine(to: $0) }
    addSmooth(Array(left.suffix(profile.bowl.count)), to: &path)
    path.closeSubpath()
    return path
  }

  var liquidRect: CGRect {
    CGRect(x: cx - gw, y: liquidTop, width: gw * 2, height: max(0, innerBottom - liquidTop))
  }

  // MARK: Paint

  func paint(_ context: inout GraphicsContext) {
    let frame = CGRect(origin: .zero, size: size)
    context.fill(Path(frame), with: .color(.black))
    // The lamp.
    context.fill(
      Path(frame),
      with: .radialGradient(
        Gradient(colors: [Self.lamp.opacity(0.22).color, .clear]),
        center: CGPoint(x: size.width * 0.15, y: size.height * 0.05), startRadius: 0,
        endRadius: max(size.width, size.height) * 0.9))
    // Bar top, and the drink's glow on it.
    context.fill(
      Path(CGRect(x: 0, y: barY - gh * 0.05, width: size.width, height: size.height - barY)),
      with: .linearGradient(
        Gradient(colors: [.clear, RGBA(hex: 0x2A1608, alpha: 0.7).color]),
        startPoint: CGPoint(x: 0, y: barY - gh * 0.05), endPoint: CGPoint(x: 0, y: size.height)))
    let glowColor = profile.body ?? drink.liquid
    context.fill(
      Path(
        ellipseIn: CGRect(x: cx - gw * 1.1, y: barY - gh * 0.12, width: gw * 2.2, height: gh * 0.3)),
      with: .radialGradient(
        Gradient(colors: [glowColor.opacity(0.32).color, .clear]),
        center: CGPoint(x: cx, y: barY), startRadius: 0, endRadius: gw * 1.1))

    if profile.body != nil {
      paintOpaqueBody(&context)
    } else {
      paintGlassContents(&context)
      paintGlass(&context)
    }
    if profile.handle { paintHandle(&context) }
    if drink.rim { paintRim(&context) }
    for (index, garnish) in drink.garnishes.enumerated() {
      paintGarnish(garnish, index: index, &context)
    }
    // Edges fall off to black.
    context.fill(
      Path(frame),
      with: .radialGradient(
        Gradient(colors: [.clear, .black.opacity(0.85)]),
        center: CGPoint(x: size.width * 0.48, y: size.height * 0.45),
        startRadius: min(size.width, size.height) * 0.38,
        endRadius: max(size.width, size.height) * 0.78))
  }

  /// Lit from the left: brighter, warmer on the left, falling to near black on the right.
  func shaded(_ color: RGBA, alpha: Double) -> GraphicsContext.Shading {
    .linearGradient(
      Gradient(stops: [
        .init(color: color.mix(Self.lamp, 0.3).opacity(alpha).color, location: 0),
        .init(color: color.opacity(alpha).color, location: 0.35),
        .init(color: color.mix(.black, 0.6).opacity(alpha).color, location: 1),
      ]), startPoint: CGPoint(x: cx - gw / 2, y: 0), endPoint: CGPoint(x: cx + gw / 2, y: 0))
  }

  func paintGlassContents(_ context: inout GraphicsContext) {
    var inside = context
    inside.clip(to: bowlPath)
    // Faint glass body.
    inside.fill(bowlPath, with: .color(.white.opacity(0.035)))
    // Liquid.
    var liquid = inside
    liquid.clip(to: Path(liquidRect))
    liquid.fill(Path(liquidRect), with: shaded(drink.liquid, alpha: drink.liquid.alpha))
    if drink.sparkling { paintBubbles(&liquid) }
    // Ice can poke above the liquid line, so it's only clipped to the bowl.
    paintIce(&inside)
    if let foam = drink.foam {
      let band = CGRect(x: cx - gw, y: liquidTop, width: gw * 2, height: max(gh * 0.07, 3))
      inside.fill(
        Path(band),
        with: .linearGradient(
          Gradient(colors: [foam.mix(Self.lamp, 0.15).color, foam.mix(drink.liquid, 0.35).color]),
          startPoint: CGPoint(x: 0, y: band.minY), endPoint: CGPoint(x: 0, y: band.maxY)))
    }
    // Meniscus: the lamp catching the liquid surface.
    var surface = Path()
    surface.move(to: CGPoint(x: cx - gw / 2, y: liquidTop))
    surface.addLine(to: CGPoint(x: cx + gw / 2, y: liquidTop))
    inside.stroke(surface, with: lightAcross(0.55), lineWidth: line)
    // Thick tumbler floor.
    if profile.base > 0 {
      inside.fill(
        Path(CGRect(x: cx - gw, y: innerBottom, width: gw * 2, height: profile.base * gh)),
        with: .color(.white.opacity(0.07)))
    }
  }

  /// Tungsten on the left fading to a dim edge on the right.
  func lightAcross(_ strength: Double) -> GraphicsContext.Shading {
    .linearGradient(
      Gradient(colors: [
        Self.lamp.opacity(strength).color, RGBA.white.opacity(strength * 0.18).color,
      ]), startPoint: CGPoint(x: cx - gw / 2, y: 0), endPoint: CGPoint(x: cx + gw / 2, y: 0))
  }

  func paintGlass(_ context: inout GraphicsContext) {
    context.stroke(silhouette, with: lightAcross(0.85), lineWidth: line)
    // Specular streak on the lit side of the bowl.
    let x = -rimHalf * 0.72
    var streak = Path()
    streak.move(to: point(x, profile.bowlBottom * 0.12))
    streak.addLine(to: point(x * 0.9, profile.bowlBottom * 0.62))
    context.stroke(
      streak,
      with: .linearGradient(
        Gradient(colors: [Self.lamp.opacity(0.6).color, .clear]), startPoint: point(x, 0.1),
        endPoint: point(x, profile.bowlBottom * 0.62)),
      style: StrokeStyle(lineWidth: line * 1.6, lineCap: .round))
    // Rim.
    var rim = Path()
    rim.move(to: point(-rimHalf, 0))
    rim.addLine(to: point(rimHalf, 0))
    context.stroke(rim, with: lightAcross(0.9), lineWidth: line * 1.3)
  }

  func paintOpaqueBody(_ context: inout GraphicsContext) {
    guard let body = profile.body else { return }
    context.fill(bowlPath, with: shaded(body, alpha: 1))
    var inside = context
    inside.clip(to: bowlPath)
    if drink.glass == .tiki {
      // Carved bands and a face.
      for y in [0.22, 0.78] {
        inside.fill(
          Path(CGRect(x: cx - gw, y: top + y * gh, width: gw * 2, height: gh * 0.035)),
          with: .color(.black.opacity(0.35)))
      }
      for side in [-1.0, 1.0] {
        inside.fill(
          Path(
            ellipseIn: CGRect(
              x: cx + side * gw * 0.16 - gw * 0.08, y: top + gh * 0.42, width: gw * 0.16,
              height: gh * 0.05)),
          with: .color(.black.opacity(0.45)))
      }
      inside.fill(
        Path(CGRect(x: cx - gw * 0.18, y: top + gh * 0.6, width: gw * 0.36, height: gh * 0.04)),
        with: .color(.black.opacity(0.45)))
    }
    // Specular streak.
    inside.fill(
      Path(CGRect(x: cx - gw * 0.3, y: top + gh * 0.06, width: gw * 0.06, height: gh * 0.8)),
      with: .linearGradient(
        Gradient(colors: [.white.opacity(0.45), .clear]), startPoint: CGPoint(x: 0, y: top),
        endPoint: CGPoint(x: 0, y: top + gh * 0.9)))
    var rim = Path()
    rim.move(to: point(-rimHalf, 0))
    rim.addLine(to: point(rimHalf, 0))
    context.stroke(rim, with: lightAcross(0.9), lineWidth: line * 1.5)
    // Crushed ice heaped above the rim.
    if drink.ice == .crushed { paintIceMound(&context) }
  }

  func paintHandle(_ context: inout GraphicsContext) {
    var handle = Path()
    let x = profile.bowl[0].x * 0.98
    handle.move(to: point(x, 0.14))
    handle.addCurve(
      to: point(x, profile.body == nil ? 0.5 : 0.72), control1: point(x + 0.4, 0.1),
      control2: point(x + 0.42, 0.62))
    if let body = profile.body {
      context.stroke(
        handle, with: .color(body.mix(.black, 0.35).color),
        style: StrokeStyle(lineWidth: gw * 0.09, lineCap: .round))
      context.stroke(
        handle, with: .color(Self.lamp.opacity(0.35).color),
        style: StrokeStyle(lineWidth: line, lineCap: .round))
    } else {
      context.stroke(handle, with: .color(RGBA.white.opacity(0.22).color), lineWidth: line * 1.6)
    }
  }

  func paintRim(_ context: inout GraphicsContext) {
    var band = context
    band.clip(
      to: Path(CGRect(x: 0, y: top - line * 3, width: size.width, height: gh * 0.05 + line * 3)))
    band.stroke(
      silhouette, with: .color(Palette.text.opacity(0.85).color),
      style: StrokeStyle(lineWidth: line * 4, lineCap: .round, dash: [line * 0.8, line * 0.9]))
  }

  // MARK: Ice and bubbles

  func iceCube(center: CGPoint, side: CGFloat, angle: Double) -> Path {
    Path(
      roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side),
      cornerRadius: side * 0.16
    )
    .applying(
      CGAffineTransform(rotationAngle: angle).concatenating(
        CGAffineTransform(translationX: center.x, y: center.y)))
  }

  func paintIcePiece(_ path: Path, _ context: inout GraphicsContext) {
    context.fill(path, with: .color(.white.opacity(0.11)))
    context.stroke(path, with: lightAcross(0.7), lineWidth: line * 0.9)
  }

  func paintIce(_ context: inout GraphicsContext) {
    var random = SeededRandom(drink.seed)
    let depth = innerBottom - liquidTop
    switch drink.ice {
    case .none:
      break
    case .bigCube:
      let side = min(gw * 0.6, depth * 1.1)
      let center = CGPoint(x: cx + random.in(-0.03...0.03) * gw, y: innerBottom - side * 0.55)
      paintIcePiece(iceCube(center: center, side: side, angle: random.in(-0.08...0.08)), &context)
    case .cubes:
      let side = min(gw * 0.42, max(depth * 0.45, gw * 0.25))
      var y = innerBottom - side * 0.55
      var flip = random.next() > 0.5 ? 1.0 : -1.0
      while y > liquidTop - side * 0.2 {
        let center = CGPoint(x: cx + flip * gw * random.in(0.06...0.16), y: y)
        paintIcePiece(iceCube(center: center, side: side, angle: random.in(-0.35...0.35)), &context)
        y -= side * random.in(0.7...0.85)
        flip = -flip
      }
    case .crushed:
      for _ in 0..<40 {
        let r = gw * random.in(0.05...0.09)
        let center = CGPoint(
          x: cx + random.in(-0.5...0.5) * gw, y: random.in(liquidTop...max(liquidTop, innerBottom)))
        let piece = Path(
          ellipseIn: CGRect(x: center.x - r, y: center.y - r * 0.8, width: r * 2, height: r * 1.6))
        context.fill(piece, with: .color(.white.opacity(0.09)))
        context.stroke(piece, with: lightAcross(0.3), lineWidth: line * 0.6)
      }
      paintIceMound(&context)
    case .cracked:
      let count = max(4, Int(depth / (gw * 0.22)) * 2)
      for i in 0..<count {
        let r = gw * random.in(0.11...0.17)
        let center = CGPoint(
          x: cx + (i.isMultiple(of: 2) ? -1 : 1) * gw * random.in(0.05...0.2),
          y: innerBottom - r - CGFloat(i / 2) * depth / CGFloat(max(1, count / 2)))
        var shard = Path()
        for k in 0..<5 {
          let a = Double(k) / 5 * 2 * .pi + random.in(-0.3...0.3)
          let d = r * random.in(0.7...1.1)
          let p = CGPoint(x: center.x + cos(a) * d, y: center.y + sin(a) * d)
          if k == 0 { shard.move(to: p) } else { shard.addLine(to: p) }
        }
        shard.closeSubpath()
        paintIcePiece(shard, &context)
      }
    }
  }

  /// Crushed ice heaped just above the rim.
  func paintIceMound(_ context: inout GraphicsContext) {
    var random = SeededRandom(drink.seed &+ 7)
    for _ in 0..<22 {
      let x = random.in(-0.9...0.9)
      let r = gw * random.in(0.045...0.08)
      let y = top - (1 - x * x) * gh * 0.06 + r * 0.6
      let center = CGPoint(x: cx + x * rimHalf * gw, y: y)
      let blob = Path(
        ellipseIn: CGRect(x: center.x - r, y: center.y - r * 0.8, width: r * 2, height: r * 1.6))
      context.fill(blob, with: .color(RGBA(hex: 0xE8E4DC, alpha: 0.5).color))
      context.stroke(blob, with: lightAcross(0.6), lineWidth: line * 0.8)
    }
  }

  func paintBubbles(_ context: inout GraphicsContext) {
    var random = SeededRandom(drink.seed &+ 3)
    for _ in 0..<16 {
      let r = line * random.in(0.8...1.8)
      let p = CGPoint(
        x: cx + random.in(-0.4...0.4) * gw, y: random.in(liquidTop...max(liquidTop, innerBottom)))
      context.stroke(
        Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
        with: .color(.white.opacity(0.4)), lineWidth: line * 0.6)
    }
  }

  // MARK: Garnish

  func disc(_ center: CGPoint, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
  }

  /// Fills a shape lit from the upper left.
  func fillLit(_ path: Path, _ color: RGBA, _ context: inout GraphicsContext) {
    let box = path.boundingRect
    context.fill(
      path,
      with: .linearGradient(
        Gradient(colors: [color.mix(Self.lamp, 0.25).color, color.mix(.black, 0.55).color]),
        startPoint: CGPoint(x: box.minX, y: box.minY), endPoint: CGPoint(x: box.maxX, y: box.maxY)))
  }

  func paintGarnish(
    _ garnish: ProceduralDrink.Garnish, index: Int, _ context: inout GraphicsContext
  ) {
    // First garnish on the right of the rim, second on the left.
    let side: CGFloat = index == 0 ? 1 : -1
    let rim = point(side * rimHalf, 0)
    switch garnish {
    case .wheel(let color):
      let r = g * 0.2
      let c = CGPoint(x: rim.x - side * r * 0.2, y: rim.y - r * 0.5)
      fillLit(disc(c, r), color, &context)
      fillLit(disc(c, r * 0.84), color.mix(.white, 0.45), &context)
      var segments = Path()
      for k in 0..<8 {
        let a = Double(k) / 8 * 2 * .pi
        segments.move(to: c)
        segments.addLine(to: CGPoint(x: c.x + cos(a) * r * 0.8, y: c.y + sin(a) * r * 0.8))
      }
      context.stroke(
        segments, with: .color(color.mix(.white, 0.8).opacity(0.8).color), lineWidth: line * 0.7)
    case .wedge(let color):
      let r = g * 0.2
      var wedge = Path()
      wedge.addArc(
        center: rim, radius: r, startAngle: .degrees(side > 0 ? 200 : -20),
        endAngle: .degrees(side > 0 ? 340 : 160), clockwise: false)
      wedge.closeSubpath()
      fillLit(wedge, color, &context)
      var flesh = Path()
      flesh.addArc(
        center: rim, radius: r * 0.82, startAngle: .degrees(side > 0 ? 200 : -20),
        endAngle: .degrees(side > 0 ? 340 : 160), clockwise: false)
      flesh.closeSubpath()
      fillLit(flesh, color.mix(.white, 0.45), &context)
    case .twist(let color):
      var peel = Path()
      for i in 0...24 {
        let t = CGFloat(i) / 24
        let p = CGPoint(
          x: rim.x - side * g * 0.05 + side * t * g * 0.22,
          y: rim.y - g * 0.04 + t * g * 0.45 + sin(t * 3 * .pi) * g * 0.05)
        if i == 0 { peel.move(to: p) } else { peel.addLine(to: p) }
      }
      context.stroke(
        peel, with: .color(color.mix(.black, 0.25).color),
        style: StrokeStyle(lineWidth: g * 0.055, lineCap: .round, lineJoin: .round))
      context.stroke(
        peel, with: .color(color.mix(Self.lamp, 0.3).color),
        style: StrokeStyle(lineWidth: g * 0.02, lineCap: .round, lineJoin: .round))
    case .cherry, .olive, .berries, .grapes:
      paintPick(garnish, rim: rim, side: side, &context)
    case .mint:
      let base = CGPoint(x: cx + side * gw * 0.12, y: top - g * 0.02)
      for k in 0..<6 {
        let a = -Double.pi / 2 + (Double(k) - 2.5) * 0.42
        let len = g * (k == 2 || k == 3 ? 0.2 : 0.15)
        let leaf = Path(ellipseIn: CGRect(x: 0, y: -len * 0.22, width: len, height: len * 0.44))
          .applying(
            CGAffineTransform(rotationAngle: a).concatenating(
              .init(translationX: base.x, y: base.y)))
        fillLit(leaf, RGBA(hex: k < 3 ? 0x5EA845 : 0x3A7A32), &context)
      }
    case .coffeeBeans:
      for k in -1...1 {
        let c = CGPoint(x: cx + CGFloat(k) * g * 0.09, y: liquidTop - g * 0.015)
        let bean = Path(
          ellipseIn: CGRect(
            x: c.x - g * 0.04, y: c.y - g * 0.025, width: g * 0.08, height: g * 0.05))
        fillLit(bean, RGBA(hex: 0x4A2810), &context)
        var slit = Path()
        slit.move(to: CGPoint(x: c.x - g * 0.025, y: c.y))
        slit.addLine(to: CGPoint(x: c.x + g * 0.025, y: c.y))
        context.stroke(slit, with: .color(.black.opacity(0.7)), lineWidth: line * 0.6)
      }
    case .nutmeg:
      var random = SeededRandom(drink.seed &+ 11)
      for _ in 0..<14 {
        let p = CGPoint(
          x: cx + random.in(-0.35...0.35) * gw, y: liquidTop + random.in(0...0.02) * gh)
        context.fill(disc(p, line * random.in(0.6...1.2)), with: .color(RGBA(hex: 0x7A4A22).color))
      }
    case .pineapple:
      var wedge = Path()
      wedge.move(to: CGPoint(x: rim.x - side * g * 0.06, y: rim.y + g * 0.08))
      wedge.addLine(to: CGPoint(x: rim.x + side * g * 0.2, y: rim.y - g * 0.04))
      wedge.addLine(to: CGPoint(x: rim.x - side * g * 0.08, y: rim.y - g * 0.12))
      wedge.closeSubpath()
      fillLit(wedge, RGBA(hex: 0xF2C84A), &context)
      for k in 0..<3 {
        var leaf = Path()
        let base = CGPoint(x: rim.x - side * g * 0.07, y: rim.y - g * 0.11)
        leaf.move(to: base)
        leaf.addLine(
          to: CGPoint(x: base.x + side * CGFloat(k - 1) * g * 0.07, y: base.y - g * 0.22))
        context.stroke(
          leaf, with: .color(RGBA(hex: 0x4A8A3A).color),
          style: StrokeStyle(lineWidth: g * 0.035, lineCap: .round))
      }
    case .chili:
      var pod = Path()
      pod.move(to: CGPoint(x: rim.x - side * g * 0.02, y: rim.y - g * 0.06))
      pod.addQuadCurve(
        to: CGPoint(x: rim.x + side * g * 0.12, y: rim.y + g * 0.3),
        control: CGPoint(x: rim.x + side * g * 0.2, y: rim.y))
      context.stroke(
        pod, with: .color(RGBA(hex: 0xC8141C).color),
        style: StrokeStyle(lineWidth: g * 0.06, lineCap: .round))
    case .celery:
      let stalk = Path(
        roundedRect: CGRect(
          x: cx + gw * 0.12, y: top - g * 0.4, width: g * 0.07, height: gh * 0.5 + g * 0.4),
        cornerRadius: g * 0.03)
      fillLit(stalk, RGBA(hex: 0x9CC05A), &context)
      for k in 0..<3 {
        fillLit(
          disc(
            CGPoint(
              x: cx + gw * 0.12 + g * (0.0 + 0.04 * CGFloat(k)),
              y: top - g * 0.42 - g * 0.03 * CGFloat(k % 2)), g * 0.05),
          RGBA(hex: 0x5E9A3A), &context)
      }
    case .passionFruit:
      var shell = Path()
      let c = CGPoint(x: cx + side * gw * 0.1, y: liquidTop + g * 0.02)
      shell.addArc(
        center: c, radius: g * 0.13, startAngle: .degrees(180), endAngle: .degrees(0),
        clockwise: false)
      shell.closeSubpath()
      fillLit(shell, RGBA(hex: 0x5A1A3A), &context)
      var pulp = Path()
      pulp.addArc(
        center: c, radius: g * 0.105, startAngle: .degrees(180), endAngle: .degrees(0),
        clockwise: false)
      pulp.closeSubpath()
      fillLit(pulp, RGBA(hex: 0xF0B020), &context)
    }
  }

  /// Fruit speared on a cocktail pick resting on the rim and dipping into the drink.
  func paintPick(
    _ garnish: ProceduralDrink.Garnish, rim: CGPoint, side: CGFloat,
    _ context: inout GraphicsContext
  ) {
    let start = CGPoint(x: rim.x + side * g * 0.06, y: rim.y - g * 0.22)
    let end = CGPoint(x: cx - side * gw * 0.05, y: liquidTop + (innerBottom - liquidTop) * 0.45)
    var pick = Path()
    pick.move(to: start)
    pick.addLine(to: end)
    context.stroke(
      pick, with: .color(RGBA(hex: 0xC89A5A).color),
      style: StrokeStyle(lineWidth: max(1, g * 0.018), lineCap: .round))
    let (color, count, r): (RGBA, Int, CGFloat) =
      switch garnish {
      case .olive: (RGBA(hex: 0x7A8A2E), 2, g * 0.07)
      case .berries: (RGBA(hex: 0x5A0A2E), 3, g * 0.05)
      case .grapes: (RGBA(hex: 0xC2D070), 3, g * 0.055)
      default: (RGBA(hex: 0x9A0A18), 1, g * 0.075)
      }
    for k in 0..<count {
      let t = 0.85 - CGFloat(k) * 0.2
      let c = CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
      let fruit =
        garnish == .olive
        ? Path(
          ellipseIn: CGRect(x: c.x - r * 1.2, y: c.y - r * 0.85, width: r * 2.4, height: r * 1.7))
        : disc(c, r)
      fillLit(fruit, color, &context)
      if garnish == .olive {
        context.fill(
          disc(CGPoint(x: c.x + side * r * 0.9, y: c.y), r * 0.35),
          with: .color(RGBA(hex: 0xC8281C).color))
      }
      // Specular.
      context.fill(
        disc(CGPoint(x: c.x - r * 0.35, y: c.y - r * 0.35), r * 0.22),
        with: .color(.white.opacity(0.55)))
    }
  }
}

extension RGBA {
  static let white = RGBA(hex: 0xFFFFFF)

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

extension RGBA {
  static let black = RGBA(hex: 0x000000)
}
