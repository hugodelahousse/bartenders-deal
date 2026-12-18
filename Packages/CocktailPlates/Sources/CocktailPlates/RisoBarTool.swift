import CoreGraphics

/// Print each moving part once. The tin and lid share an origin so they can
/// separate during a pour without changing the registration of the drawing.
public struct RisoBarTool: Sendable {
  public let frame: CGRect
  public let image: CGImage?
  public private(set) var isBitters = false

  private static let paper = CatalogInk.paper
  private static let ink = risoInks[0]
  private static let key = ink.mix(PlateColor("#ffffff"), 0.45)
  private static let shadow = ink.mix(PlateColor("#000000"), 0.58)
  private static let silver = CatalogInk.silver.mix(ink, 0.35)

  private init(_ frame: CGRect, _ nodes: [PlateNode]) {
    self.frame = frame
    let scene = PlateScene(
      viewBox: frame,
      defs: [
        .filter(id: "grain", .drinkGrain),
        .dotPattern(id: "dots", size: 3.4, rotation: 22, radius: 1.05, color: Self.shadow),
        .dotPattern(id: "fine", size: 3.4, rotation: 22, radius: 0.6, color: Self.shadow),
      ],
      nodes: nodes, screen: true, isClear: true)
    image = SceneRenderer(scene, width: Int(frame.width) * 3, height: Int(frame.height) * 3)
      .render()
  }

  /// Open the shelf bottle and register its lip at the origin. Use coloured
  /// glass rather than rotating the shelf drawing's horizontal fill line.
  public init?(bottle spec: CatalogArtSpec) {
    guard case .vessel(let vessel) = spec.subject else { return nil }
    isBitters = vessel == .bitters
    var open = spec
    open.cap = .none
    open.glass = spec.glass ?? (spec.opacity < 0.1 ? PlateColor("#68bcd6") : spec.liquid)
    open.liquid = nil
    let builder = CatalogArtBuilder(open)
    var shape = builder.risoShape(vessel)
    let body = Lathe(shape.side)
    let dasher = vessel == .bitters || vessel == .vial
    let neck = dasher ? 26.0 : 0
    let view = PlateView(s: (244 - neck) / (body.top.y * cosTilt), cx: 0, by: 244)
    if let cap = shape.cap { shape.cap = (body.top.y, cap.y1, cap.r) }
    var nodes = builder.risoGlass(shape, body, view)
    if let label = spec.label, let band = shape.label {
      nodes += builder.risoLabel(label, body, band, lift: shape.labelLift, view)
    }
    nodes.append(builder.outline(body, view, open: true))
    if dasher {
      let r = body.top.x * view.s
      nodes.append(
        builder.solidPass([
          .path(
            PathData(
              [
                P2(-r, neck), P2(-r, 14), P2(-5, 10), P2(-4, 0),
                P2(4, 0), P2(5, 10), P2(r, 14), P2(r, neck),
              ], closed: true),
            paint(fill: .color(spec.capColor), stroke: builder.key, width: 1.2)),
          .line(P2(-r, 19), P2(r, 19), paint(stroke: Self.shadow, width: 3)),
        ]))
    }
    let box = CGRect(x: -64, y: -6, width: 128, height: 264)
    let scene = PlateScene(
      viewBox: box, defs: builder.defs, nodes: nodes, screen: true, isClear: true)
    image = SceneRenderer(scene, width: 256, height: 528).render()
    let scale = (dasher ? 114.0 : 166.0) / 244
    frame = box.applying(CGAffineTransform(scaleX: scale, y: scale))
  }

  private struct Ring {
    let y: Double
    let r: Double
    init(_ y: Double, _ r: Double) { self.y = y; self.r = r }

    func point(_ u: Double) -> P2 {
      P2(r * u, y + r * 0.145 * sqrt(max(0, 1 - u * u)))
    }

    func face(_ color: PlateColor) -> PlateNode {
      .ellipse(
        P2(0, y), rx: r, ry: r * 0.145, rotation: nil,
        paint(fill: .color(color), stroke: key, width: 1.1))
    }
  }

  /// A curved strip between two meridians. The ink and halftone wrap around
  /// the shoulder, just as they follow the wall on the serving glass.
  private static func surface(_ top: Ring, _ middle: [Ring], _ bottom: Ring, wood: Bool = false)
    -> [PlateNode]
  {
    func band(_ left: Double, _ right: Double) -> PathData {
      let arc = (0...32).map { left + (right - left) * Double($0) / 32 }
      var p = middle.map { $0.point(left) }
      p += arc.map(bottom.point)
      p += middle.reversed().map { $0.point(right) }
      p += arc.reversed().map(top.point)
      return PathData(p, closed: true)
    }
    let body = band(-1, 1)
    let printPass: [PlateNode] = [
      .path(body, paint(fill: .color(wood ? PlateColor("#bd743f") : silver))),
      .path(band(-1, -0.86), paint(fill: .color(wood ? CatalogInk.brown : ink), fillOpacity: 0.38)),
      .path(
        band(-0.78, -0.54), paint(fill: .color(paper), fillOpacity: 0.6, offset: P2(-0.8, -0.4))),
      .path(band(0.03, 0.47), paint(fill: .ref("fine"))),
      .path(band(0.47, 1), paint(fill: .ref("dots"))),
      .path(band(0.72, 1), paint(fill: .color(shadow), fillOpacity: 0.58)),
      .path(
        body, paint(fill: .empty, stroke: wood ? CatalogInk.cork : key, width: 1.1, roundJoin: true)
      ),
    ]
    // Grain cuts holes in the ink. Give it solid black stock underneath,
    // following the exact front arc so the opening above it stays clear.
    return [
      .path(body, paint(fill: .color(PlateColor("#000000")))),
      .group(printPass, PlateStyle(filter: "grain")),
    ]
  }

  /// The stream and ice are drawn between the opening and the front wall.
  public static let mouth = Self(
    CGRect(x: -45, y: -38, width: 90, height: 18),
    [
      Ring(-29, 42).face(shadow)
    ])

  public static let tin = Self(
    CGRect(x: -45, y: -33, width: 90, height: 124),
    surface(Ring(-29, 42), [Ring(-20, 42), Ring(78, 31)], Ring(82, 29))
      + [seam(-25, 42), seam(77, 31)])

  private static func seam(_ y: Double, _ r: Double) -> PlateNode {
    let ring = Ring(y, r)
    let edge = PathData((0...48).map { ring.point(Double($0) / 24 - 1) })
    return .path(edge, paint(fill: .empty, stroke: shadow, width: 1.5, strokeOpacity: 0.9))
  }

  private static var shoulder: [PlateNode] {
    surface(
      Ring(-69, 17), [Ring(-62, 18), Ring(-55, 30), Ring(-48, 37), Ring(-40, 41), Ring(-36, 42)],
      Ring(-29, 42)) + [seam(-35, 42), seam(-63, 18)]
  }

  public static let lid = Self(
    CGRect(x: -45, y: -91, width: 90, height: 71),
    shoulder + surface(Ring(-86, 16), [Ring(-84, 18)], Ring(-66, 19))
      + [Ring(-86, 16).face(paper)])

  public static let strainer = Self(
    CGRect(x: -45, y: -75, width: 90, height: 55),
    shoulder + [Ring(-69, 17).face(paper)]
      + (-3...3).map {
        .circle(P2(Double($0) * 4, -69), 1.1, paint(fill: .color(shadow)))
      })

  /// Turned beech with a palm swell, pinched waist, and a toothed crushing face.
  public static let muddler: Self = {
    var nodes = surface(
      Ring(-194, 9),
      [
        Ring(-192, 14), Ring(-186, 16), Ring(-175, 15), Ring(-151, 11),
        Ring(-138, 9), Ring(-131, 11), Ring(-126, 11), Ring(-123, 8),
        Ring(-63, 7), Ring(-39, 9), Ring(-22, 15), Ring(-16, 16),
      ], Ring(-8, 16), wood: true)
    nodes += [seam(-181, 15), seam(-177, 15), seam(-130, 11), seam(-16, 16), seam(-12, 16)]
    for x in stride(from: -14.0, through: 14, by: 4) {
      let y = Ring(-8, 16).point(x / 16).y
      let tooth = [P2(x - 2, y - 1), P2(x + 2, y - 1), P2(x + 1, y + 4), P2(x - 1, y + 4)]
      nodes.append(
        .path(
          PathData(tooth, closed: true),
          paint(fill: .color(CatalogInk.cork), stroke: shadow, width: 0.7)))
    }
    return Self(CGRect(x: -19, y: -198, width: 38, height: 200), nodes)
  }()

  /// The larger cup is uppermost, with its pouring lip at (19, 0).
  public static let jigger = Self(
    CGRect(x: -22, y: -6, width: 44, height: 87),
    surface(Ring(0, 19), [Ring(5, 18.5), Ring(36, 8)], Ring(44, 7))
      + surface(Ring(44, 7), [Ring(50, 8), Ring(72, 16)], Ring(75, 16))
      + [seam(42, 7), seam(45, 7), seam(72, 16), Ring(0, 19).face(shadow)])
}

extension RisoBarTool {
  /// A glass pipette with its narrow tip at the origin.
  public static let dropper: Self = {
    let amber = PlateColor("#952c18")
    var nodes: [PlateNode] = [
      .path(
        PathData(
          [P2(-4, -44), P2(-4, -10), P2(-1.6, 0), P2(1.6, 0), P2(4, -10), P2(4, -44)], closed: true),
        paint(fill: .color(key), stroke: paper, width: 0.9)),
      .path(
        PathData(
          [P2(-3, -30), P2(-3, -10), P2(-1, -1), P2(1, -1), P2(3, -10), P2(3, -30)], closed: true),
        paint(fill: .color(amber))),
      .line(P2(-2.5, -39), P2(-2.5, -11), paint(stroke: paper, width: 1.1)),
    ]
    nodes += surface(
      Ring(-75, 2), [Ring(-74, 5), Ring(-70, 7), Ring(-62, 7), Ring(-54, 6)], Ring(-51, 7))
    nodes += surface(Ring(-54, 10), [Ring(-52, 11)], Ring(-42, 11))
    for x in stride(from: -9.0, through: 9, by: 3) {
      nodes.append(.line(P2(x, -52), P2(x, -42), paint(stroke: shadow, width: 1.5)))
    }
    return Self(CGRect(x: -14, y: -79, width: 28, height: 82), nodes)
  }()

  /// The front edge of the scoop is the origin of the falling chips.
  public static let scoop: Self = {
    let shell = PathData(
      [
        P2(-68, -22), P2(-14, -22), P2(-5, -17), P2(0, -2), P2(-4, 0),
        P2(-57, 0), P2(-65, -4), P2(-70, -14),
      ], closed: true)
    let nodes: [PlateNode] = [
      .line(P2(-100, -13), P2(-64, -13), paint(stroke: shadow, width: 11, roundCap: true)),
      .line(P2(-100, -14), P2(-64, -14), paint(stroke: silver, width: 8, roundCap: true)),
      .line(P2(-100, -16), P2(-64, -16), paint(stroke: paper, width: 1, roundCap: true)),
      .path(shell, paint(fill: .color(silver), stroke: key, width: 1)),
      .path(shell, paint(fill: .ref("fine"))),
      .path(
        PathData(
          [P2(-68, -12), P2(-5, -12), P2(0, -2), P2(-4, 0), P2(-57, 0), P2(-65, -4)], closed: true),
        paint(fill: .color(shadow), fillOpacity: 0.68)),
      .line(P2(-62, -9), P2(-6, -9), paint(stroke: paper, width: 1.6)),
      .ellipse(
        P2(-41, -22), rx: 27, ry: 4, rotation: nil,
        paint(fill: .color(shadow), stroke: paper, width: 1)),
    ]
    return Self(CGRect(x: -108, y: -28, width: 110, height: 32), nodes)
  }()
}

extension RisoBarTool {
  private static func chip(rounded: Bool) -> Self {
    let piece = RisoIceChip(center: .zero, radius: 6, angle: 0, rounded: rounded)
    return Self(
      CGRect(x: -8, y: -8, width: 16, height: 16), piece.nodes(at: .zero, radius: 6, angle: 0))
  }

  public static let pebble = chip(rounded: true)
  public static let shard = chip(rounded: false)
}
