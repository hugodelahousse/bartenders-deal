import CoreGraphics
import Foundation

/// The riso overprint: two or three flat spot inks in multiply, halftone grain, slight
/// misregistration and a big condensed title (`svgRiso2` in the JS).
///
/// On a dark `ground` the inks screen instead of multiplying (light inks on dark stock), the key
/// ink is lifted so it reads, and the paper knockouts (ice, highlights) become faint light.
/// `paper` stays the colour of light.
func risoScene(_ m: DrinkModel, id: String, layout: PlateLayout, ground: PlateGround = .paper)
  -> PlateScene
{
  let w = 300.0, h = 400.0
  let dark = ground.isDark
  let paper = PlateColor("#efe7d9"), printKey = m.spec.ink ?? PlateColor("#2b4c9b")
  let key = dark ? printKey.mix(PlateColor("#ffffff"), 0.45) : printKey
  /// An opacity for a knockout (ice, highlight): `onDark` when the ground is dark.
  func lightA(_ a: Double?, _ onDark: Double) -> Double? { dark ? onDark : a }
  let g = m.glass, spec = m.spec
  let card = layout == .card
  var rand = SeededRandom(seed: plateHash(spec.seedName + "r"))
  let v = PlateView(m, x: 30, y: 44, w: 240, h: 240)
  let s = Painter(.riso, id: id, ink: key, paper: paper, look: m.garnishLook, dark: dark)
  let sil = silhouette(v, g), rs = g.rAt(m.fillY)
  let grain = id + "g"
  let layers: [(Double, Double, PlateColor)] =
    m.layer.map { [(g.floorY, $0.y, m.color), ($0.y, m.fillY, $0.color)] } ?? [
      (g.floorY, m.fillY, m.color)
    ]
  let topCol = m.colorAt(m.fillY)
  let surfaceOpacity = m.opaqueFloatY == nil ? m.opacity : 1
  let viewBox: CGRect =
    switch layout {
    case .card: CGRect(x: 0, y: 0, width: w, height: h)
    case .glass(let framing): glassFrame(m, v, shadow: 2, framing: framing)
    }
  let sheet = card ? CGRect(x: 0, y: 0, width: w, height: h) : viewBox
  var defs: [PlateDef] = [
    .filter(id: grain, m.isNative ? .drinkGrain : .grain), .filter(id: id + "p", .paper),
    .dotPattern(id: id + "d1", size: 3.4, rotation: 22, radius: 1.05, color: key),
    .dotPattern(id: id + "d2", size: 3.4, rotation: 22, radius: 0.6, color: key),
  ]
  /// A multiplied, grained group: one pass of spot ink.
  func inkPass(_ nodes: [PlateNode], offset: P2? = nil) -> PlateNode {
    .group(nodes, PlateStyle(multiply: true, filter: grain, offset: offset))
  }
  // On dark stock a solid spot pass keeps garnish colour over the pale liquid and ice.
  // Screening those pigments into the highlights would wash out the relief marks.
  func garnishPass(_ nodes: [PlateNode]) -> PlateNode {
    let solid = dark && s.look != .classic && !nodes.isEmpty
    return .group(nodes, PlateStyle(multiply: !solid, filter: grain))
  }
  var o: [PlateNode] = [groundNode(ground, sheet: sheet, v, g, paper: paper)]

  if card {
    let raw = spec.name.uppercased().split(separator: " ", omittingEmptySubsequences: false).map(
      String.init)
    func vlen(_ s: String) -> Int { s.utf16.count }
    var words = raw
    if raw.count > 2 {
      var best: (Int, [String])?
      for k in 1..<raw.count {
        let p = [raw[0..<k].joined(separator: " "), raw[k...].joined(separator: " ")]
        let mx = p.map(vlen).max()!
        if best == nil || mx < best!.0 { best = (mx, p) }
      }
      words = best!.1
    }
    let maxLen = Double(words.map(vlen).max() ?? 1)
    let fs = min(74, 252 / (0.43 * maxLen))
    let lines = words.enumerated().map { i, word in
      PlateNode.text(
        word, P2(22, h - 22 - Double(words.count - 1 - i) * fs * 0.84),
        PlateStyle(fillOpacity: i > 0 ? 1 : 0.85))
    }
    o.append(
      .group(
        lines,
        PlateStyle(
          fill: .color(key), face: .condensed, fontSize: fs, letterSpacing: -1, multiply: true,
          filter: grain)))
  }
  if m.gradient != nil { defs.append(gradientDef(id, v, m, paper, 0)) }

  // Liquid ink
  var li: [PlateNode] = []
  for (k, layer) in layers.enumerated() {
    let (y0, y1, col) = layer
    let poly = liquidPoly(v, g, y0, y1)
    // A band follows the wall only. Extending to the centre draws a dash across the floor.
    let lp = m.isNative ? liquidWall(g, y0, y1) : g.innerBetween(y0, y1, inset: 0)
    let dk = m.colorAt((y0 + y1) / 2).mix(PlateColor("#000000"), 0.35)
    let pid = id + "d3" + String(k)
    let gradient = k == 0 && m.gradient != nil
    let density = k == 0 ? m.opacity : surfaceOpacity
    let coverage = gradient && m.isNative ? lerp(0.81, 1, density) : lerp(0.5, 1, density)
    defs.append(.dotPattern(id: pid, size: 3, rotation: -15, radius: 0.95, color: dk))
    li.append(
      .path(
        PathData(poly, closed: true),
        paint(
          fill: gradient ? .ref(id + "lg") : .color(col),
          fillOpacity: lightA(nil, coverage))))
    li.append(.path(PathData(bandOf(v, lp, 0, 0.62), closed: true), paint(fill: .ref(pid))))
    li.append(
      .path(
        PathData(bandOf(v, lp, 0, 0.2), closed: true), paint(fill: .color(dk), fillOpacity: 0.55)))
  }
  // Keep the liquid centered. Only the original reference print drifts right.
  let shift = P2(m.isNative ? 0 : 1.6, -1)
  if ground.isClear {
    // The liquid's own body under its grained ink, so the grain's gaps don't let what's behind
    // through: as see-through as the drink is (`groundNode`).
    if let y = m.opaqueFloatY {
      o.append(
        .path(
          PathData(liquidPoly(v, g, y, m.fillY), closed: true),
          paint(fill: .color(ground.color ?? paper), offset: shift)))
    }
    let body = layers.map { y0, y1, _ in liquidPoly(v, g, y0, y1) }
    o.append(
      .path(
        multiPath(body),
        paint(
          fill: .color(ground.color ?? paper), fillOpacity: lerp(0.5, 1, m.opacity),
          offset: shift)))
  }
  o.append(inkPass(li, offset: shift))

  // Knockouts
  let packed = m.isNative && m.crushed != nil
  var surfY = m.fillY
  if let foam = m.foam {
    surfY = foam.y1
    let fc = spec.foamColor ?? PlateColor("#f3ecd9")
    o.append(
      .group(
        [
          .path(
            PathData(liquidPoly(v, g, foam.y0, foam.y1), closed: true),
            paint(fill: .color(fc.mix(key, 0.12)))),
          .path(
            PathData(v.ring(g.rAt(surfY), surfY, 0, tau), closed: true),
            paint(fill: .color(fc.mix(paper, 0.3)))),
        ],
        PlateStyle(offset: shift)))
  } else if !packed {
    // An open drink carries the colour of the liquid through the top reflection.
    let sheen = m.isNative ? lerp(0.24, 0.42, surfaceOpacity) : 0.55
    o.append(
      .path(
        PathData(v.ring(rs, m.fillY, 0, tau), closed: true),
        paint(
          fill: .color(topCol.mix(paper, sheen)),
          fillOpacity: m.isNative ? lerp(0.40, 1, surfaceOpacity) : nil, offset: shift)))
  }
  for b in m.bubbles where b.c.y < (m.opaqueFloatY ?? m.fillY) {
    let c = v.p(b.c)
    let radius = m.isNative ? b.r * (0.42 + b.r * 20) : b.r
    o.append(
      .circle(
        c + shift, radius * v.s,
        paint(fill: .color(paper), fillOpacity: lightA(0.85, 0.5))))
  }
  if packed {
    o += packedIce(m, v, key: key, paper: paper, dark: dark)
  } else if m.crushed != nil {
    o += crushedFrost(m, v, &rand, paper: paper, dots: key, alpha: dark ? 0.4 : 1)
  }
  func shardC(_ piece: IcePiece, dome: Bool) -> [PlateNode] {
    guard case .shard(let c, let pts, let lit) = piece else { return [] }
    if !dome && c.y > m.crushed!.top { return [] }
    let sub = c.y < m.fillY
    if sub && m.opaque { return [] }
    let p = PathData(pts.map(v.p), closed: true)
    var out: [PlateNode] = [.path(p, paint(fill: .color(paper), fillOpacity: lightA(0.9, 0.35)))]
    if sub {
      out.append(.path(p, paint(fill: .color(m.colorAt(c.y)), fillOpacity: 0.3, multiply: true)))
    }
    out.append(
      .path(
        p,
        paint(
          fill: .color(key), fillOpacity: 0.04 + (1 - lit) * 0.16, stroke: key, width: 0.5,
          strokeOpacity: 0.55,
          multiply: true)))
    return out
  }
  func iceC(_ piece: IcePiece) -> [PlateNode] {
    guard case .cube(let center, let size, let rot) = piece else {
      return shardC(piece, dome: false)
    }
    if m.isNative {
      return iceCube(
        m, v, center: center, size: size, rotation: rot, key: key, paper: paper, dark: dark)
    }
    var out: [PlateNode] = []
    for f in boxFaces(c: center, size: size, rot: rot) {
      let lit = clamp(dot(f.n, lightDir), 0, 1), vis = m.opaque ? clipAbove(f.pts, m.fillY) : f.pts
      if vis.count < 3 { continue }
      let p = PathData(vis.map(v.p), closed: true)
      out.append(
        .path(
          p, paint(fill: .color(paper), fillOpacity: lightA(0.84 + lit * 0.14, 0.2 + lit * 0.2))))
      let s3 = m.opaque ? [] : clipBelow(f.pts, m.fillY)
      if s3.count > 2 {
        out.append(
          .path(
            PathData(s3.map(v.p), closed: true),
            paint(
              fill: .color(m.colorAt(center.y)), fillOpacity: lerp(0.38, 0.88, m.opacity),
              multiply: true)))
      }
      if lit < 0.6 {
        out.append(
          .path(p, paint(fill: .color(key), fillOpacity: 0.08 + (0.6 - lit) * 0.3, multiply: true)))
      }
    }
    return out
  }
  func sphC(_ sp: (c: V3, r: Double), _ i: Int) -> [PlateNode] {
    if m.isNative {
      return iceSphere(m, v, center: sp.c, radius: sp.r, key: key, paper: paper)
    }
    let c = v.p(sp.c), r = sp.r * v.s, cid = id + "sp" + String(i), wy = v.p(V3(0, m.fillY, 0)).y
    defs.append(.clip(id: cid, .circle(c, r)))
    return [
      .circle(c, r, paint(fill: .color(paper), fillOpacity: lightA(nil, 0.3))),
      .group(
        [
          .circle(c, r, paint(fill: .ref(id + "d1"), multiply: true)),
          .circle(
            P2(c.x - r * 0.2, c.y - r * 0.24), r * 0.95,
            paint(fill: .color(paper), fillOpacity: lightA(nil, 0.3))),
          .rect(
            CGRect(x: 0, y: wy, width: w, height: h),
            paint(fill: .color(m.color), fillOpacity: 0.4, multiply: true)),
        ],
        PlateStyle(clip: cid)),
    ]
  }
  o += paintInside(m, s, v, ice: iceC, sphere: sphC) { [garnishPass($0)] }
  // Only the original reference print has a rectangular reflection on the left.
  if s.look == .classic {
    let hl = g.side.filter {
      $0.y > (g.stemmed ? g.def.stemTop + 0.03 : 0.04) && $0.y < g.rimY - 0.05
    }
    o.append(
      .path(
        PathData(bandOf(v, hl, 2.25, 2.42), closed: true),
        paint(fill: .color(paper), fillOpacity: lightA(0.9, 0.45))))
  }

  // Key ink: the glass
  let glassStart = o.count
  var b: [PlateNode] = [
    .path(PathData(sil, closed: true), paint(fill: .color(key), fillOpacity: 0.12))
  ]
  if !g.handle.isEmpty {
    let loop = g.handle.map { v.p(V3($0.x, $0.y, 0)) }
    b.append(
      .path(
        PathData(loop, closed: true),
        paint(fill: .color(key), fillOpacity: 0.24, stroke: key, width: 1.1)))
  }
  let body = g.side.filter { $0.y > 0.01 }
  b.append(
    .path(PathData(bandOf(v, body, 0, 0.5, g), closed: true), paint(fill: .ref(id + "d2"))))
  b.append(
    .path(PathData(bandOf(v, body, 0, 0.22, g), closed: true), paint(fill: .ref(id + "d1"))))
  if g.def.flutes != nil || g.def.kiriko != nil {
    let orn = glassOrnament(v, g)
    for (poly, k) in orn.fills {
      b.append(
        .path(
          PathData(poly, closed: true), paint(fill: .color(key), fillOpacity: 0.14 + 0.22 * k)))
    }
    if g.def.kiriko != nil {
      b.append(
        .path(multiPath(orn.lines + orn.light), paint(fill: .empty, stroke: key, width: 0.7)))
    }
  }
  if g.stemmed {
    b.append(
      .path(
        PathData(v.ring(g.r0, 0.006, 0, tau), closed: true),
        paint(fill: .color(key), fillOpacity: 0.22)))
    b.append(
      .path(PathData(stemPoly(v, g), closed: true), paint(fill: .color(key), fillOpacity: 0.45)))
    if let k = g.def.knop {
      let kp = g.side.filter { $0.y > k.y - k.h / 2 && $0.y < k.y + k.h / 2 }
      b.append(
        .path(
          PathData(bandOf(v, kp, 0, tau / k.facets, g), closed: true),
          paint(fill: .color(key), fillOpacity: 0.5)))
    }
  } else {
    b.append(
      .path(
        PathData(
          v.ring(g.r0, 0, .pi, 0, 48) + v.ring(g.rOut(g.floorY), g.floorY, 0, .pi, 48),
          closed: true
        ),
        paint(fill: .color(key), fillOpacity: 0.25)))
  }
  b.append(
    .path(
      PathData(packed ? silhouette(v, g, backRim: false) : sil, closed: !packed),
      paint(fill: .empty, stroke: key, width: 1.1, roundJoin: true)))
  b.append(
    .path(
      PathData(v.ring(g.rimR + g.t, g.rimY, 0, packed ? .pi : tau), closed: !packed),
      paint(fill: .empty, stroke: key, width: 1)))
  if m.salt {
    b.append(
      .path(
        PathData(v.ring(g.rimR + g.t + 0.004, g.rimY - 0.02, 0, tau), closed: true),
        paint(fill: .empty, stroke: key, width: 0.045 * v.s, strokeOpacity: 0.35)))
  }
  if m.isCutTumbler {
    let cuts = tumblerCuts(v, g, key: key, paper: paper, dark: dark)
    o.append(cuts.shadow)
    b += cuts.reflections
  }
  o.append(inkPass(b))
  if m.crushed != nil && !packed {
    o += crushedDome(m, v, &rand, fill: paper, ink: key, fillOpacity: lightA(nil, 0.35)) {
      shardC($0, dome: true)
    }
  }
  if m.salt {
    var d = PathData()
    let ro = g.rimR + g.t + 0.004
    for _ in 0..<300 {
      let th = rand.next() * tau, y = g.rimY + 0.004 - pow(rand.next(), 1.4) * 0.045
      d.addDot(v.p(V3(ro * cos(th), y, ro * sin(th))))
    }
    o.append(.path(d, paint(stroke: paper, width: 1.2, roundCap: true)))
    if let spice = spec.spice {
      var d3 = PathData()
      for _ in 0..<130 {
        let th = rand.next() * tau, y = g.rimY + 0.004 - pow(rand.next(), 1.4) * 0.045
        d3.addDot(v.p(V3(ro * cos(th), y, ro * sin(th))))
      }
      o.append(.path(d3, paint(stroke: spice, width: 1.4, roundCap: true, multiply: true)))
    }
  }
  if m.gilded {
    let bottom = g.rimY - (m.isNative ? 0.008 : 0.014)
    let ro = g.rimR + g.t, gold = PlateColor("#e0a62c")
    let band =
      v.ring(ro, g.rimY, 0.01, .pi - 0.01, 64)
      + v.ring(g.rOut(bottom) + 0.0005, bottom, .pi - 0.01, 0.01, 64)
    o.append(
      .group(
        [
          .path(
            PathData(v.ring(ro, g.rimY, .pi, tau)),
            paint(fill: .empty, stroke: gold, width: 1, strokeOpacity: 0.6)),
          .path(PathData(band, closed: true), paint(fill: .color(gold))),
        ],
        PlateStyle(multiply: true, offset: P2(-0.8, 0.6))))
  }

  // Garnish inks
  o.append(garnishPass(paintPrims(m, s, v)))
  if let foam = m.foam, foam.bitters {
    for (x, z) in [(-0.09, 0.02), (0, 0.05), (0.09, 0.02)] {
      o.append(
        .ellipse(
          v.p(V3(x, surfY, z)), rx: 0.017 * v.s, ry: 0.006 * v.s, rotation: nil,
          paint(fill: .color(PlateColor("#f15060")), multiply: true)))
    }
  }
  if card {
    o.append(
      .group(
        [
          .text("Nº " + spec.number, P2(22, 30), PlateStyle()),
          .text(g.label.uppercased(), P2(w - 22, 30), PlateStyle(anchor: .end)),
          .text(
            spec.method.uppercased(), P2(w - 22, 42), PlateStyle(fillOpacity: 0.75, anchor: .end)),
        ],
        PlateStyle(
          fill: .color(key), face: .mono, fontSize: 6.6, letterSpacing: 1.3, multiply: true)))
  }
  let overlayStart = o.count
  if ground.texture && !(m.isNative && dark) {
    o.append(
      .rect(sheet, PlateStyle(opacity: dark ? 0.25 : 0.55, multiply: true, filter: id + "p")))
  }
  return PlateScene(
    viewBox: viewBox, defs: defs + s.defs, nodes: o, screen: dark, isClear: ground.isClear,
    glassStart: glassStart, overlayStart: overlayStart,
    fade: stemFade(m, v, layout: layout, frame: viewBox, color: ground.color ?? paper))
}
