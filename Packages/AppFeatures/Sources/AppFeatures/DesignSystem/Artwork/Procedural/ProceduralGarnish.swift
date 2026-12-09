import SwiftUI

// Garnishes for `DrinkPainter`. Sizes are fractions of the master width `m`, so a lime wheel is
// the same size on every glass. The first garnish goes on the right of the glass, the second on
// the left. Garnishes that sit in the drink are drawn before the glass's front wall and tinted by
// the liquid below its surface; rim garnishes are drawn in front of the glass.

extension ProceduralDrink.Garnish {
  /// Sits in the glass (behind its front wall) rather than on the rim.
  func isInGlass(stemmed: Bool) -> Bool {
    switch self {
    case .cherry, .olive, .berries, .grapes, .mint, .celery, .coffeeBeans, .nutmeg, .passionFruit:
      true
    case .twist:
      !stemmed
    case .wheel, .wedge, .pineapple, .chili, .cucumber:
      false
    }
  }
}

extension DrinkPainter {
  /// Garnish unit: the master width, a little enlarged so garnishes read at card size.
  var gm: CGFloat { m * 1.35 }
  var stemmed: Bool { profile.foot != nil }
  var opaque: Bool { profile.body != nil }

  func side(_ index: Int) -> CGFloat { index == 0 ? 1 : -1 }

  func paintInGlassGarnishes(_ context: inout GraphicsContext) {
    for (index, garnish) in drink.garnishes.enumerated() where garnish.isInGlass(stemmed: stemmed) {
      if opaque {
        paintGarnish(garnish, side: side(index), &context)
      } else {
        // Drawn on its own layer so the drink can tint the part below the surface.
        context.drawLayer { layer in
          paintGarnish(garnish, side: side(index), &layer)
          layer.blendMode = .sourceAtop
          layer.fill(
            liquidPath, with: .color(drink.liquid.opacity(drink.liquid.alpha * 0.55).color))
        }
      }
    }
  }

  func paintRimGarnishes(_ context: inout GraphicsContext) {
    for (index, garnish) in drink.garnishes.enumerated()
    where !garnish.isInGlass(stemmed: stemmed) {
      paintGarnish(garnish, side: side(index), &context)
    }
  }

  /// Where a rim garnish sits: the outer edge of the rim on `side`.
  func rimEdge(_ side: CGFloat) -> CGPoint { CGPoint(x: cx + side * rimHalf, y: top) }

  func paintGarnish(
    _ garnish: ProceduralDrink.Garnish, side: CGFloat, _ context: inout GraphicsContext
  ) {
    switch garnish {
    case .wheel(let color): paintWheel(color, side: side, &context)
    case .cucumber: paintCucumber(side: side, &context)
    case .wedge(let color): paintWedge(color, side: side, &context)
    case .twist(let color): paintTwist(color, side: side, &context)
    case .cherry:
      if stemmed && !opaque {
        paintCherry(at: CGPoint(x: cx - side * gm * 0.015, y: innerBottom - gm * 0.04), &context)
      } else {
        paintPick(garnish, side: side, &context)
      }
    case .olive, .berries, .grapes: paintPick(garnish, side: side, &context)
    case .mint: paintMint(side: side, &context)
    case .celery: paintCelery(side: side, &context)
    case .coffeeBeans: paintCoffeeBeans(&context)
    case .nutmeg: paintNutmeg(&context)
    case .pineapple: paintPineapple(side: side, &context)
    case .chili: paintChili(side: side, &context)
    case .passionFruit: paintPassionFruit(side: side, &context)
    }
  }

  // MARK: Shapes

  /// A shape that runs along `spine`, `width(t)` wide at each point (t from 0 to 1).
  func ribbon(_ spine: [CGPoint], width: (CGFloat) -> CGFloat) -> Path {
    guard spine.count > 1 else { return Path() }
    var left: [CGPoint] = []
    var right: [CGPoint] = []
    for (i, p) in spine.enumerated() {
      let a = spine[max(0, i - 1)]
      let b = spine[min(spine.count - 1, i + 1)]
      let dx = b.x - a.x
      let dy = b.y - a.y
      let len = max(0.0001, (dx * dx + dy * dy).squareRoot())
      let w = width(CGFloat(i) / CGFloat(spine.count - 1)) / 2
      left.append(CGPoint(x: p.x - dy / len * w, y: p.y + dx / len * w))
      right.append(CGPoint(x: p.x + dy / len * w, y: p.y - dx / len * w))
    }
    var path = Path()
    path.addLines(left)
    right.reversed().forEach { path.addLine(to: $0) }
    path.closeSubpath()
    return path
  }

  /// Points along a quadratic curve.
  func curve(_ a: CGPoint, _ control: CGPoint, _ b: CGPoint, steps: Int = 12) -> [CGPoint] {
    (0...steps).map { k in
      let t = CGFloat(k) / CGFloat(steps)
      let u = 1 - t
      return CGPoint(
        x: u * u * a.x + 2 * u * t * control.x + t * t * b.x,
        y: u * u * a.y + 2 * u * t * control.y + t * t * b.y)
    }
  }

  /// A pointed leaf from `base` toward `angle` (radians, 0 = right, -π/2 = up).
  func leaf(_ base: CGPoint, angle: Double, length: CGFloat, width: CGFloat, bend: CGFloat = 0.15)
    -> (shape: Path, vein: Path)
  {
    let tip = CGPoint(x: base.x + cos(angle) * length, y: base.y + sin(angle) * length)
    let mid = CGPoint(
      x: (base.x + tip.x) / 2 - sin(angle) * length * bend,
      y: (base.y + tip.y) / 2 + cos(angle) * length * bend)
    let spine = curve(base, mid, tip)
    let shape = ribbon(spine) { t in
      width * sin(.pi * min(1, t * 1.05)).squareRoot() * (1 - t * 0.3)
    }
    return (shape, polyline(Array(spine.prefix(10))))
  }

  /// Lit from the upper left: a warm highlight, the color, then a teal-tinted shadow.
  func fillLit(_ path: Path, _ color: RGBA, _ context: inout GraphicsContext) {
    let box = path.boundingRect
    context.fill(
      path,
      with: .linearGradient(
        Gradient(colors: [
          color.mix(Self.lamp, 0.3).color, color.color,
          color.mix(.black, 0.5).mix(Self.teal, 0.12).color,
        ]), startPoint: CGPoint(x: box.minX, y: box.minY),
        endPoint: CGPoint(x: box.maxX, y: box.maxY)))
  }

  /// A glossy sphere lit from the upper left.
  func sphere(_ c: CGPoint, _ r: CGFloat, _ color: RGBA, _ context: inout GraphicsContext) {
    let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    context.fill(
      disc,
      with: .radialGradient(
        Gradient(colors: [
          color.mix(Self.lamp, 0.45).color, color.color, color.mix(.black, 0.65).color,
        ]), center: CGPoint(x: c.x - r * 0.35, y: c.y - r * 0.35), startRadius: 0,
        endRadius: r * 1.5))
    context.fill(
      Path(
        ellipseIn: CGRect(x: c.x - r * 0.55, y: c.y - r * 0.6, width: r * 0.4, height: r * 0.3)),
      with: .color(Palette.text.opacity(0.75).color))
  }

  // MARK: Citrus

  /// A citrus wheel slotted onto the rim, facing the camera: rind, pith, segments.
  func paintWheel(_ color: RGBA, side: CGFloat, _ context: inout GraphicsContext) {
    let r = gm * 0.072
    let edge = rimEdge(side)
    let c = CGPoint(x: edge.x - side * r * 0.1, y: edge.y - r * 0.5)
    let squash = CGAffineTransform(translationX: -c.x, y: -c.y)
      .concatenating(.init(scaleX: 0.82, y: 1))
      .concatenating(.init(rotationAngle: side * 0.25))
      .concatenating(.init(translationX: c.x, y: c.y))
    func disc(_ radius: CGFloat) -> Path {
      Path(
        ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)
      )
      .applying(squash)
    }
    fillLit(disc(r), color.mix(.black, 0.1), &context)
    context.fill(disc(r * 0.88), with: .color(color.mix(.white, 0.75).color))
    let flesh = color.mix(.white, 0.25)
    context.fill(disc(r * 0.8), with: .color(flesh.mix(.black, 0.25).color))
    var segments = Path()
    let count = 9
    for k in 0..<count {
      let a0 = Double(k) / Double(count) * 2 * .pi + 0.06
      let a1 = Double(k + 1) / Double(count) * 2 * .pi - 0.06
      let inner = r * 0.12
      var seg = Path()
      seg.move(
        to: CGPoint(x: c.x + cos((a0 + a1) / 2) * inner, y: c.y + sin((a0 + a1) / 2) * inner))
      seg.addArc(
        center: c, radius: r * 0.76, startAngle: .radians(a0), endAngle: .radians(a1),
        clockwise: false)
      seg.closeSubpath()
      segments.addPath(seg.applying(squash))
    }
    fillLit(segments, flesh.mix(.white, 0.15), &context)
    // Juice catching the lamp.
    context.stroke(
      Path { p in
        p.addArc(
          center: c, radius: r * 0.94, startAngle: .degrees(190), endAngle: .degrees(250),
          clockwise: false)
      }.applying(squash), with: .color(Self.lamp.mix(.white, 0.4).opacity(0.8).color),
      style: StrokeStyle(lineWidth: line * 1.4, lineCap: .round))
  }

  func paintCucumber(side: CGFloat, _ context: inout GraphicsContext) {
    let r = gm * 0.075
    let edge = rimEdge(side)
    let c = CGPoint(x: edge.x - side * r * 0.1, y: edge.y - r * 0.5)
    let squash = CGAffineTransform(translationX: -c.x, y: -c.y)
      .concatenating(.init(scaleX: 0.82, y: 1))
      .concatenating(.init(translationX: c.x, y: c.y))
    func disc(_ radius: CGFloat, _ at: CGPoint? = nil) -> Path {
      let p = at ?? c
      return Path(
        ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2)
      )
      .applying(squash)
    }
    fillLit(disc(r), RGBA(hex: 0x2E5A22), &context)
    fillLit(disc(r * 0.9), RGBA(hex: 0xC8DCA0), &context)
    context.fill(disc(r * 0.45), with: .color(RGBA(hex: 0xDCE8B8).color))
    var seeds = Path()
    for k in 0..<8 {
      let a = Double(k) / 8 * 2 * .pi
      let p = CGPoint(x: c.x + cos(a) * r * 0.3, y: c.y + sin(a) * r * 0.3)
      seeds.addPath(
        Path(
          ellipseIn: CGRect(x: p.x - r * 0.05, y: p.y - r * 0.08, width: r * 0.1, height: r * 0.16)
        )
        .applying(squash))
    }
    context.fill(seeds, with: .color(RGBA(hex: 0xF0F4D8).opacity(0.9).color))
  }

  /// A wedge perched on the rim, peel down, its cut flesh up, tilted out.
  func paintWedge(_ color: RGBA, side: CGFloat, _ context: inout GraphicsContext) {
    let r = gm * 0.066
    let edge = rimEdge(side)
    let c = CGPoint(x: edge.x + side * r * 0.15, y: edge.y - r * 0.2)
    let turn = CGAffineTransform(translationX: -c.x, y: -c.y)
      .concatenating(.init(rotationAngle: side * -0.35))
      .concatenating(.init(translationX: c.x, y: c.y))
    func half(_ radius: CGFloat, squash: CGFloat = 1) -> Path {
      var p = Path()
      p.addArc(
        center: .zero, radius: radius, startAngle: .degrees(0), endAngle: .degrees(180),
        clockwise: false)
      p.closeSubpath()
      return p.applying(.init(scaleX: 1, y: squash)).applying(.init(translationX: c.x, y: c.y))
        .applying(turn)
    }
    fillLit(half(r), color.mix(.black, 0.1), &context)
    let flesh = color.mix(.white, 0.3)
    context.fill(half(r * 0.86, squash: 0.9), with: .color(color.mix(.white, 0.75).color))
    fillLit(half(r * 0.8, squash: 0.85), flesh, &context)
    // Cut face: segments fanning from the core.
    var cuts = Path()
    for k in 1..<5 {
      let a = Double(k) / 5 * .pi
      cuts.move(to: c)
      cuts.addLine(to: CGPoint(x: c.x + cos(a) * r * 0.78, y: c.y + sin(a) * r * 0.66))
    }
    context.stroke(
      cuts.applying(turn), with: .color(color.mix(.white, 0.7).opacity(0.7).color),
      lineWidth: line * 0.8)
    // Top face of the flesh, catching the lamp.
    var cut = Path()
    cut.move(to: CGPoint(x: c.x - r * 0.95, y: c.y))
    cut.addLine(to: CGPoint(x: c.x + r * 0.95, y: c.y))
    context.stroke(
      cut.applying(turn), with: .color(Self.lamp.mix(.white, 0.5).opacity(0.85).color),
      style: StrokeStyle(lineWidth: line * 1.6, lineCap: .round))
  }

  /// A spiral of peel: the rind faces out on the front of each turn, the pale pith shows on the
  /// back. On stemware it hangs over the rim; in tumblers it rests in the drink and curls up out
  /// of it.
  func paintTwist(_ color: RGBA, side: CGFloat, _ context: inout GraphicsContext) {
    let a: CGPoint
    let b: CGPoint
    if stemmed {
      a = CGPoint(x: cx + side * rimHalf * 0.75, y: top - gm * 0.05)
      b = CGPoint(x: cx + side * (rimHalf + gm * 0.06), y: top + gm * 0.15)
    } else {
      a = CGPoint(x: cx + side * rimHalf * 0.15, y: liquidTop + gm * 0.05)
      b = CGPoint(x: cx + side * (rimHalf + gm * 0.02), y: top - gm * 0.12)
    }
    let radius = gm * 0.03
    let width = gm * 0.042
    let turns = 1.6
    let n = 48
    let dx = b.x - a.x
    let dy = b.y - a.y
    let len = (dx * dx + dy * dy).squareRoot()
    let axis = CGPoint(x: dx / len, y: dy / len)
    let normal = CGPoint(x: -axis.y, y: axis.x)
    var front = Path()
    var back = Path()
    var edge = Path()
    var previous: (CGPoint, CGPoint, Bool)? = nil
    for i in 0...n {
      let t = CGFloat(i) / CGFloat(n)
      let theta = Double(t) * turns * 2 * .pi + 0.6
      let z = cos(theta)
      let taper = sin(Double.pi * Double(min(1, 0.08 + t * 0.92))).squareRoot()
      let p = CGPoint(
        x: a.x + dx * t + normal.x * sin(theta) * radius,
        y: a.y + dy * t + normal.y * sin(theta) * radius)
      let h = width * (0.5 + 0.5 * abs(z)) * taper / 2
      let p0 = CGPoint(x: p.x - axis.x * h, y: p.y - axis.y * h)
      let p1 = CGPoint(x: p.x + axis.x * h, y: p.y + axis.y * h)
      if let (q0, q1, wasFront) = previous {
        var quad = Path()
        quad.addLines([q0, p0, p1, q1])
        quad.closeSubpath()
        if z > 0 || wasFront {
          front.addPath(quad)
          edge.move(to: q0)
          edge.addLine(to: p0)
        } else {
          back.addPath(quad)
        }
      }
      previous = (p0, p1, z > 0)
    }
    context.fill(back, with: .color(color.mix(.black, 0.45).color))
    fillLit(front, color, &context)
    context.stroke(
      edge, with: .color(Self.lamp.mix(.white, 0.35).opacity(0.8).color),
      style: StrokeStyle(lineWidth: line, lineCap: .round))
  }

  // MARK: Fruit

  func paintCherry(at c: CGPoint, _ context: inout GraphicsContext) {
    let r = gm * 0.032
    var stem = Path()
    stem.move(to: CGPoint(x: c.x, y: c.y - r * 0.8))
    stem.addQuadCurve(
      to: CGPoint(x: c.x + r * 1.6, y: c.y - r * 3.4),
      control: CGPoint(x: c.x - r * 0.2, y: c.y - r * 2.6))
    context.stroke(
      stem, with: .color(RGBA(hex: 0x5A3A1A).color),
      style: StrokeStyle(lineWidth: max(line, r * 0.18), lineCap: .round))
    sphere(c, r, RGBA(hex: 0x9A0A1C), &context)
  }

  /// Fruit speared on a cocktail pick resting on the rim and dipping into the drink.
  func paintPick(
    _ garnish: ProceduralDrink.Garnish, side: CGFloat, _ context: inout GraphicsContext
  ) {
    let start = CGPoint(x: cx + side * (rimHalf + gm * 0.04), y: top - gm * 0.1)
    let end =
      opaque
      ? CGPoint(x: cx - side * rimHalf * 0.2, y: top + gm * 0.02)
      : CGPoint(
        x: cx - side * min(rimHalf * 0.3, halfWidth(innerBottomUnit) * 0.5),
        y: liquidTop + (innerBottom - liquidTop) * 0.55)
    func at(_ t: CGFloat) -> CGPoint {
      CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
    }
    var pick = Path()
    pick.move(to: start)
    pick.addLine(to: end)
    context.stroke(
      pick, with: .color(RGBA(hex: 0xC8A060).color),
      style: StrokeStyle(lineWidth: max(1, gm * 0.007), lineCap: .round))
    // A bead on the end of the pick.
    sphere(start, gm * 0.01, Palette.ember, &context)
    let angle = atan2(end.y - start.y, end.x - start.x)
    switch garnish {
    case .olive:
      for t in [0.62, 0.84] as [CGFloat] {
        let c = at(t)
        let olive = Path(
          ellipseIn: CGRect(x: -gm * 0.034, y: -gm * 0.025, width: gm * 0.068, height: gm * 0.05)
        ).applying(
          CGAffineTransform(rotationAngle: angle).concatenating(.init(translationX: c.x, y: c.y)))
        context.fill(
          olive,
          with: .radialGradient(
            Gradient(colors: [
              RGBA(hex: 0xB8C060).color, RGBA(hex: 0x6E7E2A).color, RGBA(hex: 0x2A3410).color,
            ]), center: CGPoint(x: c.x - gm * 0.012, y: c.y - gm * 0.012), startRadius: 0,
            endRadius: gm * 0.045))
        let pimento = CGPoint(x: c.x - cos(angle) * gm * 0.03, y: c.y - sin(angle) * gm * 0.03)
        context.fill(
          Path(
            ellipseIn: CGRect(
              x: pimento.x - gm * 0.011, y: pimento.y - gm * 0.013, width: gm * 0.022,
              height: gm * 0.026)),
          with: .color(RGBA(hex: 0xC8281C).color))
        context.fill(
          Path(
            ellipseIn: CGRect(
              x: c.x - gm * 0.015, y: c.y - gm * 0.02, width: gm * 0.016, height: gm * 0.01)),
          with: .color(Palette.text.opacity(0.6).color))
      }
    case .berries(let color):
      for t in [0.5, 0.66, 0.82] as [CGFloat] {
        let c = at(t)
        let r = gm * 0.026
        sphere(c, r, color, &context)
        // Drupelets.
        var dots = Path()
        for k in 0..<6 {
          let a = Double(k) / 6 * 2 * .pi
          let p = CGPoint(x: c.x + cos(a) * r * 0.55, y: c.y + sin(a) * r * 0.55)
          dots.addEllipse(
            in: CGRect(x: p.x - r * 0.2, y: p.y - r * 0.2, width: r * 0.4, height: r * 0.4))
        }
        context.stroke(
          dots, with: .color(color.mix(.black, 0.5).opacity(0.6).color), lineWidth: line * 0.6)
      }
    case .grapes:
      for t in [0.5, 0.67, 0.84] as [CGFloat] {
        sphere(at(t), gm * 0.028, RGBA(hex: 0xC2D070), &context)
      }
    default:
      sphere(at(0.55), gm * 0.032, RGBA(hex: 0x9A0A1C), &context)
    }
  }

  func paintPassionFruit(side: CGFloat, _ context: inout GraphicsContext) {
    let surface = ring(liquidTopUnit, inset: wall)
    let r = min(gm * 0.07, surface.width * 0.3)
    let c = CGPoint(x: surface.midX + side * surface.width * 0.12, y: surface.midY)
    // Half shell floating, cut face up.
    var shell = Path()
    shell.addArc(
      center: c, radius: r, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
    shell.closeSubpath()
    fillLit(
      shell.applying(
        .init(translationX: -c.x, y: -c.y).concatenating(.init(scaleX: 1, y: 0.55)).concatenating(
          .init(translationX: c.x, y: c.y))), RGBA(hex: 0x5A1A3A), &context)
    let face = CGRect(x: c.x - r, y: c.y - r * 0.3, width: r * 2, height: r * 0.6)
    context.fill(Path(ellipseIn: face), with: .color(RGBA(hex: 0x6A2A44).color))
    let pulp = face.insetBy(dx: r * 0.12, dy: r * 0.06)
    fillLit(Path(ellipseIn: pulp), RGBA(hex: 0xF0B020), &context)
    var random = SeededRandom(drink.seed &+ 21)
    var seeds = Path()
    for _ in 0..<9 {
      let a = random.in(0...(2 * Double.pi))
      let d = random.in(0.1...0.75)
      let p = CGPoint(
        x: pulp.midX + cos(a) * d * pulp.width / 2, y: pulp.midY + sin(a) * d * pulp.height / 2)
      seeds.addEllipse(
        in: CGRect(x: p.x - gm * 0.004, y: p.y - gm * 0.003, width: gm * 0.008, height: gm * 0.006))
    }
    context.fill(seeds, with: .color(RGBA(hex: 0x1A0A06).color))
  }

  func paintPineapple(side: CGFloat, _ context: inout GraphicsContext) {
    let edge = rimEdge(side)
    let r = gm * 0.11
    // The core of the wedge sits just inside the rim; the rind arcs up and out.
    let core = CGPoint(x: edge.x - side * r * 0.25, y: edge.y + r * 0.15)
    let a0 = side > 0 ? -Double.pi * 0.62 : -Double.pi * 0.38
    let a1 = side > 0 ? -Double.pi * 0.18 : -Double.pi * 0.82
    let leaves = RGBA(hex: 0x3E7A34)
    // Fronds, behind the slice.
    let frondBase = CGPoint(x: core.x + cos(a0) * r * 0.85, y: core.y + sin(a0) * r * 0.85)
    for (k, a) in [-2.2, -1.85, -1.5].enumerated() {
      let (shape, _) = leaf(
        frondBase, angle: side > 0 ? a : -.pi - a, length: gm * (0.1 + 0.02 * Double(k)),
        width: gm * 0.018, bend: 0.08 * side)
      fillLit(shape, k == 1 ? leaves.mix(Self.lamp, 0.15) : leaves, &context)
    }
    var flesh = Path()
    flesh.move(to: core)
    flesh.addArc(
      center: core, radius: r, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: side < 0
    )
    flesh.closeSubpath()
    fillLit(flesh, RGBA(hex: 0xF2C84A), &context)
    // Fibers from the core.
    var fibers = Path()
    for k in 1..<6 {
      let a = a0 + (a1 - a0) * Double(k) / 6
      fibers.move(to: CGPoint(x: core.x + cos(a) * r * 0.2, y: core.y + sin(a) * r * 0.2))
      fibers.addLine(to: CGPoint(x: core.x + cos(a) * r * 0.8, y: core.y + sin(a) * r * 0.8))
    }
    context.stroke(
      fibers, with: .color(RGBA(hex: 0xFFE89A).opacity(0.5).color), lineWidth: line * 0.7)
    // Rind: a band along the outer arc with diamond marks.
    var rind = Path()
    rind.addArc(
      center: core, radius: r * 0.93, startAngle: .radians(a0), endAngle: .radians(a1),
      clockwise: side < 0)
    context.stroke(
      rind, with: .color(RGBA(hex: 0x8A6A2A).color),
      style: StrokeStyle(lineWidth: r * 0.14, lineCap: .butt))
    context.stroke(
      rind, with: .color(RGBA(hex: 0x3A2A10).color),
      style: StrokeStyle(lineWidth: r * 0.1, lineCap: .butt, dash: [r * 0.05, r * 0.1]))
  }

  func paintChili(side: CGFloat, _ context: inout GraphicsContext) {
    let edge = rimEdge(side)
    let start = CGPoint(x: edge.x - side * gm * 0.02, y: edge.y - gm * 0.03)
    let spine = curve(
      start, CGPoint(x: edge.x + side * gm * 0.09, y: edge.y - gm * 0.02),
      CGPoint(x: edge.x + side * gm * 0.07, y: edge.y + gm * 0.13))
    let pod = ribbon(spine) { t in gm * 0.035 * (1 - t * 0.85) }
    fillLit(pod, RGBA(hex: 0xC8141C), &context)
    context.stroke(
      polyline(Array(spine.prefix(8))), with: .color(Self.lamp.mix(.white, 0.4).opacity(0.6).color),
      style: StrokeStyle(lineWidth: line, lineCap: .round))
    var cap = Path()
    cap.addEllipse(
      in: CGRect(
        x: start.x - gm * 0.02, y: start.y - gm * 0.014, width: gm * 0.04, height: gm * 0.028))
    fillLit(cap, RGBA(hex: 0x3E7A34), &context)
  }

  // MARK: Herbs and stalks

  /// A bouquet of mint rising from the drink: darker leaves at the back, lit ones in front.
  func paintMint(side: CGFloat, _ context: inout GraphicsContext) {
    let base = CGPoint(x: cx + side * rimHalf * 0.3, y: top + gm * 0.015)
    let leaves: [(angle: Double, length: CGFloat, color: UInt32)] = [
      (-2.5, 0.06, 0x24521F), (-0.6, 0.06, 0x24521F), (-1.95, 0.075, 0x346E2A),
      (-1.15, 0.075, 0x346E2A), (-2.25, 0.06, 0x4E9A3A), (-1.6, 0.085, 0x4E9A3A),
      (-0.95, 0.055, 0x5EA845), (-1.85, 0.05, 0x6CB84A),
    ]
    var stem = Path()
    stem.move(to: CGPoint(x: base.x, y: base.y + gm * 0.04))
    stem.addLine(to: CGPoint(x: base.x + side * gm * 0.005, y: base.y - gm * 0.03))
    context.stroke(stem, with: .color(RGBA(hex: 0x4A7A30).color), lineWidth: line * 1.5)
    for (k, l) in leaves.enumerated() {
      let origin = CGPoint(
        x: base.x + CGFloat(k % 3 - 1) * gm * 0.006, y: base.y - CGFloat(k) * gm * 0.004)
      let (shape, vein) = leaf(
        origin, angle: l.angle, length: gm * l.length, width: gm * l.length * 0.55,
        bend: k.isMultiple(of: 2) ? 0.12 : -0.12)
      fillLit(shape, RGBA(hex: l.color), &context)
      context.stroke(
        vein, with: .color(RGBA(hex: 0xA8D888).opacity(0.45).color), lineWidth: line * 0.6)
    }
  }

  func paintCelery(side: CGFloat, _ context: inout GraphicsContext) {
    let foot = CGPoint(x: cx + side * gw * 0.12, y: liquidTop + (innerBottom - liquidTop) * 0.7)
    let tip = CGPoint(x: cx + side * (rimHalf * 0.55 + gm * 0.02), y: top - gm * 0.13)
    let spine = curve(
      foot, CGPoint(x: (foot.x + tip.x) / 2, y: (foot.y + tip.y) / 2), tip, steps: 4)
    let stalk = ribbon(spine) { _ in gm * 0.032 }
    fillLit(stalk, RGBA(hex: 0x9CC05A), &context)
    for offset in [-0.3, 0.25] as [CGFloat] {
      let rib = spine.map { CGPoint(x: $0.x + offset * gm * 0.032, y: $0.y) }
      context.stroke(
        polyline(rib), with: .color(RGBA(hex: 0x6A8E3A).opacity(0.7).color), lineWidth: line * 0.7)
    }
    for (k, a) in [-2.2, -1.6, -1.0].enumerated() {
      let (shape, vein) = leaf(tip, angle: a, length: gm * 0.05, width: gm * 0.035, bend: 0.1)
      fillLit(shape, RGBA(hex: k == 1 ? 0x7AAA3A : 0x5E8E32), &context)
      context.stroke(
        vein, with: .color(RGBA(hex: 0xC8E098).opacity(0.4).color), lineWidth: line * 0.5)
    }
  }

  // MARK: On the surface

  func paintCoffeeBeans(_ context: inout GraphicsContext) {
    let surface = ring(liquidTopUnit, inset: wall)
    for k in -1...1 {
      let c = CGPoint(
        x: surface.midX + CGFloat(k) * min(gm * 0.04, surface.width * 0.18),
        y: surface.midY + CGFloat(abs(k)) * surface.height * 0.1 - gm * 0.004)
      let turn = CGAffineTransform(rotationAngle: Double(k) * 0.5 + 0.2)
        .concatenating(.init(translationX: c.x, y: c.y))
      let bean = Path(
        ellipseIn: CGRect(x: -gm * 0.017, y: -gm * 0.011, width: gm * 0.034, height: gm * 0.022)
      ).applying(turn)
      fillLit(bean, RGBA(hex: 0x4A2810), &context)
      var crease = Path()
      crease.move(to: CGPoint(x: -gm * 0.013, y: 0))
      crease.addCurve(
        to: CGPoint(x: gm * 0.013, y: 0), control1: CGPoint(x: -gm * 0.004, y: -gm * 0.006),
        control2: CGPoint(x: gm * 0.004, y: gm * 0.006))
      context.stroke(
        crease.applying(turn), with: .color(RGBA(hex: 0x1A0A04).color), lineWidth: line * 0.8)
    }
  }

  /// Grated nutmeg dusted over the surface, densest in the middle.
  func paintNutmeg(_ context: inout GraphicsContext) {
    let surface = ring(liquidTopUnit, inset: wall)
    var dust = context
    dust.clip(to: Path(ellipseIn: surface))
    var random = SeededRandom(drink.seed &+ 11)
    var specks = Path()
    for _ in 0..<44 {
      let a = random.in(0...(2 * Double.pi))
      let d = random.next() * random.next()
      let p = CGPoint(
        x: surface.midX + cos(a) * d * surface.width * 0.45,
        y: surface.midY + sin(a) * d * surface.height * 0.45)
      let r = gm * random.in(0.0018...0.004)
      specks.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
    dust.fill(specks, with: .color(RGBA(hex: 0x6A3A18).opacity(0.85).color))
  }
}
