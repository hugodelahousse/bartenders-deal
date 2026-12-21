import CoreGraphics

/// Print each moving part once. The tin and lid share an origin so they can
/// separate during a pour without changing the registration of the drawing.
public struct BarTool: Sendable {
  public let frame: CGRect
  public let image: CGImage?
  public private(set) var isBitters = false

  private static let shadow = risoInks[0].mix(PlateColor("#000000"), 0.58)

  fileprivate init(_ frame: CGRect, _ nodes: [PlateNode]) {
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
  public init?(bottle spec: CatalogArtSpec, style: PlateArtStyle) {
    guard case .vessel(let vessel) = spec.subject else { return nil }
    isBitters = vessel == .bitters
    var open = spec
    open.cap = .none
    open.glass = spec.glass ?? (spec.opacity < 0.1 ? PlateColor("#68bcd6") : spec.liquid)
    open.liquid = nil
    let engraved = style == .engraved
    let builder = CatalogArtBuilder(open, style: engraved ? .engraved : .riso, pixelHeight: 528)
    var shape = engraved ? VesselShape.of(vessel) : builder.risoShape(vessel)
    let body = Lathe(shape.side)
    let dasher = vessel == .bitters || vessel == .vial
    let neck = dasher ? 26.0 : 0
    let view = PlateView(s: (244 - neck) / (body.top.y * cosTilt), cx: 0, by: 244)
    if let cap = shape.cap { shape.cap = (body.top.y, cap.y1, cap.r) }
    var nodes =
      engraved ? builder.engravedGlass(shape, body, view) : builder.risoGlass(shape, body, view)
    if let label = spec.label, let band = shape.label {
      nodes +=
        engraved
        ? builder.engravedLabel(label, body, band, lift: shape.labelLift, view)
        : builder.risoLabel(label, body, band, lift: shape.labelLift, view)
    }
    if engraved {
      nodes += builder.engravedOutline(body, view, open: true)
    } else {
      nodes.append(builder.outline(body, view, open: true))
    }
    if dasher {
      let r = body.top.x * view.s
      let neckNodes: [PlateNode] = [
        .path(
          PathData(
            [
              P2(-r, neck), P2(-r, 14), P2(-5, 10), P2(-4, 0),
              P2(4, 0), P2(5, 10), P2(r, 14), P2(r, neck),
            ], closed: true),
          paint(fill: .color(spec.capColor), stroke: builder.key, width: 1.2)),
        .line(P2(-r, 19), P2(r, 19), paint(stroke: Self.shadow, width: 3)),
      ]
      nodes += engraved ? neckNodes : [builder.solidPass(neckNodes)]
    }
    let box = CGRect(x: -64, y: -6, width: 128, height: 264)
    let scene = PlateScene(
      viewBox: box, defs: builder.defs, nodes: nodes, screen: !engraved, isClear: true)
    image = SceneRenderer(scene, width: 256, height: 528).render()
    let scale = (dasher ? 114.0 : 166.0) / 244
    frame = box.applying(CGAffineTransform(scaleX: scale, y: scale))
  }
}

extension PlateArtStyle {
  public var tools: BarTools { self == .engraved ? .engraved : .riso }
}

public struct BarTools: Sendable {
  fileprivate static let mouthFrame = CGRect(x: -45, y: -38, width: 90, height: 18)
  fileprivate static let tinFrame = CGRect(x: -45, y: -33, width: 90, height: 124)
  fileprivate static let strainerFrame = CGRect(x: -45, y: -75, width: 90, height: 55)
  public static func pouringBounds(shaker: Bool) -> CGRect {
    tinFrame.union(shaker ? strainerFrame : mouthFrame)
  }
  public static let riso = Self(engraved: false)
  public static let engraved = Self(engraved: true)

  public let mouth: BarTool
  public let tin: BarTool
  public let lid: BarTool
  public let strainer: BarTool
  public let muddler: BarTool
  public let jigger: BarTool
  public let dropper: BarTool
  public let scoop: BarTool
  public let pebble: BarTool
  public let shard: BarTool

  private init(engraved: Bool) {
    let drawing = ToolDrawing(engraved: engraved)
    mouth = drawing.mouth
    tin = drawing.tin
    lid = drawing.lid
    strainer = drawing.strainer
    muddler = drawing.muddler
    jigger = drawing.jigger
    dropper = drawing.dropper
    scoop = drawing.scoop
    pebble = drawing.pebble
    shard = drawing.shard
  }
}

private struct ToolDrawing {
  let engraved: Bool
  private var paper: PlateColor { engraved ? PlateColor("#f1ece1") : CatalogInk.paper }
  private var ink: PlateColor { risoInks[0] }
  private var key: PlateColor {
    engraved ? CatalogInk.engraving : ink.mix(PlateColor("#ffffff"), 0.45)
  }
  private var shadow: PlateColor {
    engraved ? PlateColor("#171a1c") : ink.mix(PlateColor("#000000"), 0.58)
  }
  private var silver: PlateColor {
    engraved ? PlateColor("#606362") : CatalogInk.silver.mix(ink, 0.35)
  }

  private struct Ring {
    let y: Double
    let r: Double
    init(_ y: Double, _ r: Double) { self.y = y; self.r = r }

    func point(_ u: Double) -> P2 {
      P2(r * u, y + r * 0.145 * sqrt(max(0, 1 - u * u)))
    }

    func face(_ color: PlateColor, key: PlateColor) -> PlateNode {
      .ellipse(
        P2(0, y), rx: r, ry: r * 0.145, rotation: nil,
        paint(fill: .color(color), stroke: key, width: 1.1))
    }
  }

  /// A curved strip between two meridians. The ink and halftone wrap around
  /// the shoulder, just as they follow the wall on the serving glass.
  private func surface(_ top: Ring, _ middle: [Ring], _ bottom: Ring, wood: Bool = false)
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
    if engraved {
      // Highlights run along the meridians. Shorter curved strokes turn
      // around the right side and follow each change of radius.
      let base = wood ? PlateColor("#81552f") : PlateColor("#303639")
      let shine = wood ? PlateColor("#e2b46f") : paper
      let rings = [top] + middle + [bottom]
      var out: [PlateNode] = [.path(body, paint(fill: .color(base)))]
      func edge(_ u: Double, _ width: Double, _ opacity: Double) {
        out.append(
          .path(
            PathData(rings.map { $0.point(u) }),
            paint(
              fill: .empty,
              stroke: shine, width: width, strokeOpacity: opacity)))
      }
      if !wood {
        out.append(.path(band(-0.64, -0.39), paint(fill: .color(shine), fillOpacity: 0.27)))
        out.append(.path(band(0.26, 0.88), paint(fill: .color(shadow), fillOpacity: 0.76)))
      }
      for u in [-0.94, -0.87, -0.68, -0.56, -0.39, -0.24, 0.18, 0.24, 0.81, 0.9, 0.95] {
        edge(u, u == -0.56 ? 1.25 : 0.45, wood ? 0.43 : 0.72)
      }
      var cuts = PathData()
      for (a, b) in zip(rings, rings.dropFirst()) {
        let count = max(1, Int((b.y - a.y) / 1.8))
        for i in 0..<count {
          let t = (Double(i) + 0.5) / Double(count)
          let ring = Ring(lerp(a.y, b.y, t), lerp(a.r, b.r, t))
          let start = wood ? 0.45 : -0.22 + 0.35 * sin(t * .pi)
          cuts.add(
            (0...16).map { j in
              let u = Double(j) / 16
              return ring.point(lerp(start, 0.98, u)) + P2(0, (1 - u) * min(3.5, ring.r * 0.15))
            })
        }
      }
      out.append(.path(cuts, paint(fill: .empty, stroke: shine, width: 0.46, strokeOpacity: 0.75)))
      out.append(.path(body, paint(fill: .empty, stroke: key, width: 0.96, roundJoin: true)))
      return out
    }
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
  var mouth: BarTool {
    BarTool(
      BarTools.mouthFrame,
      [
        Ring(-29, 42).face(shadow, key: key)
      ])
  }

  var tin: BarTool {
    BarTool(
      BarTools.tinFrame,
      surface(Ring(-29, 42), [Ring(-20, 42), Ring(78, 31)], Ring(82, 29))
        + [seam(-25, 42), seam(77, 31)])
  }

  private func seam(_ y: Double, _ r: Double) -> PlateNode {
    let ring = Ring(y, r)
    let edge = PathData((0...48).map { ring.point(Double($0) / 24 - 1) })
    return .path(
      edge,
      paint(
        fill: .empty, stroke: engraved ? key : shadow, width: engraved ? 0.62 : 1.5,
        strokeOpacity: 0.9))
  }

  private var shoulder: [PlateNode] {
    surface(
      Ring(-69, 17), [Ring(-62, 18), Ring(-55, 30), Ring(-48, 37), Ring(-40, 41), Ring(-36, 42)],
      Ring(-29, 42)) + [seam(-35, 42), seam(-63, 18)]
  }

  var lid: BarTool {
    BarTool(
      CGRect(x: -45, y: -91, width: 90, height: 71),
      shoulder + surface(Ring(-86, 16), [Ring(-84, 18)], Ring(-66, 19))
        + [Ring(-86, 16).face(paper, key: key)])
  }

  var strainer: BarTool {
    BarTool(
      BarTools.strainerFrame,
      shoulder + [Ring(-69, 17).face(paper, key: key)]
        + (-3...3).map {
          .circle(P2(Double($0) * 4, -69), 1.1, paint(fill: .color(shadow)))
        })
  }

  /// Turned beech with a palm swell, pinched waist, and a toothed crushing face.
  var muddler: BarTool {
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
    return BarTool(CGRect(x: -19, y: -198, width: 38, height: 200), nodes)
  }

  /// The larger cup is uppermost, with its pouring lip at (19, 0).
  var jigger: BarTool {
    BarTool(
      CGRect(x: -22, y: -6, width: 44, height: 87),
      surface(Ring(0, 19), [Ring(5, 18.5), Ring(36, 8)], Ring(44, 7))
        + surface(Ring(44, 7), [Ring(50, 8), Ring(72, 16)], Ring(75, 16))
        + [seam(42, 7), seam(45, 7), seam(72, 16), Ring(0, 19).face(shadow, key: key)])
  }
}

extension ToolDrawing {
  /// A glass pipette with its narrow tip at the origin.
  var dropper: BarTool {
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
    return BarTool(CGRect(x: -14, y: -79, width: 28, height: 82), nodes)
  }

  /// The front edge of the scoop is the origin of the falling chips.
  var scoop: BarTool {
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
      engraved
        ? .path(
          PathData(
            (0..<20).flatMap { i -> [P2] in
              let x = -62.0 + Double(i) * 2.6
              return [P2(x, -20), P2(x + 2, -13)]
            }), paint(fill: .empty, stroke: key, width: 0.4))
        : .path(shell, paint(fill: .ref("fine"))),
      .path(
        PathData(
          [P2(-68, -12), P2(-5, -12), P2(0, -2), P2(-4, 0), P2(-57, 0), P2(-65, -4)], closed: true),
        paint(fill: .color(shadow), fillOpacity: 0.68)),
      .line(P2(-62, -9), P2(-6, -9), paint(stroke: paper, width: 1.6)),
      .ellipse(
        P2(-41, -22), rx: 27, ry: 4, rotation: nil,
        paint(fill: .color(shadow), stroke: paper, width: 1)),
    ]
    return BarTool(CGRect(x: -108, y: -28, width: 110, height: 32), nodes)
  }
}

extension ToolDrawing {
  private func chip(rounded: Bool) -> BarTool {
    let piece = PreparationChip(center: .zero, radius: 6, angle: 0, rounded: rounded)
    return BarTool(
      CGRect(x: -8, y: -8, width: 16, height: 16),
      piece.nodes(at: .zero, radius: 6, angle: 0, engraved: engraved))
  }

  var pebble: BarTool { chip(rounded: true) }
  var shard: BarTool { chip(rounded: false) }
}
