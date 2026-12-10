import CoreGraphics
import Foundation

/// Vessels as white-line engravings on a dark ground, like the engraved plates there
/// (`engravedScene`): glass as faint light ruled with meridians, liquid in its colour hatched
/// along the body, ring hatching on the shadow side, the plates' two highlight stripes, and
/// light line for edges. Labels print as cream panels, like paper stuck on the glass.
extension CatalogArtBuilder {
  private var shine: PlateColor { PlateColor("#fffdf8") }

  /// A line `width` wide at detail size, heavier in small slots.
  private func line(_ width: Double, _ opacity: Double? = nil, _ colour: PlateColor? = nil)
    -> PlateStyle
  {
    paint(fill: .empty, stroke: colour ?? key, width: width * weight, strokeOpacity: opacity)
  }

  func engravedVessel(_ shape: VesselShape) -> [PlateNode] {
    let body = Lathe(shape.side)
    let v = view(shape, body)
    var o: [PlateNode] = shelf(body, v)
    if spec.subject == .vessel(.cup) { o += engravedSaucer(v) }
    if shape.opaque {
      o += engravedCeramic(shape, body, v)
    } else {
      o += engravedGlass(shape, body, v)
    }
    if let label = spec.label, let band = shape.label {
      o += engravedLabel(label, body, band, lift: shape.labelLift, v)
    }
    o += engravedOutline(body, v, open: shape.open)
    if let cap = shape.cap { o += engravedCap(cap, body, v) }
    return o
  }

  /// Ruled shadow on the shelf, under the base and off to the right.
  private func shelf(_ body: Lathe, _ v: PlateView) -> [PlateNode] {
    let r = (spec.subject == .vessel(.cup) ? 0.27 : body.base.x) * v.s
    let base = v.p(V3(0, 0, body.base.x)).y
    return (0..<6).map { i in
      let y = base - 1 + Double(i) * 1.9 * weight, lw = r * (1.2 - Double(i) * 0.15)
      return .line(
        P2(v.cx - lw * 0.7, y), P2(v.cx + lw * 1.1, y),
        paint(stroke: key, width: 0.4 * weight, strokeOpacity: 0.32 - Double(i) * 0.045))
    }
  }

  // MARK: Glass

  private func engravedGlass(_ shape: VesselShape, _ body: Lathe, _ v: PlateView) -> [PlateNode] {
    let sil = body.silhouette(v)
    let silClip = clip(sil)
    var o: [PlateNode] = [
      .path(
        PathData(sil, closed: true),
        paint(fill: .color(spec.glass ?? shine), fillOpacity: spec.glass == nil ? 0.08 : 0.3))
    ]
    let inner = Lathe(points: body.pts.map { P2(max(0, $0.x - shape.t), $0.y) })
    let y0 = shape.floor, y1 = shape.fill
    if let col = spec.liquid, y1 > y0 {
      let prof = inner.between(y0, y1)
      let poly =
        prof.reversed().map { v.p(V3(-$0.x, $0.y, 0)) } + v.ring(prof[0].x, y0, .pi, 0, 48)
        + prof.map { v.p(V3($0.x, $0.y, 0)) } + v.ring(inner.r(y1), y1, 0, -.pi)
      o.append(
        .path(
          PathData(poly, closed: true),
          paint(fill: .color(col.mix(paper, 0.06)), fillOpacity: lerp(0.42, 0.85, spec.opacity))))
      // Hatched along the body, closer together on the shadow side.
      let phases: [Double] =
        weight > 1.6
        ? [0.06, 0.16, 0.3, 0.5, .pi - 0.08]
        : [
          0.035, 0.08, 0.13, 0.19, 0.26, 0.34, 0.43, 0.54, 0.68, .pi - 0.04, .pi - 0.1, .pi - 0.18,
        ]
      o.append(
        .group(
          phases.map { .path(PathData(meridian(v, prof, $0)), PlateStyle()) },
          PlateStyle(
            fill: .empty, stroke: .color(col.mix(key, 0.62)), strokeWidth: 0.55 * weight,
            strokeOpacity: 0.85, clip: clip(poly))))
      o.append(
        .path(
          PathData(v.ring(inner.r(y1), y1, 0, tau), closed: true),
          paint(
            fill: .color(col.mix(paper, 0.45)), fillOpacity: 0.85, stroke: key,
            width: 0.55 * weight, strokeOpacity: 0.8)))
    }
    if let contents = spec.contents { o += self.contents(contents, inner, shape, v) }
    // The inside floor.
    o.append(.path(PathData(v.ring(inner.r(y0), y0, 0, .pi)), line(0.45, 0.5)))
    // Rings across the shoulder and heel on the shadow side.
    var rings = PathData()
    let maxR = body.maxR
    var y = 0.012
    while y < body.top.y - 0.01 {
      let r = body.r(y)
      if r < maxR * 0.985 { rings.add(v.ring(r - 0.002, y, 0.06, 0.95, 24)) }
      y += weight > 1.6 ? 0.026 : 0.016
    }
    o.append(
      .group(
        [.path(rings, PlateStyle())],
        PlateStyle(
          fill: .empty, stroke: .color(key), strokeWidth: 0.35 * weight, strokeOpacity: 0.55,
          clip: silClip)))
    // A few meridians on the glass itself.
    let side = body.between(0.01, body.top.y)
    o.append(
      .group(
        [0.03, 0.08, .pi - 0.035].map { .path(PathData(meridian(v, side, $0)), PlateStyle()) },
        PlateStyle(
          fill: .empty, stroke: .color(key), strokeWidth: 0.35 * weight, strokeOpacity: 0.5,
          clip: silClip)))
    // The plates' highlight stripes.
    let hl = body.between(0.04, body.top.y - 0.04)
    o.append(
      .path(
        PathData(bandOf(v, hl, 2.26, 2.4), closed: true),
        paint(fill: .color(shine), fillOpacity: 0.8)))
    o.append(
      .path(
        PathData(bandOf(v, hl, 2.5, 2.54), closed: true),
        paint(fill: .color(shine), fillOpacity: 0.6)))
    return o
  }

  private func engravedOutline(_ body: Lathe, _ v: PlateView, open: Bool) -> [PlateNode] {
    let lip = body.top
    var st = line(1.05)
    st.roundJoin = true
    return [
      .path(PathData(body.silhouette(v), closed: true), st),
      .path(PathData(v.ring(lip.x, lip.y, 0, tau), closed: true), line(open ? 1 : 0.8)),
    ]
  }

  // MARK: Tins, cups and bowls

  private func engravedCeramic(_ shape: VesselShape, _ body: Lathe, _ v: PlateView)
    -> [PlateNode]
  {
    let isCan = spec.subject == .vessel(.can)
    let sil = body.silhouette(v)
    let side = body.between(0.01, body.top.y)
    // Solid, so nothing shows through; ruled along the body, densest in shadow.
    var o: [PlateNode] = [
      .path(PathData(sil, closed: true), paint(fill: .color(ground))),
      .path(
        PathData(sil, closed: true),
        paint(fill: .color(isCan ? CatalogInk.silver : paper), fillOpacity: isCan ? 0.16 : 0.1)),
    ]
    let phases: [Double] =
      weight > 1.6
      ? [0.08, 0.2, 0.36, 0.56, 0.84]
      : [0.04, 0.09, 0.15, 0.22, 0.3, 0.39, 0.5, 0.62, 0.76, 0.92, 1.1]
    o.append(
      .group(
        phases.map { .path(PathData(meridian(v, side, $0)), PlateStyle()) },
        PlateStyle(
          fill: .empty, stroke: .color(key), strokeWidth: 0.4 * weight, strokeOpacity: 0.6,
          clip: clip(sil))))
    o.append(
      .path(
        PathData(bandOf(v, body.between(0.03, body.top.y - 0.02), 2.3, 2.42), closed: true),
        paint(fill: .color(shine), fillOpacity: 0.55)))
    let lip = body.top
    if isCan {
      o.append(
        .path(
          PathData(v.ring(lip.x, lip.y, 0, tau), closed: true),
          paint(fill: .color(CatalogInk.silver), fillOpacity: 0.3)))
      o.append(.path(PathData(v.ring(lip.x * 0.86, lip.y, 0, tau), closed: true), line(0.5, 0.8)))
      return o
    }
    // The inside wall, then what's in it.
    let rim = lip.x - shape.t
    o.append(
      .path(
        PathData(v.ring(rim, lip.y, 0, tau), closed: true),
        paint(fill: .color(ground), stroke: key, width: 0.4 * weight, strokeOpacity: 0.6)))
    guard let col = spec.liquid else { return o }
    if spec.contents == nil {
      // A drink's surface: coffee, with a lighter crema ring.
      let r = body.r(shape.fill) - shape.t
      o.append(
        .path(
          PathData(v.ring(r, shape.fill, 0, tau), closed: true),
          paint(fill: .color(col.mix(paper, 0.3)))))
      o.append(
        .path(
          PathData(v.ring(r * 0.78, shape.fill, 0, tau), closed: true),
          paint(fill: .color(col.mix(paper, 0.06)))))
      for k in [0.4, 0.6] {
        o.append(.path(PathData(v.ring(r * k, shape.fill, -0.4, -.pi + 0.4, 30)), line(0.35, 0.5)))
      }
      return o
    }
    o += engravedHeap(col, rim: rim, y: lip.y, v)
    return o
  }

  /// A stippled mound over a bowl's rim: salt or ground spice.
  private func engravedHeap(_ col: PlateColor, rim: Double, y: Double, _ v: PlateView)
    -> [PlateNode]
  {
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
    var stipple = PathData()
    for _ in 0..<(weight > 1.6 ? 140 : 320) {
      let x = rand.next() * 2 - 1, h = pow(rand.next(), 0.6)
      let top = rise * pow(max(0, 1 - x * x), 0.7)
      // Denser toward the right, the shadow side.
      if rand.next() > 0.45 + 0.4 * x { continue }
      stipple.addDot(P2(c.x + rx * x * 0.96, c.y + ry * 0.6 - h * (top + ry * 0.6)))
    }
    let spice = spec.contents == .spices
    var o: [PlateNode] = [
      .path(PathData(pts, closed: true), paint(fill: .color(col.mix(paper, spice ? 0 : 0.2)))),
      .path(
        stipple,
        paint(
          stroke: spice ? key : col.mix(ground, 0.5), width: 0.8 * weight, strokeOpacity: 0.7,
          roundCap: true)),
      .path(PathData(pts, closed: true), line(0.5, 0.7)),
    ]
    if spice {
      // A star anise and a cinnamon quill on top, from the garnish library.
      let s = painter()
      let top = y + rim * 0.42 + 0.01
      for p in [
        primStick(V3(-rim * 0.5, y + 0.03, 0.06), V3(rim * 0.2, y + 0.09, 0.02), 0.012, "wood"),
        primBall(BallOptions(c: V3(rim * 0.35, top, 0.05), b: 0.028, col: "anise")),
      ] {
        p.paint(v, s, &o)
      }
      defs += s.defs
    }
    return o
  }

  private func engravedSaucer(_ v: PlateView) -> [PlateNode] {
    let r = 0.27, y = -0.004
    let (outer, inner) = handleShape(v)
    var o: [PlateNode] = [
      .path(
        PathData(v.ring(r, y, 0, tau), closed: true),
        paint(fill: .color(paper), fillOpacity: 0.1, stroke: key, width: 0.9 * weight)),
      .path(PathData(v.ring(r * 0.62, y + 0.004, 0, tau), closed: true), line(0.5, 0.6)),
    ]
    // The rim's underside, ruled on the right.
    var rules = PathData()
    for k in stride(from: 0.88, to: 1.0, by: weight > 1.6 ? 0.05 : 0.025) {
      rules.add(v.ring(r * k, y + 0.002, 0.1, 1.2, 24))
    }
    o.append(.path(rules, line(0.35, 0.6)))
    // The handle, drawn before the cup so the body overlaps its root.
    o.append(.path(PathData(outer + inner, closed: true), paint(fill: .color(ground))))
    o.append(.path(PathData(outer + inner, closed: true), line(0.8)))
    return o
  }

  // MARK: Labels and caps

  /// A cream paper panel on the glass, word in black, with fine rules and its colour stripe.
  private func engravedLabel(
    _ label: CatalogArtSpec.Label, _ body: Lathe, _ band: (y0: Double, y1: Double), lift: Double,
    _ v: PlateView
  ) -> [PlateNode] {
    let (y0, y1) = band
    let inset = spec.subject == .vessel(.can) ? 0.02 : 0.16
    let panel = body.front(v, y0, y1, lift: lift, inset: inset)
    var o: [PlateNode] = [
      .path(PathData(panel, closed: true), paint(fill: .color(paper), fillOpacity: 0.92))
    ]
    if let col = label.band {
      let (b0, b1) = labelStripe(band)
      o.append(
        .path(
          PathData(body.front(v, b0, b1, lift: lift + 0.001, inset: inset), closed: true),
          paint(fill: .color(col.mix(paper, 0.3).mix(ground, 0.12)))))
    }
    // The paper's shading toward the right edge, ruled.
    var shade = PathData()
    let prof = body.between(y0, y1).map { P2($0.x + lift + 0.001, $0.y) }
    for a in stride(from: inset, to: 0.62, by: weight > 1.6 ? 0.12 : 0.06) {
      shade.add(meridian(v, prof, a))
    }
    o.append(
      .path(shade, paint(stroke: ground, width: 0.35 * weight, strokeOpacity: 0.45)))
    // Lettered like the plates' titles.
    let (at, fs) = labelWord(label, body, band, lift: lift, v, em: 0.74)
    o.append(
      .text(
        label.word, at,
        PlateStyle(
          fill: .color(ground), face: .serifItalic, fontSize: fs * 1.1, letterSpacing: fs * 0.02,
          anchor: .middle)))
    for y in [lerp(y0, y1, 0.92), lerp(y0, y1, 0.06)] {
      o.append(
        .path(
          PathData(v.ring(body.r(y) + lift + 0.001, y, 0.3, .pi - 0.3, 30)),
          paint(fill: .empty, stroke: ground, width: 0.5 * weight)))
    }
    o.append(.path(PathData(panel, closed: true), line(0.5, 0.9)))
    return o
  }

  private func engravedCap(
    _ cap: (y0: Double, y1: Double, r: Double), _ body: Lathe, _ v: PlateView
  ) -> [PlateNode] {
    guard let (profile, flatTop) = capProfile(cap, body) else { return [] }
    let (y0, y1, r) = cap
    let h = y1 - y0
    let lathe = Lathe(points: profile)
    let sil = lathe.silhouette(v)
    let col = spec.cap == .swing ? paper : spec.capColor
    var o: [PlateNode] = [
      .path(PathData(sil, closed: true), paint(fill: .color(ground))),
      .path(PathData(sil, closed: true), paint(fill: .color(col), fillOpacity: 0.7)),
    ]
    // Ruled along the cap on the shadow side.
    var rules = PathData()
    for a in weight > 1.6 ? [0.12, 0.35, 0.7] : [0.06, 0.16, 0.28, 0.42, 0.6, 0.85] {
      rules.add(meridian(v, lathe.pts, a))
    }
    o.append(
      .group(
        [.path(rules, PlateStyle())],
        PlateStyle(
          fill: .empty, stroke: .color(ground), strokeWidth: 0.45 * weight, strokeOpacity: 0.6,
          clip: clip(sil))))
    if flatTop {
      let t = lathe.top
      o.append(
        .path(
          PathData(v.ring(t.x, t.y, 0, tau), closed: true),
          paint(fill: .color(col.mix(paper, 0.4)), stroke: key, width: 0.5 * weight)))
    }
    var st = line(0.8)
    st.roundJoin = true
    o.append(.path(PathData(sil, closed: true), st))
    switch spec.cap {
    case .screw, .lid:
      // Knurling.
      var knurl = PathData()
      for k in 0..<(weight > 1.6 ? 5 : 9) {
        let a = 0.3 + Double(k) * (weight > 1.6 ? 0.6 : 0.32)
        knurl.add([
          v.p(V3(r * cos(a), y0 + h * 0.15, r * sin(a))),
          v.p(V3(r * cos(a), y1 - h * 0.12, r * sin(a))),
        ])
      }
      o.append(.path(knurl, line(0.4, 0.8)))
    case .swing:
      // The wire bail, down both sides of the neck.
      let below = y0 - 0.07
      for sx in [-1.0, 1.0] {
        o.append(
          .line(
            v.p(V3(sx * r * 1.1, y0 + h * 0.4, 0)), v.p(V3(sx * body.r(below) * 1.05, below, 0)),
            paint(stroke: key, width: 0.8 * weight)))
      }
    case .foil:
      o.append(.path(PathData(v.ring(body.r(y0) + 0.004, y0, 0, .pi)), line(0.6)))
    default: break
    }
    return o
  }
}
