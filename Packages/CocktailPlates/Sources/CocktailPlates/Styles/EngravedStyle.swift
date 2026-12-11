import CoreGraphics
import Foundation

/// The engraved spec card: fine ink linework, hatching and stipple on cream stock, an italic
/// serif title and a mono footer (`svgEngraved2` in the JS).
///
/// On a dark `ground` it prints as a white-line engraving: light ink, and glass and ice as faint
/// light instead of paper. `paper` stays the colour of light (mixes, highlights).
func engravedScene(_ m: DrinkModel, id: String, layout: PlateLayout, ground: PlateGround = .paper)
  -> PlateScene
{
  let w = 300.0, h = 400.0
  let dark = ground.isDark
  let paper = PlateColor("#f1ece1"), printInk = PlateColor("#1d1a16")
  let ink = dark ? PlateColor("#e9e2d4") : printInk
  /// An opacity for a light fill (glass, ice): `onDark` when the ground is dark.
  func lightA(_ a: Double?, _ onDark: Double) -> Double? { dark ? onDark : a }
  let g = m.glass, spec = m.spec
  let card = layout == .card
  var rand = SeededRandom(seed: plateHash(spec.seedName + "e"))
  let v = PlateView(m, x: 34, y: 50, w: 232, h: 236)
  let s = Painter(.engraved, id: id, ink: ink, paper: paper, look: m.garnishLook, dark: dark)
  let sil = silhouette(v, g), rs = g.rAt(m.fillY)
  let layers: [(Double, Double, PlateColor)] =
    m.layer.map { [(g.floorY, $0.y, m.color), ($0.y, m.fillY, $0.color)] } ?? [
      (g.floorY, m.fillY, m.color)
    ]
  let topCol = m.colorAt(m.fillY)
  let viewBox: CGRect =
    switch layout {
    case .card: CGRect(x: 0, y: 0, width: w, height: h)
    case .glass(let framing): glassFrame(m, v, shadow: 9, framing: framing)
    }
  var defs: [PlateDef] = [.clip(id: id + "s", .path(PathData(sil, closed: true)))]
  var o: [PlateNode] = []
  func path(_ pts: [P2], closed: Bool = false, _ st: PlateStyle) {
    o.append(.path(PathData(pts, closed: closed), st))
  }
  func inkLine(_ width: Double, _ opacity: Double? = nil) -> PlateStyle {
    paint(fill: .empty, stroke: ink, width: width, strokeOpacity: opacity)
  }

  o.append(
    groundNode(
      ground, sheet: card ? CGRect(x: 0, y: 0, width: w, height: h) : viewBox, v, g, paper: paper))
  if card {
    o.append(.rect(CGRect(x: 10.5, y: 10.5, width: w - 21, height: h - 21), inkLine(0.5, 0.7)))
    o.append(.rect(CGRect(x: 13.5, y: 13.5, width: w - 27, height: h - 27), inkLine(0.3, 0.5)))
    o.append(
      .group(
        [
          .text("Nº " + spec.number, P2(26, 34), PlateStyle()),
          .text(g.label.uppercased(), P2(w - 26, 34), PlateStyle(anchor: .end)),
        ],
        PlateStyle(fill: .color(ink), face: .mono, fontSize: 6.6, letterSpacing: 1.4)))
  }
  let base = v.p(V3(0, 0, g.r0))
  for i in 0..<7 {
    let y = base.y - 1.6 + Double(i) * 1.7, lw = (g.r0 * v.s) * (1.25 - Double(i) * 0.14)
    o.append(
      .line(
        P2(v.cx - lw * 0.75, y), P2(v.cx + lw * 1.1, y),
        paint(stroke: ink, width: 0.4, strokeOpacity: (0.55 - Double(i) * 0.06) * (dark ? 0.5 : 1)))
    )
  }
  path(sil, closed: true, paint(fill: .color(PlateColor("#fbf8f2")), fillOpacity: lightA(0.7, 0.1)))
  if g.stemmed {
    let foot = PlateColor("#f8f5ee")
    path(
      v.ring(g.r0, 0.006, 0, tau), closed: true,
      paint(fill: .color(foot), fillOpacity: lightA(nil, 0.16), stroke: ink, width: 0.7))
    for k in [0.55, 0.75, 0.9] {
      path(v.ring(g.r0 * k, 0.012, 0.15, .pi - 0.15), inkLine(0.35, 0.5))
    }
    path(
      stemPoly(v, g), closed: true,
      paint(fill: .color(foot), fillOpacity: lightA(nil, 0.16), stroke: ink, width: 0.8))
    path(meridian(v, g.side.filter { $0.y > 0.04 && $0.y < g.def.stemTop }, 0.4), inkLine(0.3, 0.6))
    if let k = g.def.knop {
      let kp = g.side.filter { $0.y > k.y - k.h / 2 && $0.y < k.y + k.h / 2 }
      for j in 1..<Int(k.facets / 2) {
        path(meridian(v, kp, Double(j) * tau / k.facets, g), inkLine(0.45))
      }
    }
  } else {
    var y = 0.035
    while y < g.floorY - 0.01 {
      path(v.ring(g.rOut(y) - 0.004, y, 0.05, .pi - 0.05), inkLine(0.35, 0.45))
      y += 0.035
    }
    path(v.ring(g.inner[1].x, g.floorY, 0, tau), closed: true, inkLine(0.5, 0.6))
  }
  if m.gradient != nil { defs.append(gradientDef(id, v, m, paper, 0.06)) }

  // Liquid
  for (li, layer) in layers.enumerated() {
    let (y0, y1, col) = layer
    let poly = liquidPoly(v, g, y0, y1), lp = g.innerBetween(y0, y1, inset: 0)
    let ld = m.colorAt((y0 + y1) / 2).mix(ink, 0.5)
    defs.append(.clip(id: id + "l" + String(li), .path(PathData(poly, closed: true))))
    path(
      poly, closed: true,
      paint(
        fill: m.gradient != nil ? .ref(id + "lg") : .color(col.mix(paper, 0.06)),
        fillOpacity: lightA(nil, lerp(0.5, 1, m.opacity))))
    let phases = [
      0.035, 0.08, 0.13, 0.19, 0.26, 0.34, 0.43, 0.54, 0.68, .pi - 0.04, .pi - 0.1, .pi - 0.18,
    ]
    o.append(
      .group(
        phases.map { .path(PathData(meridian(v, lp, $0)), PlateStyle()) },
        PlateStyle(fill: .empty, stroke: .color(ld), strokeWidth: 0.5, clip: id + "l" + String(li)))
    )
  }
  if let layer = m.layer {
    var st = inkLine(0.4, 0.7)
    st.dash = [1.2, 1.4]
    path(v.ring(g.rAt(layer.y), layer.y, 0.05, .pi - 0.05), st)
  }
  let rgbSum = Int(m.color.r) + Int(m.color.g) + Int(m.color.b)
  let bubbleEdge = rgbSum < 200 ? paper.mix(m.color, 0.25) : m.color.mix(ink, 0.55)
  for b in m.bubbles {
    o.append(
      .circle(
        v.p(b.c), b.r * v.s,
        paint(fill: .color(paper), fillOpacity: 0.45, stroke: bubbleEdge, width: 0.4)))
  }
  var surfY = m.fillY
  if let foam = m.foam {
    let fp = liquidPoly(v, g, foam.y0, foam.y1), fr = g.rAt(foam.y1)
    surfY = foam.y1
    let fc = spec.foamColor ?? PlateColor("#f3ecd9")
    let fSide = fc.mix(PlateColor("#a88a58"), 0.3), fTop = fc.mix(PlateColor("#c4ad80"), 0.14)
    path(fp, closed: true, paint(fill: .color(fSide), stroke: ink, width: 0.55))
    var sd = PathData()
    for _ in 0..<220 {
      let a = 0.08 + rand.next() * (.pi - 0.16), y = lerp(foam.y0, foam.y1, pow(rand.next(), 0.7))
      sd.addDot(v.p(V3(g.rAt(y) * cos(a), y, g.rAt(y) * sin(a))))
    }
    o.append(.path(sd, paint(stroke: printInk, width: 0.7, strokeOpacity: 0.5, roundCap: true)))
    path(
      v.ring(fr, surfY, 0, tau), closed: true, paint(fill: .color(fTop), stroke: ink, width: 0.6))
    var st = PathData()
    for _ in 0..<320 {
      let a = rand.next() * tau, rr = rand.next().squareRoot() * fr * 0.95
      st.addDot(v.p(V3(rr * cos(a), surfY, rr * sin(a))))
    }
    o.append(.path(st, paint(stroke: printInk, width: 0.75, strokeOpacity: 0.42, roundCap: true)))
    var bb = PathData()
    for _ in 0..<34 {
      let a = 0.15 + rand.next() * (.pi - 0.3), rr = fr * (0.8 + 0.17 * rand.next())
      let q = v.p(V3(rr * cos(a), surfY, rr * sin(a))), r = 0.5 + rand.next() * 1.1
      bb.addEllipse(q, r, r * 0.7)
    }
    o.append(
      .path(
        bb,
        paint(fill: .color(paper), fillOpacity: 0.6, stroke: ink, width: 0.3, strokeOpacity: 0.7)))
  } else {
    let ll = topCol.mix(paper, 0.45), ld = topCol.mix(ink, 0.5)
    path(
      v.ring(rs, m.fillY, 0, tau), closed: true, paint(fill: .color(ll), stroke: ink, width: 0.55))
    for k in [0.55, 0.7, 0.85] {
      path(
        v.ring(rs * k, m.fillY, -0.35, -.pi + 0.35, 40),
        paint(fill: .empty, stroke: ld, width: 0.35, strokeOpacity: 0.6))
    }
  }
  if m.crushed != nil {
    o += crushedFrost(m, v, &rand, paper: PlateColor("#f7f7f3"), dots: ink, alpha: dark ? 0.4 : 1)
  }
  func shardE(_ piece: IcePiece, dome: Bool) -> [PlateNode] {
    guard case .shard(let c, let pts, let lit) = piece else { return [] }
    if !dome && c.y > m.crushed!.top { return [] }
    let sub = c.y < m.fillY
    if sub && m.opaque { return [] }
    let p = pts.map(v.p)
    let f = PlateColor("#fdfcf9").mix(PlateColor("#cfd9da"), 0.15 + (1 - lit) * 0.5)
    var out: [PlateNode] = [
      .path(
        PathData(p, closed: true),
        paint(
          fill: .color(sub ? f.mix(m.colorAt(c.y), lerp(0.3, 0.6, m.opacity)) : f),
          fillOpacity: lightA(nil, 0.35), stroke: ink, width: 0.4, strokeOpacity: 0.75,
          roundJoin: true))
    ]
    if lit > 0.6 { out.append(.line(p[0], p[1], paint(stroke: PlateColor("#ffffff"), width: 0.7))) }
    return out
  }

  // Ice, spheres and garnish inside the bowl, back to front.
  func iceE(_ piece: IcePiece) -> [PlateNode] {
    guard case .cube(let center, let size, let rot) = piece else {
      return shardE(piece, dome: false)
    }
    var out: [PlateNode] = []
    for f in boxFaces(c: center, size: size, rot: rot) {
      let p = f.pts.map(v.p), lit = clamp(dot(f.n, lightDir), 0, 1)
      let iceFill = PlateColor("#fdfcf9").mix(PlateColor("#d9e1e1"), 0.25 + (1 - lit) * 0.5)
      if m.opaque {
        let a3 = clipAbove(f.pts, m.fillY)
        if a3.count > 2 {
          out.append(
            .path(
              PathData(a3.map(v.p), closed: true),
              paint(
                fill: .color(iceFill), fillOpacity: lightA(nil, 0.35), stroke: ink, width: 0.8,
                roundJoin: true)))
        }
        continue
      }
      out.append(
        .path(
          PathData(p, closed: true), paint(fill: .color(iceFill), fillOpacity: lightA(0.94, 0.3))))
      let c = f.pts.reduce(V3.zero, +) / 4
      out.append(
        .path(
          PathData(f.pts.map { v.p(lerp3(c, $0, 0.86)) }, closed: true),
          paint(fill: .empty, stroke: ink, width: 0.3, strokeOpacity: 0.55)))
      if lit < 0.55 {
        let a = f.pts[0], b = f.pts[1], cc = f.pts[2], d = f.pts[3]
        var u = 0.15
        while u < 0.9 {
          out.append(
            .line(
              v.p(lerp3(a, d, u)), v.p(lerp3(b, cc, u)),
              paint(stroke: ink, width: 0.3, strokeOpacity: 0.5)))
          u += lit < 0.3 ? 0.14 : 0.22
        }
      }
      out.append(
        .path(
          PathData(p, closed: true), paint(fill: .empty, stroke: ink, width: 0.8, roundJoin: true)))
      let s3 = clipBelow(f.pts, m.fillY)
      if s3.count > 2 {
        out.append(
          .path(
            PathData(s3.map(v.p), closed: true),
            paint(fill: .color(m.colorAt(center.y)), fillOpacity: lerp(0.42, 0.9, m.opacity))))
      }
      var wl: [V3] = []
      for i in 0..<4 {
        let a = f.pts[i], b = f.pts[(i + 1) % 4]
        if (a.y - m.fillY) * (b.y - m.fillY) < 0 {
          wl.append(lerp3(a, b, (m.fillY - a.y) / (b.y - a.y)))
        }
      }
      if wl.count == 2 { out.append(.line(v.p(wl[0]), v.p(wl[1]), paint(stroke: ink, width: 0.6))) }
    }
    return out
  }
  func sphE(_ sp: (c: V3, r: Double), _ i: Int) -> [PlateNode] {
    let c = v.p(sp.c), r = sp.r * v.s, cid = id + "sp" + String(i), wy = v.p(V3(0, m.fillY, 0)).y
    defs.append(.clip(id: cid, .circle(c, r)))
    var out: [PlateNode] = [
      .circle(c, r, paint(fill: .color(PlateColor("#f7f7f2")), fillOpacity: lightA(0.94, 0.3)))
    ]
    var inner: [PlateNode] = [
      .rect(
        CGRect(x: 0, y: wy, width: w, height: h), paint(fill: .color(m.color), fillOpacity: 0.42))
    ]
    for k in 0..<9 {
      inner.append(
        .circle(
          P2(c.x - 0.32 * r, c.y - 0.38 * r), r * (1.04 + Double(k) * 0.06),
          paint(fill: .empty, stroke: ink, width: 0.3, strokeOpacity: 0.55)))
    }
    out.append(.group(inner, PlateStyle(clip: cid)))
    let dy = m.fillY - sp.c.y
    if abs(dy) < sp.r {
      out.append(
        .path(
          PathData(v.ring((sp.r * sp.r - dy * dy).squareRoot(), m.fillY, 0, .pi)), inkLine(0.55)))
    }
    out.append(.circle(c, r, paint(fill: .empty, stroke: ink, width: 0.8)))
    out.append(
      .ellipse(
        P2(c.x - r * 0.4, c.y - r * 0.45), rx: r * 0.16, ry: r * 0.08, rotation: -35,
        paint(fill: .color(PlateColor("#ffffff")))))
    return out
  }
  o += paintInside(m, s, v, ice: iceE, sphere: sphE)
  path(v.ring(g.rAt(surfY), surfY, 0.02, .pi - 0.02), inkLine(0.6))

  // Glass
  let glassStart = o.count
  let orn = glassOrnament(v, g)
  o.append(.path(multiPath(orn.lines), inkLine(0.5, 0.8)))
  o.append(.path(multiPath(orn.light), inkLine(0.32, 0.55)))
  let wallR = g.inner.filter { $0.x > (g.stemmed ? 0 : g.inner[1].x + 0.005) }
  path(
    wallR.reversed().map { v.p(V3(-$0.x, $0.y, 0)) }
      + (g.stemmed ? [] : v.ring(g.inner[1].x, g.floorY, .pi, 0, 40))
      + wallR.map { v.p(V3($0.x, $0.y, 0)) },
    inkLine(0.5, 0.55))
  let sideAbove = g.side.filter { $0.y > 0.02 }
  o.append(
    .group(
      [0.03, 0.07, .pi - 0.035].map {
        .path(PathData(meridian(v, sideAbove, $0, g)), PlateStyle())
      },
      PlateStyle(
        fill: .empty, stroke: .color(ink), strokeWidth: 0.35, strokeOpacity: 0.5, clip: id + "s")))
  let hl = g.side.filter {
    $0.y > (g.stemmed ? g.def.stemTop + 0.03 : 0.04) && $0.y < g.rimY - 0.04
  }
  let shine = PlateColor("#fffdf8")
  path(bandOf(v, hl, 2.28, 2.4), closed: true, paint(fill: .color(shine), fillOpacity: 0.8))
  path(bandOf(v, hl, 2.5, 2.53), closed: true, paint(fill: .color(shine), fillOpacity: 0.7))
  path(sil, closed: true, paint(fill: .empty, stroke: ink, width: 1.05, roundJoin: true))
  func rimArcs(_ a0: Double, _ a1: Double) {
    path(v.ring(g.rimR + g.t, g.rimY, a0, a1), inkLine(0.8))
    path(v.ring(g.rimR, g.rimY, a0, a1), inkLine(0.5))
  }
  if m.gilded {
    let ro = g.rimR + g.t
    let band =
      v.ring(ro, g.rimY, 0.01, .pi - 0.01, 64)
      + v.ring(g.rOut(g.rimY - 0.014) + 0.0005, g.rimY - 0.014, .pi - 0.01, 0.01, 64)
    path(
      v.ring(ro, g.rimY, .pi, tau),
      paint(fill: .empty, stroke: PlateColor("#b8923f"), width: 1.1, strokeOpacity: 0.55))
    path(
      band, closed: true,
      paint(fill: .color(PlateColor("#c9a14a")), stroke: PlateColor("#7d5f22"), width: 0.35))
    path(
      v.ring(ro, g.rimY - 0.005, 1.75, 2.75, 30),
      paint(fill: .empty, stroke: PlateColor("#f6e7b4"), width: 0.7, roundCap: true))
  }
  rimArcs(0, tau)
  if m.crushed != nil {
    o += crushedDome(
      m, v, &rand, fill: PlateColor("#f8f8f4"), ink: ink, fillOpacity: lightA(nil, 0.35)
    ) {
      shardE($0, dome: true)
    }
    rimArcs(0.03, .pi - 0.03)
  }
  if m.salt {
    var d1 = PathData(), d2 = PathData()
    let ro = g.rimR + g.t + 0.003
    for _ in 0..<420 {
      let th = rand.next() * tau, y = g.rimY + 0.004 - pow(rand.next(), 1.6) * 0.05
      let q = v.p(V3(ro * cos(th), y, ro * sin(th)))
      if sin(th) > -0.1 { d1.addDot(q) } else { d2.addDot(q) }
    }
    o.append(.path(d2, paint(stroke: ink, width: 0.9, strokeOpacity: 0.3, roundCap: true)))
    o.append(.path(d1, paint(stroke: ink, width: 1.05, strokeOpacity: 0.8, roundCap: true)))
    if let spice = m.spec.spice {
      var d3 = PathData()
      for _ in 0..<160 {
        let th = rand.next() * tau, y = g.rimY + 0.004 - pow(rand.next(), 1.6) * 0.05
        if sin(th) < -0.1 { continue }
        d3.addDot(v.p(V3(ro * cos(th), y, ro * sin(th))))
      }
      o.append(.path(d3, paint(stroke: spice, width: 1.3, roundCap: true)))
    }
  }
  o += paintPrims(m, s, v)
  if s.look == .classic && spec.garnish.contains(where: \.isWheel) { rimArcs(0, 0.9) }
  if let foam = m.foam, foam.bitters {
    for (x, z) in [(-0.09, 0.02), (0, 0.05), (0.09, 0.02)] {
      o.append(
        .ellipse(
          v.p(V3(x, surfY, z)), rx: 0.017 * v.s, ry: 0.006 * v.s, rotation: nil,
          paint(fill: .color(PlateColor("#7a1d14")))))
    }
  }
  if card {
    o.append(.line(P2(26, 312.5), P2(w - 26, 312.5), paint(stroke: ink, width: 0.4)))
    o.append(
      .text(
        spec.name, P2(w / 2, 343),
        PlateStyle(fill: .color(ink), face: .serifItalic, fontSize: 27, anchor: .middle)))
    o.append(
      .text(
        spec.notes.uppercased(), P2(w / 2, 362),
        PlateStyle(
          fill: .color(ink), fillOpacity: 0.8, face: .mono, fontSize: 6, letterSpacing: 1.3,
          anchor: .middle)))
    o.append(
      .circle(P2(w / 2 - 30, 377), 3.2, paint(fill: .color(m.color), stroke: ink, width: 0.4)))
    o.append(
      .text(
        m.color.hex.uppercased(), P2(w / 2 - 23, 379.2),
        PlateStyle(fill: .color(ink), fillOpacity: 0.7, face: .mono, fontSize: 6, letterSpacing: 1))
    )
  }
  return PlateScene(
    viewBox: viewBox, defs: defs + s.defs, nodes: o, isClear: ground.isClear,
    glassStart: glassStart, overlayStart: o.count,
    fade: stemFade(m, v, layout: layout, frame: viewBox, color: ground.color ?? paper))
}
