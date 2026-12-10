import CoreGraphics
import Foundation

/// A vessel's lathe profile and fittings, in the plates' units: y up from the base, x the
/// outer radius.
struct VesselShape {
  /// Outer profile control points, base to lip.
  var side: [P2]
  /// Liquid level.
  var fill: Double
  /// The label's band of the body.
  var label: (y0: Double, y1: Double)?
  /// Where the cap sits and how wide it is (the neck's radius at the lip, more or less).
  var cap: (y0: Double, y1: Double, r: Double)?
  /// Wall thickness and the height of the inside floor.
  var t = 0.012
  var floor = 0.03
  /// Labels that stand proud of the glass (bitters' oversized wrap).
  var labelLift = 0.002
  /// Not glass: a tin, a cup, a bowl.
  var opaque = false
  /// No cap: the rim and what's inside show from above.
  var open = false

  // swift-format-ignore
  static func of(_ v: CatalogArtSpec.Vessel) -> VesselShape {
    switch v {
    case .tall:
      VesselShape(side: [P2(0.148, 0), P2(0.155, 0.012), P2(0.155, 0.5), P2(0.148, 0.56), P2(0.115, 0.63), P2(0.066, 0.69), P2(0.046, 0.74), P2(0.045, 0.85)],
        fill: 0.6, label: (0.12, 0.4), cap: (0.84, 0.94, 0.05))
    case .shouldered:
      VesselShape(side: [P2(0.158, 0), P2(0.166, 0.012), P2(0.166, 0.5), P2(0.16, 0.55), P2(0.1, 0.6), P2(0.055, 0.63), P2(0.044, 0.67), P2(0.044, 0.79)],
        fill: 0.55, label: (0.14, 0.42), cap: (0.78, 0.86, 0.05))
    case .squat:
      VesselShape(side: [P2(0.205, 0), P2(0.213, 0.012), P2(0.213, 0.38), P2(0.2, 0.44), P2(0.12, 0.5), P2(0.062, 0.54), P2(0.05, 0.58), P2(0.05, 0.66)],
        fill: 0.44, label: (0.09, 0.31), cap: (0.65, 0.73, 0.056), t: 0.016, floor: 0.04)
    case .round:
      VesselShape(side: [P2(0.13, 0), P2(0.172, 0.03), P2(0.205, 0.12), P2(0.21, 0.22), P2(0.19, 0.33), P2(0.13, 0.42), P2(0.066, 0.48), P2(0.047, 0.53), P2(0.046, 0.65)],
        fill: 0.4, label: (0.1, 0.29), cap: (0.64, 0.72, 0.052))
    case .decanter:
      VesselShape(side: [P2(0.16, 0), P2(0.205, 0.03), P2(0.226, 0.1), P2(0.22, 0.2), P2(0.17, 0.29), P2(0.085, 0.35), P2(0.052, 0.39), P2(0.05, 0.47)],
        fill: 0.3, label: (0.07, 0.21), cap: (0.46, 0.6, 0.05), t: 0.018, floor: 0.04)
    case .wine:
      VesselShape(side: [P2(0.14, 0), P2(0.146, 0.012), P2(0.146, 0.48), P2(0.14, 0.55), P2(0.1, 0.64), P2(0.058, 0.71), P2(0.044, 0.77), P2(0.042, 0.93)],
        fill: 0.62, label: (0.1, 0.36), cap: (0.82, 0.94, 0.044))
    case .sparkling:
      VesselShape(side: [P2(0.158, 0), P2(0.165, 0.012), P2(0.165, 0.44), P2(0.156, 0.52), P2(0.112, 0.62), P2(0.066, 0.7), P2(0.051, 0.76), P2(0.05, 0.89)],
        fill: 0.6, label: (0.1, 0.3), cap: (0.7, 0.92, 0.053), t: 0.014)
    case .bitters:
      VesselShape(side: [P2(0.1, 0), P2(0.105, 0.01), P2(0.105, 0.3), P2(0.096, 0.34), P2(0.052, 0.38), P2(0.034, 0.41), P2(0.033, 0.44)],
        fill: 0.33, label: (0.025, 0.33), cap: (0.43, 0.52, 0.036), labelLift: 0.012)
    case .swingTop:
      VesselShape(side: [P2(0.14, 0), P2(0.146, 0.012), P2(0.146, 0.34), P2(0.136, 0.41), P2(0.09, 0.49), P2(0.05, 0.55), P2(0.042, 0.59), P2(0.046, 0.62)],
        fill: 0.47, label: (0.1, 0.28), cap: (0.62, 0.69, 0.046))
    case .vial:
      VesselShape(side: [P2(0.08, 0), P2(0.084, 0.01), P2(0.084, 0.24), P2(0.075, 0.28), P2(0.032, 0.31), P2(0.026, 0.33), P2(0.026, 0.36)],
        fill: 0.27, label: (0.05, 0.2), cap: (0.35, 0.43, 0.031), t: 0.009, floor: 0.02)
    case .soda:
      VesselShape(side: [P2(0.095, 0), P2(0.1, 0.01), P2(0.1, 0.22), P2(0.096, 0.27), P2(0.07, 0.36), P2(0.04, 0.44), P2(0.03, 0.5), P2(0.031, 0.53)],
        fill: 0.44, label: (0.06, 0.2), cap: (0.53, 0.555, 0.036), t: 0.01, floor: 0.02)
    case .beer:
      VesselShape(side: [P2(0.12, 0), P2(0.126, 0.01), P2(0.126, 0.36), P2(0.115, 0.42), P2(0.062, 0.52), P2(0.037, 0.6), P2(0.036, 0.68)],
        fill: 0.58, label: (0.1, 0.28), cap: (0.68, 0.705, 0.041))
    case .milk:
      VesselShape(side: [P2(0.135, 0), P2(0.142, 0.012), P2(0.142, 0.32), P2(0.135, 0.38), P2(0.096, 0.44), P2(0.075, 0.48), P2(0.075, 0.52), P2(0.08, 0.54)],
        fill: 0.46, label: (0.09, 0.26), cap: (0.535, 0.565, 0.082))
    case .jar:
      VesselShape(side: [P2(0.19, 0), P2(0.2, 0.012), P2(0.2, 0.3), P2(0.19, 0.33), P2(0.176, 0.35), P2(0.176, 0.37)],
        fill: 0.31, label: (0.1, 0.23), cap: (0.36, 0.43, 0.186), t: 0.014)
    case .can:
      VesselShape(side: [P2(0.165, 0), P2(0.172, 0.01), P2(0.172, 0.38), P2(0.165, 0.392)],
        fill: 0, label: (0.03, 0.37), labelLift: 0.001, opaque: true)
    case .cup:
      VesselShape(side: [P2(0.085, 0), P2(0.1, 0.012), P2(0.142, 0.06), P2(0.166, 0.14), P2(0.174, 0.21)],
        fill: 0.18, t: 0.012, floor: 0.02, opaque: true, open: true)
    case .bowl:
      VesselShape(side: [P2(0.1, 0), P2(0.13, 0.012), P2(0.2, 0.05), P2(0.246, 0.1), P2(0.262, 0.13)],
        fill: 0.11, t: 0.014, floor: 0.02, opaque: true, open: true)
    }
  }
}

/// A radius profile sampled bottom to top, read at any height.
struct Lathe {
  let pts: [P2]

  init(_ control: [P2], smooth: Bool = true) {
    pts = smooth ? GlassGeometry.catmull(control, 10) : control
  }
  init(points: [P2]) { pts = points }

  var top: P2 { pts[pts.count - 1] }
  var base: P2 { pts[0] }
  var maxR: Double { pts.map(\.x).max() ?? 0 }

  func r(_ y: Double) -> Double {
    if y <= pts[0].y { return pts[0].x }
    for i in 1..<pts.count where pts[i].y >= y {
      let a = pts[i - 1], b = pts[i]
      return b.y > a.y ? lerp(a.x, b.x, (y - a.y) / (b.y - a.y)) : b.x
    }
    return top.x
  }

  /// The profile between two heights, ends included.
  func between(_ y0: Double, _ y1: Double, inset: Double = 0) -> [P2] {
    let mid = pts.filter { $0.y > y0 && $0.y < y1 }
    return ([P2(r(y0), y0)] + mid + [P2(r(y1), y1)]).map { P2(max(0, $0.x - inset), $0.y) }
  }

  /// The solid of revolution's outline: both sides, the base's front arc, the top's back arc.
  func silhouette(_ v: PlateView, from y0: Double? = nil, to y1: Double? = nil) -> [P2] {
    let prof = between(y0 ?? base.y, y1 ?? top.y)
    let b = prof[0], t = prof[prof.count - 1]
    return prof.reversed().map { v.p(V3(-$0.x, $0.y, 0)) } + v.ring(b.x, b.y, .pi, 0)
      + prof.map { v.p(V3($0.x, $0.y, 0)) } + v.ring(t.x, t.y, 0, -.pi)
  }

  /// The front of a band of the surface between two heights, as a closed shape.
  func front(_ v: PlateView, _ y0: Double, _ y1: Double, lift: Double, inset: Double = 0.16)
    -> [P2]
  {
    let a0 = inset, a1 = .pi - inset
    let prof = between(y0, y1).map { P2($0.x + lift, $0.y) }
    return meridian(v, prof, a0) + v.ring(r(y1) + lift, y1, a0, a1, 36)
      + meridian(v, prof, a1).reversed() + v.ring(r(y0) + lift, y0, a1, a0, 36)
  }
}

extension PlateView {
  init(s: Double, cx: Double, by: Double) {
    self.s = s
    self.cx = cx
    self.by = by
  }
}

/// Draws a catalog item's art on a dark ground, on a 2:3 sheet, in one of the plates' styles:
/// - riso: the plates' inks, grain, dot screens and misregistration (`risoScene`); ink screens
///   onto the ground.
/// - engraved: white-line engraving (`engravedScene` on a dark ground): light linework,
///   meridian hatching, tinted liquid and the plates' highlight stripes
///   (`CatalogArtBuilder+Engraved.swift`).
///
/// The shapes (vessels, labels, caps, produce) are the same in both.
final class CatalogArtBuilder {
  static let width = 200.0, height = 300.0

  let spec: CatalogArtSpec
  let style: PlateStyleKind
  let id: String
  let ground = PlateColor(r: 0, g: 0, b: 0)
  let paper = CatalogInk.paper
  /// The key ink: riso's darkest spot ink, lightened to read on black, or the engraving's light
  /// line.
  let key: PlateColor
  let grain: String
  /// How much heavier lines are drawn than at detail size, so engraved linework still reads in a
  /// small slot (a row is ~0.6 px per unit of the sheet).
  let weight: Double
  var defs: [PlateDef]
  private var patterns = 0
  /// The spot inks' offset from the key: the plates' liquid shift.
  let shift = P2(1.6, -1)

  init(
    _ spec: CatalogArtSpec, style: PlateStyleKind = .riso, pixelHeight: Int = 630,
    id: String = "ca"
  ) {
    self.spec = spec
    self.style = style
    self.id = id
    grain = id + "g"
    switch style {
    case .riso:
      key = spec.ink.mix(PlateColor("#ffffff"), 0.45)
      weight = 1
      defs = [
        .filter(id: grain, .grain),
        .dotPattern(id: id + "d1", size: 3.4, rotation: 22, radius: 1.05, color: key),
        .dotPattern(id: id + "d2", size: 3.4, rotation: 22, radius: 0.6, color: key),
      ]
    case .engraved:
      key = CatalogInk.engraving
      weight = min(2.4, max(1, pow(630 / Double(max(pixelHeight, 1)), 0.62)))
      defs = []
    }
  }

  func scene() -> PlateScene {
    var o: [PlateNode] = [
      .rect(
        CGRect(x: 0, y: 0, width: Self.width, height: Self.height), paint(fill: .color(ground)))
    ]
    switch (spec.subject, style) {
    case (.vessel(let v), .riso): o += vessel(VesselShape.of(v))
    case (.vessel(let v), .engraved): o += engravedVessel(VesselShape.of(v))
    case (.produce(let p), _): o += produce(p)
    }
    return PlateScene(
      viewBox: CGRect(x: 0, y: 0, width: Self.width, height: Self.height), defs: defs, nodes: o,
      screen: style == .riso)
  }

  // MARK: Passes

  /// One pass of spot ink, screened and grained like the plates' ink passes.
  private func inkPass(_ nodes: [PlateNode], offset: P2? = nil) -> PlateNode {
    .group(nodes, PlateStyle(multiply: true, filter: grain, offset: offset))
  }

  /// Flat, opaque ink (labels, caps, ceramic) with the grain's gaps showing what's under it.
  private func solidPass(_ nodes: [PlateNode], offset: P2? = nil) -> PlateNode {
    .group(nodes, PlateStyle(filter: grain, offset: offset))
  }

  /// Opaque marks in the builder's style: grained ink (riso), or as drawn (engraved).
  func solid(_ nodes: [PlateNode]) -> PlateNode {
    style == .riso ? solidPass(nodes) : .group(nodes, PlateStyle())
  }

  /// Registers a clip path and returns its id.
  func clip(_ pts: [P2]) -> String {
    patterns += 1
    let cid = id + "k" + String(patterns)
    defs.append(.clip(id: cid, .path(PathData(pts, closed: true))))
    return cid
  }

  private func dots(
    _ color: PlateColor, size: Double = 3, rotation: Double = -15, radius: Double = 0.95
  )
    -> String
  {
    patterns += 1
    let pid = id + "p" + String(patterns)
    defs.append(
      .dotPattern(id: pid, size: size, rotation: rotation, radius: radius, color: color))
    return pid
  }

  // MARK: Framing

  /// Scales an object `top` tall and `radius` wide into the sheet, standing on a shelf near the
  /// bottom. Small things are drawn a little larger than life so they still read in a row.
  func view(top: Double, radius: Double, base: Double) -> PlateView {
    let w = Self.width, h = Self.height
    let fitW = (w - 36) / (2 * radius)
    let fitH = (h - 64) / (top * cosTilt + radius * tilt)
    let s = min(fitW, fitH, 250 / max(top, 0.62))
    return PlateView(s: s, cx: w / 2, by: h - 30 - base * tilt * s)
  }

  // MARK: Vessels

  /// The view that fits a vessel, cap and saucer included, into the sheet.
  func view(_ shape: VesselShape, _ body: Lathe) -> PlateView {
    let capTop = shape.cap?.y1 ?? body.top.y
    let extra = spec.subject == .vessel(.cup) ? 0.27 : 0
    return view(
      top: max(capTop, body.top.y + (shape.open ? 0.06 : 0)), radius: max(body.maxR, extra),
      base: max(body.base.x, extra))
  }

  private func vessel(_ shape: VesselShape) -> [PlateNode] {
    let body = Lathe(shape.side)
    let v = view(shape, body)
    var o: [PlateNode] = []
    if spec.subject == .vessel(.cup) { o += saucer(v) }
    if shape.opaque {
      o += ceramic(shape, body, v)
    } else {
      o += glassContents(shape, body, v)
      o += glassBody(shape, body, v)
    }
    if let label = spec.label, let band = shape.label {
      o += self.label(label, body, band, lift: shape.labelLift, v)
    }
    o.append(outline(body, v, open: shape.open))
    if let cap = shape.cap { o += self.cap(cap, body, v) }
    return o
  }

  /// Liquid and what floats in it, seen through clear glass.
  private func glassContents(_ shape: VesselShape, _ body: Lathe, _ v: PlateView) -> [PlateNode] {
    var o: [PlateNode] = []
    let inner = Lathe(points: body.pts.map { P2(max(0, $0.x - shape.t), $0.y) })
    let y0 = shape.floor, y1 = shape.fill
    if let col = spec.liquid, y1 > y0 {
      let prof = inner.between(y0, y1)
      let dk = col.mix(PlateColor("#000000"), 0.35)
      let pid = dots(dk)
      let poly =
        prof.reversed().map { v.p(V3(-$0.x, $0.y, 0)) } + v.ring(prof[0].x, y0, .pi, 0, 48)
        + prof.map { v.p(V3($0.x, $0.y, 0)) } + v.ring(inner.r(y1), y1, 0, -.pi)
      o.append(
        inkPass(
          [
            .path(
              PathData(poly, closed: true),
              paint(fill: .color(col), fillOpacity: lerp(0.42, 1, spec.opacity))),
            .path(PathData(bandOf(v, prof, 0, 0.62), closed: true), paint(fill: .ref(pid))),
            .path(
              PathData(bandOf(v, prof, 0, 0.2), closed: true),
              paint(fill: .color(dk), fillOpacity: 0.55)),
          ], offset: shift))
      // The surface, lighter, where it shows below the shoulder.
      o.append(
        .path(
          PathData(v.ring(inner.r(y1), y1, 0, tau), closed: true),
          paint(fill: .color(col.mix(paper, 0.55)), fillOpacity: 0.6, offset: shift)))
    }
    if let contents = spec.contents {
      o += self.contents(contents, inner, shape, v)
    }
    return o
  }

  /// The glass: tint, dot shading on the shadow side, and the plates' highlight stripe.
  private func glassBody(_ shape: VesselShape, _ body: Lathe, _ v: PlateView) -> [PlateNode] {
    let sil = body.silhouette(v)
    var b: [PlateNode] = [
      .path(PathData(sil, closed: true), paint(fill: .color(key), fillOpacity: 0.12))
    ]
    if let tint = spec.glass {
      b.append(
        .path(PathData(sil, closed: true), paint(fill: .color(tint), fillOpacity: 0.55)))
    }
    let side = body.between(0.01, body.top.y)
    b.append(.path(PathData(bandOf(v, side, 0, 0.5), closed: true), paint(fill: .ref(id + "d2"))))
    b.append(.path(PathData(bandOf(v, side, 0, 0.22), closed: true), paint(fill: .ref(id + "d1"))))
    let hl = body.between(0.04, body.top.y - 0.04)
    return [
      inkPass(b),
      .path(
        PathData(bandOf(v, hl, 2.25, 2.42), closed: true),
        paint(fill: .color(paper), fillOpacity: 0.42)),
    ]
  }

  private func outline(_ body: Lathe, _ v: PlateView, open: Bool) -> PlateNode {
    let sil = body.silhouette(v)
    let lip = body.top
    var nodes: [PlateNode] = [
      .path(
        PathData(sil, closed: true), paint(fill: .empty, stroke: key, width: 1.1, roundJoin: true))
    ]
    nodes.append(
      .path(
        PathData(v.ring(lip.x, lip.y, 0, tau), closed: true),
        paint(fill: .empty, stroke: key, width: open ? 1.1 : 0.9)))
    return inkPass(nodes)
  }

  /// Tins, cups and bowls: a flat body of ink with dot shading, the inside showing over the rim.
  private func ceramic(_ shape: VesselShape, _ body: Lathe, _ v: PlateView) -> [PlateNode] {
    let isCan = spec.subject == .vessel(.can)
    let colour = isCan ? CatalogInk.silver : paper
    let sil = body.silhouette(v)
    let side = body.between(0.01, body.top.y)
    var o: [PlateNode] = [
      solidPass([.path(PathData(sil, closed: true), paint(fill: .color(colour), fillOpacity: 0.86))]
      ),
      inkPass([
        .path(PathData(bandOf(v, side, 0, 0.5), closed: true), paint(fill: .ref(id + "d2"))),
        .path(PathData(bandOf(v, side, 0, 0.2), closed: true), paint(fill: .ref(id + "d1"))),
      ]),
    ]
    let lip = body.top
    if isCan {
      o.append(
        solidPass([
          .path(
            PathData(v.ring(lip.x, lip.y, 0, tau), closed: true),
            paint(fill: .color(colour.mix(paper, 0.4)), fillOpacity: 0.9)),
          .path(
            PathData(v.ring(lip.x * 0.86, lip.y, 0, tau), closed: true),
            paint(fill: .empty, stroke: key, width: 0.6)),
        ]))
      return o
    }
    // The inside wall, then what's in it.
    let rim = lip.x - shape.t
    o.append(
      solidPass([
        .path(
          PathData(v.ring(rim, lip.y, 0, tau), closed: true),
          paint(fill: .color(paper.mix(ground, 0.45)), fillOpacity: 0.95))
      ]))
    guard let col = spec.liquid else { return o }
    if spec.contents == nil {
      // A drink's surface: coffee, with a lighter crema ring.
      let r = body.r(shape.fill) - shape.t
      o.append(
        inkPass(
          [
            .path(
              PathData(v.ring(r, shape.fill, 0, tau), closed: true),
              paint(fill: .color(col.mix(paper, 0.18)))),
            .path(
              PathData(v.ring(r * 0.78, shape.fill, 0, tau), closed: true),
              paint(fill: .color(col))),
          ], offset: shift))
      return o
    }
    o += heap(col, rim: rim, y: lip.y, v)
    return o
  }

  /// A mound over a bowl's rim: salt or ground spice, stippled.
  private func heap(_ col: PlateColor, rim: Double, y: Double, _ v: PlateView) -> [PlateNode] {
    let c = v.p(V3(0, y, 0)), rx = rim * 0.94 * v.s, ry = rim * tilt * 0.94 * v.s
    let rise = rim * 0.42 * v.s
    var pts: [P2] = []
    for i in 0...48 {
      let a = .pi * Double(i) / 48
      pts.append(P2(c.x + rx * cos(a), c.y + ry * sin(a)))
    }
    for i in 0...48 {
      let a = .pi * Double(i) / 48
      let x = cos(.pi - a), bump = pow(max(0, 1 - x * x), 0.7)
      pts.append(P2(c.x + rx * cos(.pi - a), c.y - rise * bump - ry * 0.2 * sin(a)))
    }
    var rand = SeededRandom(seed: plateHash(id + "heap"))
    var stipple = PathData(), flecks = PathData()
    for _ in 0..<260 {
      let x = rand.next() * 2 - 1, h = rand.next()
      let top = rise * pow(max(0, 1 - x * x), 0.7)
      let p = P2(c.x + rx * x * 0.96, c.y + ry * 0.6 - h * (top + ry * 0.6))
      if rand.next() < 0.5 { stipple.addDot(p) } else { flecks.addDot(p) }
    }
    let spice = spec.contents == .spices
    var o: [PlateNode] = [
      inkPass(
        [
          .path(
            PathData(pts, closed: true), paint(fill: .color(col), fillOpacity: spice ? 1 : 0.85)),
          .path(stipple, paint(stroke: col.mix(ground, 0.4), width: 1.1, roundCap: true)),
        ], offset: shift)
    ]
    if spice {
      o.append(
        inkPass(
          [
            .path(flecks, paint(stroke: CatalogInk.red, width: 1.4, roundCap: true)),
            .path(
              stipple,
              paint(stroke: CatalogInk.sunflower, width: 0.9, roundCap: true, offset: P2(3, 2))),
          ]))
      // A star anise and a cinnamon quill on top, from the garnish library.
      let s = painter()
      var out: [PlateNode] = []
      let top = y + rim * 0.42 / tilt * tilt + 0.01
      for p in [
        primStick(V3(-rim * 0.5, y + 0.03, 0.06), V3(rim * 0.2, y + 0.09, 0.02), 0.012, "wood"),
        primBall(BallOptions(c: V3(rim * 0.35, top, 0.05), b: 0.028, col: "anise")),
      ] {
        p.paint(v, s, &out)
      }
      o.append(solidPass(out))
      defs += s.defs
    } else {
      o.append(
        inkPass([.path(flecks, paint(stroke: paper, width: 1, roundCap: true))]))
    }
    return o
  }

  private func saucer(_ v: PlateView) -> [PlateNode] {
    let r = 0.27, y = -0.004
    return [
      solidPass([
        .path(
          PathData(v.ring(r, y, 0, tau), closed: true),
          paint(fill: .color(paper), fillOpacity: 0.8)),
        .path(
          PathData(v.ring(r * 0.62, y + 0.004, 0, tau), closed: true),
          paint(fill: .color(paper.mix(ground, 0.25)), fillOpacity: 0.9)),
      ]),
      inkPass([
        .path(
          PathData(v.ring(r, y, 0, tau), closed: true),
          paint(fill: .empty, stroke: key, width: 1)),
        .path(
          PathData(
            v.ring(r, y, 0.1, .pi - 0.1) + v.ring(r * 0.9, y + 0.004, .pi - 0.1, 0.1), closed: true),
          paint(fill: .ref(id + "d2"))),
      ]),
      handle(v),
    ]
  }

  /// The cup's handle, on the right, drawn before the cup so the body overlaps its root.
  private func handle(_ v: PlateView) -> PlateNode {
    let (outer, inner) = handleShape(v)
    return solidPass([
      .path(PathData(outer + inner, closed: true), paint(fill: .color(paper), fillOpacity: 0.86)),
      .path(PathData(outer), paint(fill: .empty, stroke: key, width: 0.9)),
    ])
  }

  /// The cup handle's outer edge and its inner edge (reversed, to close the loop).
  func handleShape(_ v: PlateView) -> (outer: [P2], inner: [P2]) {
    let c = v.p(V3(0.18, 0.12, 0)), rx = 0.055 * v.s, ry = 0.06 * v.s
    let outer = (0...40).map { i -> P2 in
      let a = -.pi / 2 + .pi * Double(i) / 40
      return P2(c.x + rx * cos(a), c.y + ry * sin(a))
    }
    let inner = outer.reversed().map { P2(c.x + ($0.x - c.x) * 0.55, c.y + ($0.y - c.y) * 0.6) }
    return (outer, inner)
  }

  // MARK: Labels and caps

  /// Where a label's word sits and how big it is: the upper part of the band when a stripe of
  /// colour runs under it, else the middle, as large as fits.
  func labelWord(
    _ label: CatalogArtSpec.Label, _ body: Lathe, _ band: (y0: Double, y1: Double), lift: Double,
    _ v: PlateView, em: Double = 0.47
  ) -> (at: P2, size: Double) {
    let (y0, y1) = band
    let hasBand = label.band != nil
    let wordY = hasBand ? lerp(y0, y1, 0.62) : lerp(y0, y1, 0.5)
    let r = body.r(wordY) + lift
    let centre = v.p(V3(0, wordY, r))
    let span = 2 * r * v.s * 0.8
    let height = (y1 - y0) * cosTilt * v.s
    let count = Double(max(3, label.word.count))
    let fs = min(height * (hasBand ? 0.36 : 0.5), span / (em * count))
    return (P2(centre.x, centre.y + fs * 0.36), fs)
  }

  /// The label's colour stripe, under the word.
  func labelStripe(_ band: (y0: Double, y1: Double)) -> (y0: Double, y1: Double) {
    (lerp(band.y0, band.y1, 0.14), lerp(band.y0, band.y1, 0.32))
  }

  private func label(
    _ label: CatalogArtSpec.Label, _ body: Lathe, _ band: (y0: Double, y1: Double), lift: Double,
    _ v: PlateView
  ) -> [PlateNode] {
    let (y0, y1) = band
    let isCan = spec.subject == .vessel(.can)
    var nodes: [PlateNode] = [
      .path(
        PathData(body.front(v, y0, y1, lift: lift, inset: isCan ? 0.02 : 0.16), closed: true),
        paint(fill: .color(paper), fillOpacity: 0.9))
    ]
    var o: [PlateNode] = []
    // The word sits in the upper part; a stripe of spot ink runs under it.
    if let col = label.band {
      let (b0, b1) = labelStripe(band)
      o.append(
        solidPass(
          [
            .path(
              PathData(
                body.front(v, b0, b1, lift: lift + 0.001, inset: isCan ? 0.02 : 0.16), closed: true),
              paint(fill: .color(col)))
          ], offset: P2(0.9, -0.6)))
    }
    let (at, fs) = labelWord(label, body, band, lift: lift, v)
    nodes.append(
      .text(
        label.word, at,
        PlateStyle(
          fill: .color(ground), face: .condensed, fontSize: fs, letterSpacing: fs * 0.03,
          anchor: .middle)))
    // Two rules, top and bottom, in the key.
    let rules: [PlateNode] = [lerp(y0, y1, 0.92), lerp(y0, y1, 0.06)].map { y in
      .path(
        PathData(v.ring(body.r(y) + lift + 0.001, y, 0.3, .pi - 0.3, 30)),
        paint(fill: .empty, stroke: ground, width: 0.5))
    }
    return [solidPass(nodes + rules)] + o
  }

  /// The cap's lathe profile, and whether its top is flat (an ellipse to fill), or nil for none.
  func capProfile(_ cap: (y0: Double, y1: Double, r: Double), _ body: Lathe) -> (
    profile: [P2], flatTop: Bool
  )? {
    let (y0, y1, r) = cap
    let h = y1 - y0
    var profile: [P2]
    var flatTop = true
    switch spec.cap {
    case .none: return nil
    case .screw: profile = [P2(r, y0), P2(r, y1)]
    case .cork:
      profile = [
        P2(r * 0.8, y0), P2(r * 0.8, y0 + h * 0.35), P2(r * 1.18, y0 + h * 0.36), P2(r * 1.18, y1),
      ]
    case .stopper:
      profile = [
        P2(r * 0.8, y0), P2(r * 0.8, y0 + h * 0.3), P2(r * 1.5, y0 + h * 0.4),
        P2(r * 1.5, y0 + h * 0.52), P2(r * 0.7, y0 + h * 0.62), P2(r * 0.7, y0 + h * 0.7),
        P2(r * 1.05, y1 - h * 0.08), P2(r * 0.8, y1),
      ]
    case .foil:
      let neck = body.between(y0, body.top.y).map { P2($0.x + 0.004, $0.y) }
      profile = neck + [P2(body.top.x + 0.006, y1)]
    case .swing:
      profile =
        Lathe([
          P2(r * 0.85, y0), P2(r * 1.15, y0 + h * 0.45), P2(r * 0.9, y1 - h * 0.1), P2(0.001, y1),
        ]).pts
      flatTop = false
    case .dasher:
      profile = [
        P2(r * 1.12, y0), P2(r * 1.12, y0 + h * 0.55), P2(r * 0.5, y0 + h * 0.62), P2(r * 0.32, y1),
      ]
    case .crown: profile = [P2(r * 1.12, y0), P2(r * 1.08, y1)]
    case .lid: profile = [P2(r, y0), P2(r, y1)]
    }
    return (profile, flatTop)
  }

  private func cap(_ cap: (y0: Double, y1: Double, r: Double), _ body: Lathe, _ v: PlateView)
    -> [PlateNode]
  {
    let (y0, y1, r) = cap
    let h = y1 - y0
    let col = spec.capColor
    guard let (profile, flatTop) = capProfile(cap, body) else { return [] }
    let lathe = Lathe(points: profile)
    let sil = lathe.silhouette(v)
    let fill = spec.cap == .swing ? paper : col
    var nodes: [PlateNode] = [
      .path(PathData(sil, closed: true), paint(fill: .color(fill), fillOpacity: 0.92))
    ]
    if flatTop {
      let t = lathe.top
      nodes.append(
        .path(
          PathData(v.ring(t.x, t.y, 0, tau), closed: true),
          paint(fill: .color(fill.mix(paper, 0.35)))))
    }
    var o: [PlateNode] = [solidPass(nodes, offset: P2(-0.7, 0.5))]
    var lines: [PlateNode] = [
      .path(PathData(bandOf(v, lathe.pts, 0, 0.45), closed: true), paint(fill: .ref(id + "d1"))),
      .path(
        PathData(sil, closed: true), paint(fill: .empty, stroke: key, width: 0.8, roundJoin: true)),
    ]
    switch spec.cap {
    case .screw, .lid:
      // Knurling.
      for k in 0..<7 {
        let a = 0.35 + Double(k) * 0.4
        lines.append(
          .path(
            PathData([
              v.p(V3(r * cos(a), y0 + h * 0.15, r * sin(a))),
              v.p(V3(r * cos(a), y1 - h * 0.12, r * sin(a))),
            ]),
            paint(fill: .empty, stroke: key, width: 0.5)))
      }
    case .swing:
      // The wire bail, down both sides of the neck.
      let below = y0 - 0.07
      for sx in [-1.0, 1.0] {
        lines.append(
          .path(
            PathData([
              v.p(V3(sx * r * 1.1, y0 + h * 0.4, 0)), v.p(V3(sx * body.r(below) * 1.05, below, 0)),
            ]),
            paint(fill: .empty, stroke: CatalogInk.silver, width: 0.9)))
      }
    case .foil:
      lines.append(
        .path(
          PathData(v.ring(body.r(y0) + 0.004, y0, 0, .pi)),
          paint(fill: .empty, stroke: key, width: 0.6)))
    default: break
    }
    o.append(inkPass(lines))
    return o
  }

  // MARK: Contents

  func contents(
    _ contents: CatalogArtSpec.Contents, _ inner: Lathe, _ shape: VesselShape, _ v: PlateView
  ) -> [PlateNode] {
    let s = painter()
    var prims: [GarnishPrim] = []
    var rand = SeededRandom(seed: plateHash(id + contents.rawValue))
    let top = shape.fill - 0.02
    switch contents {
    case .cherries, .olives:
      let b = contents == .cherries ? 0.042 : 0.036
      var y = shape.floor + b
      var row = 0
      while y < top {
        let n = 4
        for k in 0..<n {
          let a = Double(k) / Double(n) * tau + Double(row) * 0.7 + rand.next() * 0.3
          let r = inner.r(y) - b * 1.1
          let c = V3(r * cos(a) * 0.8, y, r * sin(a) * 0.8)
          prims.append(
            primBall(
              contents == .cherries
                ? BallOptions(c: c, b: b, col: "cherry", dimple: true)
                : BallOptions(
                  c: c, a: b * 1.25, b: b, dir: norm(V3(cos(a + 1), 0.3, sin(a + 1))), col: "olive",
                  pimento: true)))
        }
        y += b * 1.55
        row += 1
      }
    case .cubes:
      // Sugar cubes, stacked loosely: paper squares with a shaded side.
      var nodes: [PlateNode] = []
      let e = 0.05
      var y = shape.floor + e / 2
      var row = 0
      while y < 0.3 {
        for k in 0..<3 {
          let x =
            (Double(k) - 1) * e * 1.15 + (row % 2 == 0 ? 0 : e * 0.5) + (rand.next() - 0.5) * 0.01
          let c = v.p(V3(x, y, 0.08)), hs = e * 0.5 * v.s
          let face = [
            P2(c.x - hs, c.y - hs), P2(c.x + hs, c.y - hs), P2(c.x + hs, c.y + hs),
            P2(c.x - hs, c.y + hs),
          ]
          let topFace = [
            P2(c.x - hs, c.y - hs), P2(c.x + hs, c.y - hs), P2(c.x + hs * 0.7, c.y - hs * 1.5),
            P2(c.x - hs * 1.3, c.y - hs * 1.5),
          ]
          nodes.append(
            .path(PathData(face, closed: true), paint(fill: .color(paper), fillOpacity: 0.85)))
          nodes.append(
            .path(PathData(topFace, closed: true), paint(fill: .color(paper), fillOpacity: 0.6)))
          nodes.append(
            .path(PathData(face, closed: true), paint(fill: .empty, stroke: key, width: 0.4)))
        }
        y += e * 1.05
        row += 1
      }
      return [solid(nodes)]
    case .heap, .spices:
      return []
    }
    var out: [PlateNode] = []
    s.tint = spec.liquid
    s.tintAmount = 0.25
    for p in prims.stableSorted(by: \.depth) { p.paint(v, s, &out) }
    defs += s.defs
    return [solid(out)]
  }

  // MARK: Produce

  private var painterCount = 0
  func painter(look: GarnishLook = .refined) -> Painter {
    painterCount += 1
    return Painter(
      style, id: id + "q" + String(painterCount), ink: key, paper: paper, look: look, dark: true)
  }

  private func produce(_ kind: CatalogArtSpec.Produce) -> [PlateNode] {
    let prims = producePrims(kind).stableSorted(by: \.depth)
    func draw(_ v: PlateView) -> (nodes: [PlateNode], defs: [PlateDef]) {
      // Riso's flat classic inks; the engraving's etched pigment, like its plates' garnish.
      let s = painter(look: style == .riso ? .classic : .refined)
      var out: [PlateNode] = []
      for p in prims { p.paint(v, s, &out) }
      return (out, s.defs)
    }
    // Measure at one scale, then scale and place the drawing to fill the sheet.
    let probe = PlateView(s: 100, cx: 0, by: 0)
    guard let box = bounds(draw(probe).nodes), box.width > 0, box.height > 0 else { return [] }
    let k = min((Self.width - 40) / box.width, (Self.height - 90) / box.height)
    let s = probe.s * k
    let cx = Self.width / 2 - (box.midX * k)
    let by = Self.height - 34 - box.maxY * k
    let (out, d) = draw(PlateView(s: s, cx: cx, by: by))
    defs += d
    return [solid(out)]
  }

  private func producePrims(_ kind: CatalogArtSpec.Produce) -> [GarnishPrim] {
    var prims: [GarnishPrim] = []
    var rand = SeededRandom(seed: plateHash(id + kind.rawValue))
    func ball(
      _ c: V3, _ b: Double, a: Double? = nil, dir: V3? = nil, _ col: String, dimple: Bool = false
    ) {
      prims.append(primBall(BallOptions(c: c, a: a, b: b, dir: dir, col: col, dimple: dimple)))
    }
    func wheel(_ citrus: String, _ c: V3, _ r: Double, yaw: Double = 0.5) {
      prims.append(primWheel(WheelOptions(citrus: citrus, c: c, r: r, yaw: yaw, d: r * 0.2)))
    }
    func leaf(
      _ b: V3, _ u: V3, _ length: Double, _ w: Double, _ shape: LeafShape = .mint,
      col: String = "leaf", teeth: Bool = false, bend: Double = 0.1
    ) {
      let side = norm(cross(u, V3(0, 0, 1)))
      prims.append(
        primLeaf(
          LeafOptions(
            b: b, u: norm(u), v: side, length: length, w: w, shape: shape, col: col,
            shade: "leaf-shade", under: "leaf-under", curl: 0.12, bend: bend, fold: 0.25,
            teeth: teeth ? (n: 7, amp: 0.06) : nil)))
    }
    func stick(_ a: V3, _ b: V3, _ r: Double = 0.006, _ col: String = "stem") {
      prims.append(primStick(a, b, r, col))
    }
    switch kind {
    case .lemon, .lime, .orange, .grapefruit:
      let size: Double = [.lemon: 0.1, .lime: 0.085, .orange: 0.12, .grapefruit: 0.14][kind]!
      let name = kind.rawValue
      let oblong = kind == .lemon || kind == .lime
      // The whole fruit up behind, a slice standing in front of it.
      ball(
        V3(-0.02, size * 1.9, -0.08), size, a: oblong ? size * 1.28 : nil,
        dir: oblong ? norm(V3(1, 0.5, 0)) : nil, "rind-" + name)
      wheel(name, V3(0.04, size * 0.86, 0.12), size * 0.86, yaw: 0.35)
    case .pineapple:
      ball(V3(0, 0.15, 0), 0.105, a: 0.15, dir: V3(0, 1, 0), "#c98a2a")
      // A diamond lattice over the skin.
      let top = V3(0, 0.3, 0)
      for k in 0..<9 {
        let a = -0.9 + Double(k) * 0.23
        leaf(
          top, V3(sin(a) * 0.9, 1, rand.next() * 0.2), 0.12 + 0.07 * (1 - abs(a)), 0.024, .needle,
          bend: 0.05)
      }
    case .berries:
      for i in 0..<30 {
        let y = 1 - 2 * (Double(i) + 0.5) / 30, rr = (1 - y * y).squareRoot(),
          a = Double(i) * 2.39996
        ball(V3(-0.05 + 0.04 * rr * cos(a), 0.06 + 0.045 * y, 0.04 * rr * sin(a)), 0.016, "berry")
      }
      for i in 0..<26 {
        let y = 1 - 2 * (Double(i) + 0.5) / 26, rr = (1 - y * y).squareRoot(),
          a = Double(i) * 2.39996
        ball(
          V3(0.05 + 0.036 * rr * cos(a), 0.05 + 0.042 * y, 0.06 + 0.036 * rr * sin(a)), 0.015,
          "#c0304a")
      }
      ball(V3(0.0, 0.135, -0.02), 0.03, "#3a2a6a")
      ball(V3(-0.01, 0.035, 0.12), 0.028, "#3a2a6a")
    case .passionFruit:
      ball(V3(-0.01, 0.2, -0.05), 0.095, "#5b2a58", dimple: false)
      ball(V3(0.02, 0.075, 0.09), 0.085, a: 0.085, dir: V3(0, 0.2, 1), "#f2a42a")
      for _ in 0..<14 {
        let a = rand.next() * tau, r = rand.next() * 0.05
        ball(V3(0.02 + r * cos(a), 0.08 + r * sin(a) * 0.8, 0.17), 0.008, "seed")
      }
    case .grapes:
      stick(V3(0, 0.3, 0), V3(0.015, 0.36, 0.01), 0.006, "wood")
      for row in 0..<6 {
        let n = max(1, 5 - row)
        for k in 0..<n {
          let x = (Double(k) - Double(n - 1) / 2) * 0.052
          ball(
            V3(x + (rand.next() - 0.5) * 0.01, 0.27 - Double(row) * 0.045, Double(row % 2) * 0.03),
            0.03, "#b5c45a")
        }
      }
    case .mint, .basil:
      let basil = kind == .basil
      stick(V3(0, 0.0, 0), V3(0.01, 0.34, 0), 0.007)
      for k in 0..<5 {
        let y = 0.06 + Double(k) * 0.065, side = k % 2 == 0 ? 1.0 : -1.0
        let len = (basil ? 0.13 : 0.1) * (1 - Double(k) * 0.1)
        leaf(V3(0.006, y, 0), V3(side, 0.7, 0.3), len, basil ? 0.06 : 0.045, teeth: !basil)
        leaf(
          V3(0.006, y + 0.02, 0), V3(-side * 0.8, 0.8, 0.4), len * 0.85, basil ? 0.05 : 0.04,
          teeth: !basil)
      }
      leaf(V3(0.01, 0.34, 0), V3(0.1, 1, 0.2), basil ? 0.08 : 0.06, 0.035, teeth: !basil)
    case .ginger:
      // A knobbly hand of root: lobes branching up.
      for (c, b, d) in [
        (V3(0, 0.07, 0), 0.065, V3(1, 0.2, 0)), (V3(-0.05, 0.15, -0.02), 0.045, V3(-0.4, 1, 0)),
        (V3(0.05, 0.16, 0.01), 0.045, V3(0.5, 1, 0)),
        (V3(-0.07, 0.24, -0.02), 0.035, V3(-0.2, 1, 0)),
        (V3(0.08, 0.25, 0.02), 0.032, V3(0.3, 1, 0)), (V3(0.0, 0.05, 0.07), 0.045, V3(1, -0.1, 0)),
      ] {
        ball(c, b, a: b * 1.35, dir: norm(d), "#e0a96a")
      }
    case .celery:
      for (k, a) in [-0.18, 0.0, 0.16].enumerated() {
        let dir = norm(V3(sin(a), 1, 0.1 * Double(k)))
        ball(V3(0, 0.0, 0) + dir * 0.17, 0.028, a: 0.17, dir: dir, "celery")
        let tip = dir * 0.34
        leaf(tip, dir + V3(0.4, 0.2, 0), 0.08, 0.05, .celery, col: "celery-leaf")
        leaf(tip, dir + V3(-0.4, 0.2, 0.1), 0.07, 0.045, .celery, col: "celery-leaf")
      }
    case .chili:
      // Two peppers, crossed, stalks up.
      for (x, lean, col) in [(-0.03, 0.35, "#d1302b"), (0.04, -0.3, "#f15060")] {
        let d = norm(V3(lean, -1, 0.1)), top = V3(x, 0.32, 0)
        ball(top + d * 0.14, 0.032, a: 0.15, dir: d, col)
        ball(top, 0.02, "leaf")
        stick(top, top + V3(-lean * 0.08, 0.06, 0), 0.007)
      }
    case .cucumber:
      ball(V3(0, 0.2, -0.04), 0.055, a: 0.2, dir: norm(V3(0.45, 1, 0)), "#3f6a32")
      ball(V3(0.02, 0.05, 0.1), 0.05, a: 0.05, dir: V3(0, 0, 1), "#cfe0a0")
      ball(V3(-0.07, 0.07, 0.04), 0.05, a: 0.05, dir: V3(0, 0, 1), "#cfe0a0")
    case .egg:
      ball(V3(-0.02, 0.2, -0.04), 0.075, a: 0.1, dir: V3(0, 1, 0), "#f1e6d0")
      ball(V3(0.03, 0.07, 0.08), 0.068, a: 0.092, dir: norm(V3(1, 0.25, 0)), "#e2bf92")
    }
    return prims
  }

  /// The extent of what nodes draw, in user space (strokes and offsets aside).
  private func bounds(_ nodes: [PlateNode]) -> CGRect? {
    var box: CGRect?
    func add(_ p: P2, _ r: Double = 0) {
      let b = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
      box = box.map { $0.union(b) } ?? b
    }
    func walk(_ n: PlateNode) {
      switch n {
      case .path(let d, _):
        for c in d.commands {
          switch c {
          case .move(let p), .line(let p), .dot(let p): add(p)
          case .ellipse(let c, let rx, let ry): add(c, max(rx, ry))
          case .close: break
          }
        }
      case .circle(let c, let r, _): add(c, r)
      case .ellipse(let c, let rx, let ry, _, _): add(c, max(rx, ry))
      case .line(let a, let b, _): add(a); add(b)
      case .rect(let r, _): add(P2(r.minX, r.minY)); add(P2(r.maxX, r.maxY))
      case .text: break
      case .group(let ns, _): ns.forEach(walk)
      }
    }
    nodes.forEach(walk)
    return box
  }
}
