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
  let native = m.isNative, packed = native && m.crushed != nil
  var rand = SeededRandom(seed: plateHash(spec.seedName + "e"))
  let inset = card && native ? 40.0 : 50.0
  let v = PlateView(m, x: 34, y: inset, w: 232, h: 286 - inset)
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
    if !native {
      o.append(
        .group(
          [
            .text("Nº " + spec.number, P2(26, 34), PlateStyle()),
            .text(g.label.uppercased(), P2(w - 26, 34), PlateStyle(anchor: .end)),
          ],
          PlateStyle(fill: .color(ink), face: .mono, fontSize: 6.6, letterSpacing: 1.4)))
    }
  }
  let base = v.p(V3(0, 0, g.r0))
  if native {
    // The bar top: a few fine lines under the glass, centred on it and shortening and fading
    // as they recede, like its reflection in polished wood.
    var y = base.y + 1.1
    for i in 0..<5 {
      let lw = (g.r0 * v.s) * (1.12 - Double(i) * 0.17)
      o.append(
        .line(
          P2(v.cx - lw, y), P2(v.cx + lw, y),
          paint(
            stroke: ink, width: 0.35, strokeOpacity: (0.5 - Double(i) * 0.08) * (dark ? 0.55 : 1))))
      y += 1.3 + Double(i) * 0.35
    }
  } else {
    for i in 0..<7 {
      let y = base.y - 1.6 + Double(i) * 1.7, lw = (g.r0 * v.s) * (1.25 - Double(i) * 0.14)
      o.append(
        .line(
          P2(v.cx - lw * 0.75, y), P2(v.cx + lw * 1.1, y),
          paint(
            stroke: ink, width: 0.4, strokeOpacity: (0.55 - Double(i) * 0.06) * (dark ? 0.5 : 1))))
    }
  }
  /// The stemmed glasses' foot as clear glass, its stem flaring into it (not the reference's).
  let glassFoot = native && g.stemmed
  // The glass's light. A stemmed glass's is the bowl and stem flaring into the foot, with the
  // foot's disc: one path (both wound the same way), so where they overlap isn't lit twice.
  let glassLight = paint(fill: .color(PlateColor("#fbf8f2")), fillOpacity: lightA(0.7, 0.1))
  if glassFoot {
    var d = PathData()
    let edge = stemEdge(g).reversed() + g.side.filter { $0.y > stemFlareTop }
    d.add(
      edge.map { v.p(V3($0.x, $0.y, 0)) } + v.ring(g.rimR + g.t, g.rimY, 0, -.pi)
        + edge.reversed().map { v.p(V3(-$0.x, $0.y, 0)) }, closed: true)
    d.add(v.ring(g.r0, 0.006, tau, 0), closed: true)
    o.append(.path(d, glassLight))
  } else {
    path(sil, closed: true, glassLight)
  }
  if !g.handle.isEmpty {
    let loop = g.handle.map { v.p(V3($0.x, $0.y, 0)) }
    path(
      loop, closed: true,
      paint(
        fill: .color(paper), fillOpacity: lightA(0.77, 0.11),
        stroke: ink, width: 0.93, roundJoin: true))
    let half = loop.count / 2
    for t in [0.19, 0.74, 0.87] {
      let edge = (1..<(half - 1)).map { i in loop[i] * (1 - t) + loop[loop.count - i - 1] * t }
      path(edge, inkLine(0.34, 0.62))
    }
  }
  if glassFoot {
    // The foot is a thin disc of clear glass: faint light over it and a lit lip along the
    // front, where the glass is seen edge on. Its edges are drawn with the glass's outline.
    let foot = PlateColor("#f8f5ee")
    path(
      v.ring(g.r0, 0.006, 0, .pi) + v.ring(g.r0, 0, .pi, 0), closed: true,
      paint(fill: .color(foot), fillOpacity: lightA(nil, 0.38)))
    // Turned rings on the foot's upper face, behind the stem.
    for k in [0.55, 0.75, 0.9] {
      path(v.ring(g.r0 * k, 0.012, 0.15, .pi - 0.15), inkLine(0.3, 0.45))
    }
    // The solid stem, a little brighter, fading out down its flare in fine bands.
    let stemLight = lightA(nil, 0.16)
    let stem = g.side.filter { $0.y >= stemFlareTop && $0.x < 0.06 && $0.y < g.floorY }
    path(
      stem.map { v.p(V3($0.x, $0.y, 0)) } + stem.reversed().map { v.p(V3(-$0.x, $0.y, 0)) },
      closed: true, paint(fill: .color(foot), fillOpacity: stemLight))
    let flare = stemEdge(g)
    let flareEnd = flare[flare.count / 2].y, bands = 8
    for k in 0..<bands {
      let y0 = lerp(stemFlareTop, flareEnd, Double(k) / Double(bands))
      let y1 = lerp(stemFlareTop, flareEnd, Double(k + 1) / Double(bands))
      let edge = [P2(flareX(flare, y0), y0), P2(flareX(flare, y1), y1)]
      let fade = 1 - (Double(k) + 0.5) / Double(bands)
      path(
        edge.map { v.p(V3($0.x, $0.y, 0)) } + edge.reversed().map { v.p(V3(-$0.x, $0.y, 0)) },
        closed: true,
        paint(fill: .color(foot), fillOpacity: stemLight.map { $0 * fade } ?? fade))
    }
  } else if g.stemmed {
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
  }
  if g.stemmed {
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
    let poly = liquidPoly(v, g, y0, y1)
    let lp = native ? liquidWall(g, y0, y1) : g.innerBetween(y0, y1, inset: 0)
    let gradient = m.gradient != nil && (!native || li == 0)
    let density = native && li > 0 && m.opaqueFloatY != nil ? 1 : m.opacity
    let coverage = lerp(native && gradient ? 0.81 : 0.5, 1, density)
    defs.append(.clip(id: id + "l" + String(li), .path(PathData(poly, closed: true))))
    path(
      poly, closed: true,
      paint(
        fill: gradient ? .ref(id + "lg") : .color(col.mix(paper, 0.06)),
        fillOpacity: lightA(nil, coverage)))
    if native {
      o.append(engravedShading(v, g, lp, ink: ink, clip: id + "l" + String(li), dark: dark))
      continue
    }
    let ld = m.colorAt((y0 + y1) / 2).mix(ink, 0.5)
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
  for b in m.bubbles where !native || b.c.y < (m.opaqueFloatY ?? m.fillY) {
    o.append(
      .circle(
        v.p(b.c), b.r * v.s * (native ? 0.46 + b.r * 18 : 1),
        paint(
          fill: .color(paper), fillOpacity: native ? 0.26 : 0.45, stroke: bubbleEdge,
          width: native ? 0.32 : 0.4)))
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
  } else if !packed {
    let sheen = native ? lerp(0.2, 0.38, m.opaqueFloatY == nil ? m.opacity : 1) : 0.45
    let ll = topCol.mix(paper, sheen), ld = topCol.mix(ink, 0.5)
    path(
      v.ring(rs, m.fillY, 0, tau), closed: true,
      paint(
        fill: .color(ll),
        fillOpacity: native && dark && m.opaqueFloatY == nil ? lerp(0.55, 1, m.opacity) : nil,
        stroke: ink, width: 0.55))
    for k in [0.55, 0.7, 0.85] {
      path(
        v.ring(rs * k, m.fillY, -0.35, -.pi + 0.35, 40),
        paint(fill: .empty, stroke: ld, width: 0.35, strokeOpacity: 0.6))
    }
  }
  if packed {
    o += packedIce(m, v, key: ink, paper: paper, dark: dark, engraved: true)
  } else if m.crushed != nil {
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
    if native {
      return iceCube(
        m, v, center: center, size: size, rotation: rot, key: ink, paper: paper, dark: dark,
        engraved: true)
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
    if native { return iceSphere(m, v, center: sp.c, radius: sp.r, key: ink, paper: paper) }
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
  if !packed { path(v.ring(g.rAt(surfY), surfY, 0.02, .pi - 0.02), inkLine(0.6)) }

  // Glass
  let glassStart = o.count
  if m.isCutTumbler {
    let cuts = tumblerCuts(v, g, key: ink, paper: paper, dark: dark, engraved: true)
    o.append(cuts.shadow)
    o += cuts.reflections
  }
  let orn = glassOrnament(v, g)
  o.append(.path(multiPath(orn.lines), inkLine(0.5, 0.8)))
  o.append(.path(multiPath(orn.light), inkLine(0.32, 0.55)))
  let wallR =
    native && !g.stemmed
    ? liquidWall(g, g.floorY, g.rimY)
    : g.inner.filter { $0.x > (g.stemmed ? 0 : g.inner[1].x + 0.005) }
  path(
    wallR.reversed().map { v.p(V3(-$0.x, $0.y, 0)) }
      + (g.stemmed ? [] : v.ring(g.inner[1].x, g.floorY, .pi, 0, 40))
      + wallR.map { v.p(V3($0.x, $0.y, 0)) },
    inkLine(0.5, 0.55))
  let sideAbove = g.side.filter { $0.y > (glassFoot ? stemFlareTop : 0.02) }
  o.append(
    .group(
      [0.03, 0.07, .pi - 0.035].map {
        .path(PathData(meridian(v, sideAbove, $0, g)), PlateStyle())
      },
      PlateStyle(
        fill: .empty, stroke: .color(ink), strokeWidth: 0.35, strokeOpacity: 0.5, clip: id + "s")))
  if native {
    // Fine reflected lines follow the wall, leaving the centre open.
    let wall = g.side.filter { $0.y > (g.stemmed ? g.floorY : 0.04) && $0.y < g.rimY - 0.012 }
    for (angle, width) in [(2.66, 0.58), (2.72, 0.36), (0.33, 0.34)] {
      path(meridian(v, wall, angle), inkLine(width, dark ? 0.48 : 0.34))
    }
  } else {
    let hl = g.side.filter {
      $0.y > (g.stemmed ? g.def.stemTop + 0.03 : 0.04) && $0.y < g.rimY - 0.04
    }
    let shine = PlateColor("#fffdf8")
    path(bandOf(v, hl, 2.28, 2.4), closed: true, paint(fill: .color(shine), fillOpacity: 0.8))
    path(bandOf(v, hl, 2.5, 2.53), closed: true, paint(fill: .color(shine), fillOpacity: 0.7))
  }
  if glassFoot {
    // The foot's edges: a hairline for its top (finer behind) and the lip in front.
    path(v.ring(g.r0, 0.006, .pi, tau), inkLine(dark ? 0.4 : 0.5, dark ? 0.55 : 0.8))
    path(v.ring(g.r0, 0.006, 0, .pi), inkLine(dark ? 0.6 : 0.75, dark ? 0.9 : 1))
    path(v.ring(g.r0, 0, 0.04, .pi - 0.04), inkLine(dark ? 0.35 : 0.6, dark ? 0.55 : 0.9))
    // The stem's sides flare into the foot and thin out along its face, rather than meeting
    // it at a corner.
    for side in [1.0, -1] {
      let edge = stemEdge(g).map { v.p(V3(side * $0.x, $0.y, 0)) }
      let n = edge.count
      for (i, run) in [(0, n / 3 + 1), (n / 3, 2 * n / 3 + 1), (2 * n / 3, n)].enumerated() {
        path(Array(edge[run.0..<run.1]), inkLine(0.8 - Double(i) * 0.2, 1 - Double(i) * 0.3))
      }
    }
    // The bowl and stem down to the flare.
    let side = g.side.filter { $0.y >= stemFlareTop }
    path(
      side.map { v.p(V3($0.x, $0.y, 0)) }
        + (packed ? [] : v.ring(g.rimR + g.t, g.rimY, 0, -.pi))
        + side.reversed().map { v.p(V3(-$0.x, $0.y, 0)) },
      paint(fill: .empty, stroke: ink, width: 1.05, roundJoin: true))
  } else {
    path(
      packed ? silhouette(v, g, backRim: false) : sil, closed: !packed,
      paint(fill: .empty, stroke: ink, width: 1.05, roundJoin: true))
  }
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
  rimArcs(0, packed ? .pi : tau)
  if m.crushed != nil && !packed {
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
    // Keep long recipe names and ingredient lists within the rule on both SVG and bitmap cards.
    func label(
      _ text: String, y: Double, face: TextFace, size: Double, spacing: Double = 0,
      opacity: Double? = nil
    ) {
      let width = native ? PlateFonts.width(text, face: face, size: size, spacing: spacing) : 0
      let scale = min(1, (w - 52) / max(1, width))
      o.append(
        .text(
          text, P2(w / 2, y),
          PlateStyle(
            fill: .color(ink), fillOpacity: opacity, face: face, fontSize: size * scale,
            letterSpacing: spacing > 0 ? spacing * scale : nil, anchor: .middle)))
    }
    label(spec.name, y: 343, face: .serifItalic, size: 27)
    label(spec.notes.uppercased(), y: 362, face: .mono, size: 6, spacing: 1.3, opacity: 0.8)
    if !native {
      // Preserve the colour legend only in the original JS reference layout.
      o.append(
        .circle(P2(w / 2 - 30, 377), 3.2, paint(fill: .color(m.color), stroke: ink, width: 0.4)))
      o.append(
        .text(
          m.color.hex.uppercased(), P2(w / 2 - 23, 379.2),
          PlateStyle(
            fill: .color(ink), fillOpacity: 0.7, face: .mono, fontSize: 6, letterSpacing: 1))
      )
    }
  }
  return PlateScene(
    viewBox: viewBox, defs: defs + s.defs, nodes: o, isClear: ground.isClear,
    glassStart: glassStart, overlayStart: o.count,
    fade: stemFade(m, v, layout: layout, frame: viewBox, color: ground.color ?? paper))
}

/// Parallel cuts wrap around the bowl. The lower edge and the right shoulder
/// carry the deepest tone. The clip keeps the strokes out of the glass wall.
private func engravedShading(
  _ v: PlateView, _ g: GlassGeometry, _ wall: [P2], ink: PlateColor, clip: String, dark: Bool
) -> PlateNode {
  var vertical = PathData(), cross = PathData()
  for angle in [0.12, 0.20, 0.275, 0.345, 0.413, 0.48, 0.545, 0.61, 2.85, 2.94, 3.03] {
    vertical.add(meridian(v, wall, angle))
  }
  if let floor = wall.first?.y, let top = wall.last?.y {
    let spacing = 1.95 / v.s
    var y = floor + spacing
    while y < top {
      let depth = (y - floor) / (top - floor)
      let sweep = 0.48 + 0.85 * pow(1 - depth, 3) + 0.21 * pow(depth, 6)
      let r = g.rAt(y)
      let end = min(top, y + r * 0.39 * sweep)
      let points = (0...10).map { i -> P2 in
        let t = Double(i) / 10, a = t * sweep, h = lerp(y, end, t)
        let radius = lerp(r, g.rAt(end), t)
        return v.p(V3(radius * cos(a), h, radius * sin(a)))
      }
      cross.add(points)
      y += spacing
    }
  }
  // Wrap the lower hatch around the curvature of the foot of the drink.
  // The spacing tightens at the floor, where the glass refracts most strongly.
  if let low = wall.first?.y, let high = wall.last?.y {
    let reach = min((high - low) * 0.38, 0.105)
    let n = max(1, Int(reach * v.s / 1.75))
    for i in 0..<n {
      let u = Double(i + 1) / Double(n + 1)
      let y = low + reach * pow(u, 1.4)
      cross.add(v.ring(g.rAt(y), y, 0.04, .pi - 0.18 - 2.3 * sqrt(u), 36))
    }
  }
  return .group(
    [
      .path(
        vertical, paint(fill: .empty, stroke: ink, width: 0.39, strokeOpacity: dark ? 0.56 : 0.45)),
      .path(
        cross,
        paint(
          fill: .empty, stroke: ink, width: 0.43, strokeOpacity: dark ? 0.58 : 0.46, roundCap: true)
      ),
    ], PlateStyle(clip: clip))
}

/// Where a stemmed glass's outline hands over to the flare into its foot (`stemEdge`).
private let stemFlareTop = 0.078

/// A stem's side from where it starts to flare, curving out into the foot's upper face: the
/// profile, rounded so the flare has no corner, ending a little way out on the foot.
private func stemEdge(_ g: GlassGeometry) -> [P2] {
  var pts = Array(g.side.filter { $0.y >= 0.029 && $0.y <= stemFlareTop + 1e-9 }.reversed())
  for _ in 0..<3 {
    var out = [pts[0]]
    for i in 0..<(pts.count - 1) {
      out.append(pts[i] * 0.75 + pts[i + 1] * 0.25)
      out.append(pts[i] * 0.25 + pts[i + 1] * 0.75)
    }
    out.append(pts[pts.count - 1])
    pts = out
  }
  return pts
}

/// The x of a flare (`stemEdge`, running down) at height y.
private func flareX(_ flare: [P2], _ y: Double) -> Double {
  for i in 1..<flare.count where flare[i].y <= y {
    let a = flare[i - 1], b = flare[i]
    return lerp(a.x, b.x, (a.y - y) / max(1e-9, a.y - b.y))
  }
  return flare[flare.count - 1].x
}
