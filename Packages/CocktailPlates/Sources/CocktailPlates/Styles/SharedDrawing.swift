import CoreGraphics
import Foundation

// Projection helpers and the parts both styles draw the same way.

/// A path's style for the common case of one fill and/or one stroke.
func paint(
  fill: Paint? = nil, fillOpacity: Double? = nil, stroke: PlateColor? = nil, width: Double? = nil,
  strokeOpacity: Double? = nil, roundJoin: Bool = false, roundCap: Bool = false,
  multiply: Bool = false, offset: P2? = nil
) -> PlateStyle {
  PlateStyle(
    fill: fill, fillOpacity: fillOpacity, stroke: stroke.map(Paint.color), strokeWidth: width,
    strokeOpacity: strokeOpacity, roundJoin: roundJoin, roundCap: roundCap, multiply: multiply,
    offset: offset)
}

func meridian(_ v: PlateView, _ prof: [P2], _ th: Double, _ glass: GlassGeometry? = nil) -> [P2] {
  let c = cos(th), s = sin(th)
  return prof.map { p in
    let rr = glass?.modR(p.x, p.y, th) ?? p.x
    return v.p(V3(rr * c, p.y, rr * s))
  }
}

func bandOf(_ v: PlateView, _ prof: [P2], _ a: Double, _ b: Double, _ glass: GlassGeometry? = nil)
  -> [P2]
{
  meridian(v, prof, a, glass) + meridian(v, prof, b, glass).reversed()
}

func silhouette(_ v: PlateView, _ g: GlassGeometry, backRim: Bool = true) -> [P2] {
  g.side.reversed().map { v.p(V3(-$0.x, $0.y, 0)) } + v.ring(g.r0, 0, .pi, 0)
    + g.side.map { v.p(V3($0.x, $0.y, 0)) } + (backRim ? v.ring(g.rimR + g.t, g.rimY, 0, -.pi) : [])
}

/// A plate's first node: the ground, or on a clear ground (`PlateGround.isClear`) the glass's
/// back wall instead.
///
/// A drink on a clear ground is a stack of see-through layers, drawn back to front, each with its
/// own opacity, so a drink behind it shows through dimmed rather than cut out:
/// 1. the glass's back wall: its silhouette in the ground's colour (`backWall`), and a tumbler's
///    or highball's heavy base a little more (`heavyBase`);
/// 2. the liquid behind the ice, more opaque the more opaque the drink (riso gives it a body in
///    the ground's colour under its grained ink, so the grain's gaps don't let the back through);
/// 3. the ice (its faces' light fills);
/// 4. the liquid in front of the ice (the tint over the faces below the surface);
/// 5. the glass's front wall (the style's glass ink).
/// Outside the glass (garnish, a rim, stipple at the edge) only the ink covers anything.
func groundNode(
  _ ground: PlateGround, sheet: CGRect, _ v: PlateView, _ g: GlassGeometry, paper: PlateColor
) -> PlateNode {
  let color = ground.color ?? paper
  guard ground.isClear else { return .rect(sheet, paint(fill: .color(color))) }
  var wall: [PlateNode] = [
    .path(PathData(silhouette(v, g), closed: true), PlateStyle(fillOpacity: backWall))
  ]
  if !g.stemmed {
    // The solid glass under the floor, between the foot's front arc and the floor's.
    let base = v.ring(g.r0, 0, .pi, 0) + v.ring(g.rOut(g.floorY), g.floorY, 0, .pi)
    wall.append(.path(PathData(base, closed: true), PlateStyle(fillOpacity: heavyBase)))
  }
  return .group(wall, PlateStyle(fill: .color(color)))
}

/// How much of what's behind it the glass's back wall hides, on a clear ground. With the
/// liquid and front wall over it, a drink behind shows at about half through the empty part of
/// the glass and a quarter through a clear liquid; an opaque one hides it.
let backWall = 0.45
/// How much more a tumbler's or highball's thick base hides, over the back wall.
let heavyBase = 0.4

func liquidWall(_ g: GlassGeometry, _ y0: Double, _ y1: Double) -> [P2] {
  var pr = g.innerBetween(y0, y1, inset: 0).filter { $0.x > 0 }
  // A flat floor is a run of points at one height. Start from its outer edge, so the bottom is
  // the floor's front arc rather than a straight line across the glass. (The JS original used
  // the innermost point; ReferenceRenderer patches it the same way.)
  if let edge = pr.lastIndex(where: { $0.y <= pr[0].y + 1e-9 }), edge > 0 {
    pr.removeFirst(edge)
  }
  return pr
}

/// The body of liquid (or foam) between two heights. Seen from above, the edge of a flared glass
/// isn't at each level's widest point but a little in front of it, where the wall turns away from
/// the eye. With `turned`, the sides run there, so they meet the surface's ellipse without a notch
/// (the JS original joined the widest points). That eases off down the bowl, where the glass is
/// drawn by its widest points too, so the liquid keeps the glass's thickness clear at the floor.
func liquidPoly(
  _ v: PlateView, _ g: GlassGeometry, _ y0: Double, _ y1: Double, turned: Bool
) -> [P2] {
  let pr = liquidWall(g, y0, y1)
  let angles = pr.indices.map { i -> Double in
    guard turned else { return 0 }
    let a = pr[max(i - 1, 0)], b = pr[min(i + 1, pr.count - 1)]
    guard b.y - a.y > 1e-9 else { return 0 }
    let turn = asin(min(1, max(-1, (b.x - a.x) / (b.y - a.y) * tilt / cosTilt)))
    let t = min(1, max(0, ((pr[i].y - g.floorY) / (g.rimY - g.floorY) - 0.3) / 0.4))
    return turn * t * t * (3 - 2 * t)
  }
  let wall = zip(pr, angles).map { V3($0.x * cos($1), $0.y, $0.x * sin($1)) }
  let right = wall.map(v.p)
  let left = wall.reversed().map { v.p(V3(-$0.x, $0.y, $0.z)) }
  let r0 = pr[0].x, yb = pr[0].y, r1 = g.rAt(y1), a0 = angles[0], a1 = angles[angles.count - 1]
  return left + v.ring(r0, yb, .pi - a0, a0, 48) + right + v.ring(r1, y1, a1, -.pi - a1)
}

func stemPoly(_ v: PlateView, _ g: GlassGeometry, stopAtBowl: Bool = false) -> [P2] {
  let pts = g.side.filter { $0.y > 0.015 && $0.x < 0.06 && (!stopAtBowl || $0.y < g.floorY) }
  return pts.map { v.p(V3($0.x, $0.y, 0)) } + pts.reversed().map { v.p(V3(-$0.x, $0.y, 0)) }
}

/// Glass surface ornament (flutes, kiriko cuts) as line sets, shared by both styles.
func glassOrnament(_ v: PlateView, _ g: GlassGeometry) -> (
  lines: [[P2]], light: [[P2]], fills: [(poly: [P2], k: Double)]
) {
  var lines: [[P2]] = [], light: [[P2]] = [], fills: [(poly: [P2], k: Double)] = []
  if let fl = g.def.flutes {
    let sp = g.side.filter { $0.y >= fl.y0 && $0.y <= fl.y1 - 0.035 }
    let n = Int(fl.n)
    for k in 0..<n {
      let th = Double(2 * k + 1) * .pi / fl.n
      if sin(th) < 0.04 { continue }
      lines.append(meridian(v, sp, th, g))
      let sh = th - .pi / fl.n * 0.55
      if cos(sh) > 0.15 { light.append(meridian(v, sp, sh, g)) }
      if k % 2 == 0 {
        let c2 = th + 2 * .pi / fl.n
        fills.append(
          (bandOf(v, sp, max(th, 0.01), min(c2, .pi - 0.01), g), max(0, cos((th + c2) / 2))))
      }
    }
    lines.append(
      (0...260).map { i in
        let th = lerp(0.02, .pi - 0.02, Double(i) / 260)
        let y = fl.y1 - 0.04 + 0.034 * g.ribAt(th).squareRoot()
        let r = g.modR(g.rOut(y), y, th)
        return v.p(V3(r * cos(th), y, r * sin(th)))
      })
  }
  if let kk = g.def.kiriko {
    let dl = tau / Double(kk.n), al = 1 / g.rOut((kk.y0 + kk.y1) / 2)
    let ys = (0...60).map { lerp(kk.y0, kk.y1, Double($0) / 60) }
    for k in 0..<kk.n {
      for sg in [1.0, -1] {
        var run: [P2] = []
        for y in ys {
          let th = Double(k) * dl + sg * al * (y - kk.y0)
          if sin(th) > 0.03 {
            let r = g.rOut(y)
            run.append(v.p(V3(r * cos(th), y, r * sin(th))))
          } else {
            if run.count > 1 { lines.append(run) }
            run = []
          }
        }
        if run.count > 1 { lines.append(run) }
      }
    }
    for y in [kk.y0, kk.y1, kk.y1 + 0.02] { lines.append(v.ring(g.rOut(y), y, 0.02, .pi - 0.02)) }
    var m = 1
    while true {
      let y = kk.y0 + Double(m) * dl / (2 * al)
      if y > kk.y1 - 0.03 { break }
      for k in 0..<kk.n {
        let th = Double(k) * dl + Double(m) * dl / 2 + dl / 2
        if sin(th) < 0.2 { continue }
        let r = g.rOut(y), d = 0.017
        func p(_ yy: Double, _ tt: Double) -> P2 { v.p(V3(r * cos(tt), yy, r * sin(tt))) }
        light.append([p(y - d, th), p(y + d, th)])
        light.append([p(y, th - d / r), p(y, th + d / r)])
        light.append([p(y - d * 0.7, th - d * 0.7 / r), p(y + d * 0.7, th + d * 0.7 / r)])
        light.append([p(y + d * 0.7, th - d * 0.7 / r), p(y - d * 0.7, th + d * 0.7 / r)])
      }
      m += 1
    }
  }
  return (lines, light, fills)
}

/// Several polylines as one path.
func multiPath(_ runs: [[P2]]) -> PathData {
  var d = PathData()
  for r in runs { d.add(r) }
  return d
}

enum PrimClass { case sub, inside, top }

/// Where a garnish part lives: in the liquid, inside the bowl above it, or outside the glass.
func primClass(_ m: DrinkModel, _ p: GarnishPrim) -> PrimClass {
  let g = m.glass, c = p.c
  let inside =
    c.y < g.rimY
    && (c.x * c.x + c.z * c.z).squareRoot() < g.rAt(clamp(c.y, g.floorY, g.rimY)) + 0.004
  return !inside ? .top : c.y < m.fillY ? .sub : .inside
}

func paintPrim(_ m: DrinkModel, _ s: Painter, _ v: PlateView, _ p: GarnishPrim, _ cls: PrimClass)
  -> [PlateNode]
{
  s.tint = cls == .sub ? m.colorAt(p.c.y) : nil
  s.tintAmount = lerp(m.isNative ? 0.16 : 0.4, 0.92, m.opacity)
  if m.isNative && cls == .sub && m.spec.hasMuddledMint {
    // The near leaves press against the glass, the far ones recede into the drink.
    let depth = clamp(p.c.z / m.glass.rAt(p.c.y), -1, 1)
    s.tintAmount = clamp(s.tintAmount - 0.32 * depth, 0.1, 0.95)
  }
  var out: [PlateNode] = []
  p.paint(v, s, &out)
  s.tint = nil
  return out
}

/// Garnish outside the bowl, drawn over the glass.
func paintPrims(_ m: DrinkModel, _ s: Painter, _ v: PlateView) -> [PlateNode] {
  m.prims.filter { primClass(m, $0) == .top }.stableSorted { $0.depth }
    .flatMap { paintPrim(m, s, v, $0, .top) }
}

/// Everything inside the bowl (ice, spheres, garnish) back to front. Runs of garnish go through
/// `wrap`.
func paintInside(
  _ m: DrinkModel, _ s: Painter, _ v: PlateView, ice: (IcePiece) -> [PlateNode],
  sphere: ((c: V3, r: Double), Int) -> [PlateNode], wrap: ([PlateNode]) -> [PlateNode] = { $0 }
) -> [PlateNode] {
  enum Item {
    case ice(IcePiece)
    case sphere(Int)
    case prim(GarnishPrim, PrimClass)
  }
  var items: [(d: Double, item: Item)] = []
  for piece in m.ice { items.append((dot(piece.c, viewDir), .ice(piece))) }
  for (i, sp) in m.spheres.enumerated() { items.append((dot(sp.c, viewDir), .sphere(i))) }
  for p in m.prims {
    let k = primClass(m, p)
    if k == .top || (k == .sub && m.opaque) { continue }
    items.append((p.depth, .prim(p, k)))
  }
  var out: [PlateNode] = [], buf: [PlateNode] = []
  for it in items.stableSorted(by: { $0.d }) {
    if case .prim(let p, let k) = it.item {
      buf += paintPrim(m, s, v, p, k)
      continue
    }
    if !buf.isEmpty {
      out += wrap(buf)
      buf = []
    }
    switch it.item {
    case .ice(let piece): out += ice(piece)
    case .sphere(let i): out += sphere(m.spheres[i], i)
    case .prim: break
    }
  }
  return out + (buf.isEmpty ? [] : wrap(buf))
}

func gradientDef(_ id: String, _ v: PlateView, _ m: DrinkModel, _ paper: PlateColor, _ pm: Double)
  -> PlateDef
{
  let g = m.glass
  return .linearGradient(
    id: id + "lg", y1: v.p(V3(0, g.floorY, 0)).y, y2: v.p(V3(0, m.fillY, 0)).y,
    stops: (m.gradient ?? []).map { ($0.at, $0.color.mix(paper, pm)) })
}

/// Crushed ice: frost over the body, then stipple.
func crushedFrost(
  _ m: DrinkModel, _ v: PlateView, _ rand: inout SeededRandom, paper: PlateColor, dots: PlateColor,
  alpha: Double = 1
) -> [PlateNode] {
  let g = m.glass, cr = m.crushed!
  var o: [PlateNode] = [
    .path(
      PathData(liquidPoly(v, g, g.floorY, min(m.fillY, cr.top), turned: m.isNative), closed: true),
      paint(fill: .color(paper), fillOpacity: lerp(0.42, 0.18, m.opacity) * alpha))
  ]
  if cr.top > m.fillY {
    o.append(
      .path(
        PathData(liquidPoly(v, g, m.fillY, cr.top, turned: m.isNative), closed: true),
        paint(fill: .color(paper), fillOpacity: 0.88 * alpha)))
  }
  var st = PathData()
  for _ in 0..<240 {
    let y = lerp(g.floorY + 0.02, cr.top, rand.next()), a = 0.1 + rand.next() * (.pi - 0.2)
    let r = g.rAt(y) * rand.next().squareRoot()
    st.addDot(v.p(V3(r * cos(a), y, r * sin(a))))
  }
  o.append(.path(st, paint(stroke: dots, width: 0.7, strokeOpacity: 0.35, roundCap: true)))
  return o
}

/// Crushed ice: the mound above the rim and the shards on it.
func crushedDome(
  _ m: DrinkModel, _ v: PlateView, _ rand: inout SeededRandom, fill: PlateColor, ink: PlateColor,
  fillOpacity: Double? = nil, shard: (IcePiece) -> [PlateNode]
) -> [PlateNode] {
  let cr = m.crushed!
  let pts = (0...48).map { i -> P2 in
    let x = -cr.rt + 2 * cr.rt * Double(i) / 48, q = x / cr.rt
    return v.p(V3(x, cr.top + cr.h * (1 - q * q), 0))
  }
  var o: [PlateNode] = [
    .path(
      PathData(pts + v.ring(cr.rt, cr.top, 0, .pi, 48), closed: true),
      paint(fill: .color(fill), fillOpacity: fillOpacity, stroke: ink, width: 0.55, roundJoin: true)
    )
  ]
  var st = PathData()
  for _ in 0..<90 {
    let rho = rand.next().squareRoot() * cr.rt * 0.95, th = rand.next() * tau, q = rho / cr.rt
    st.addDot(v.p(V3(rho * cos(th), cr.top + cr.h * (1 - q * q), rho * sin(th))))
  }
  o.append(.path(st, paint(stroke: ink, width: 0.7, strokeOpacity: 0.4, roundCap: true)))
  let shards = m.ice.filter {
    if case .shard = $0 { return $0.c.y > cr.top }
    return false
  }
  for p in shards.stableSorted(by: { dot($0.c, viewDir) }) { o += shard(p) }
  return o
}

/// The rectangle a glass-only plate shows: the drink and its garnish, padded, at `framing`'s
/// aspect ratio.
func glassFrame(_ m: DrinkModel, _ v: PlateView, shadow: Double, framing: PlateFraming) -> CGRect {
  let x0 = v.cx - m.extentR * v.s, x1 = v.cx + m.rightExtent * v.s
  let y0 = v.by - m.top * cosTilt * v.s, y1 = v.by + m.glass.r0 * tilt * v.s + shadow
  // The drink fills the middle of the frame, minus the insets kept clear for the app's text.
  let usable = max(0.2, 1 - framing.topInset - framing.bottomInset)
  /// The frame's size (width) that fits the drink from the top down to `bottom`, with `padding`
  /// around it.
  func fit(_ bottom: Double, padding: Double = framing.padding) -> Double {
    let h = (bottom - y0) * (1 + 2 * padding) / usable
    return max((x1 - x0) * (1 + 2 * padding), h * framing.aspect)
  }
  let w = fit(y1)
  let g = m.glass
  if g.def.stemmed, framing.bowlZoom > 1 {
    // Stemmed glasses are drawn as wide as a tumbler in the same frame (a tall bowl, the flute,
    // may be wider and use the padding; no closer than `bowlZoom`), so every glass takes about
    // the same room.
    let ref = GlassGeometry.of(.fluted)
    let refW = 2 * (ref.maxR + 0.03), refH = ref.rimY * cosTilt + ref.r0 * tilt + shadow / v.s
    let pad = 1 + 2 * framing.padding
    let tumblerFill = refW / max(refW * pad, refH * pad / usable * framing.aspect)
    let asWideAsTumbler = (g.maxR + g.rightRadius + 0.06) * v.s / tumblerFill
    let tight = 0.02
    let bowl = v.by - (g.def.stemTop - 0.03) * cosTilt * v.s
    let width = max(fit(bowl, padding: tight), asWideAsTumbler, w / framing.bowlZoom)
    let h = width / framing.aspect
    let x = (x0 + x1) / 2 - width / 2
    // Standing where a tumbler stands: its foot on the tumblers' base line.
    let tumblerHeight = refH / refW * tumblerFill * framing.aspect
    let baseline = framing.topInset + usable / 2 + tumblerHeight / 2
    let top = y1 - h * baseline
    if top <= y0 - h * framing.topInset {
      return CGRect(x: x, y: top, width: width, height: h)
    }
    // Too tall to stand there whole: the rim at the top of the band, as much stem as the band
    // holds, the rest fading out (`stemFade`).
    let rimTop = y0 - h * (framing.topInset + usable * tight / (1 + 2 * tight))
    return CGRect(x: x, y: rimTop, width: width, height: h)
  }
  let h = w / framing.aspect
  // Centre the subject in the usable band. A stemmed glass's weight is in its bowl, so centred by
  // its outline it looks top-heavy: lower it part of the way towards centring the bowl, as far as
  // the room below allows (keeping half the padding under the foot).
  var centre = (y0 + y1) / 2
  if g.def.stemmed {
    let bowlCentre = (y0 + v.by - g.def.stemTop * cosTilt * v.s) / 2
    let room = (h * usable - (y1 - y0)) / 2 - (y1 - y0) * framing.padding / 2
    centre -= min(max(0, room), (centre - bowlCentre) * 0.35)
  }
  let top = centre - h * (framing.topInset + usable / 2)
  return CGRect(x: (x0 + x1) / 2 - w / 2, y: top, width: w, height: h)
}

/// For a glass plate framed by its bowl (`glassFrame`), the ground fading in over the part of
/// the stem below the band, so the foot never shows and the stem doesn't end at an edge.
func stemFade(
  _ m: DrinkModel, _ v: PlateView, layout: PlateLayout, frame: CGRect, color: PlateColor
) -> PlateScene.Fade? {
  guard case .glass(let framing) = layout, framing.bowlZoom > 1, m.glass.def.stemmed else {
    return nil
  }
  let to = frame.minY + frame.height * (1 - framing.bottomInset)
  // The whole glass shows: nothing to fade.
  guard v.by + m.glass.r0 * tilt * v.s > to else { return nil }
  let bowl = v.by - (m.glass.def.stemTop - 0.03) * cosTilt * v.s
  let from = max(bowl, to - frame.height * 0.14)
  return PlateScene.Fade(from: from, to: max(to, from + frame.height * 0.08), color: color)
}

/// Long, pointed cuts in the front wall. Each has a bright bevel and a darker return,
/// widening into a rounded facet in the heel. Angular spacing compresses at the sides.
func tumblerCuts(
  _ v: PlateView, _ g: GlassGeometry, key: PlateColor, paper: PlateColor, dark: Bool,
  engraved: Bool = false
) -> (shadow: PlateNode, reflections: [PlateNode]) {
  var cuts = PathData(), shade = PathData(), light = PathData(), toes = PathData()
  let count = 14, pitch = Double.pi / Double(count)
  for i in 0..<count {
    let a = (Double(i) + 0.65) * pitch
    func point(_ u: Double, _ y: Double) -> P2 {
      let angle = a + pitch * u, r = g.rOut(y)
      return v.p(V3(r * cos(angle), y, r * sin(angle)))
    }
    let tip = point(0, 0.76 * g.rimY), floor = g.floorY
    let spine = [tip, point(0.045, floor + 0.06), point(-0.035, floor), point(0, 0.009)]
    let left = [
      point(0.16, 0.014), point(0.27, 0.033), point(0.26, floor - 0.014),
      point(0.18, floor + 0.04), point(0.08, floor + 0.25),
    ]
    let right = [
      point(-0.16, 0.014), point(-0.25, 0.033), point(-0.23, floor - 0.014),
      point(-0.17, floor + 0.058), point(-0.07, floor + 0.31),
    ]
    if engraved {
      cuts.add(spine)
      cuts.add([spine.last!] + left + [tip])
    }
    shade.add(spine + left, closed: true)
    light.add(spine + right, closed: true)
    toes.add(
      [
        point(-0.23, floor - 0.012), point(-0.1, floor + 0.024),
        point(0.08, floor - 0.001), point(0.2, floor - 0.054), point(0.025, floor - 0.008),
      ], closed: true)
    toes.add([point(-0.2, 0.023), point(-0.17, 0.104), point(-0.08, 0.029)], closed: true)
    light.add(
      [
        point(0.30, floor - 0.022), point(0.4, floor - 0.004),
        point(0.68, floor - 0.002), point(0.64, floor - 0.01),
      ], closed: true)
  }
  let shadow = PlateNode.path(
    shade,
    paint(fill: .color(PlateColor("#1b1821")), fillOpacity: dark ? 0.32 : 0.2))
  if engraved {
    return (
      shadow,
      [
        .path(light, paint(fill: .color(paper), fillOpacity: dark ? 0.24 : 0.6)),
        .path(
          cuts, paint(fill: .empty, stroke: key, width: 0.43, strokeOpacity: 0.59, roundJoin: true)),
        .path(toes, paint(fill: .color(key), fillOpacity: 0.6)),
      ]
    )
  }
  return (
    shadow,
    [
      .path(
        light,
        paint(fill: .color(dark ? paper : key), fillOpacity: dark ? 0.47 : 0.17)),
      .path(toes, paint(fill: .color(key), fillOpacity: 0.64, offset: P2(0.64, -0.35))),
      .path(
        PathData(v.ring(g.rOut(g.floorY), g.floorY, 0, .pi)),
        paint(fill: .empty, stroke: key, width: 0.74, strokeOpacity: 0.66)),
    ]
  )
}

/// Where a stemmed glass's outline hands over to the flare into its foot (`stemEdge`).
let stemFlareTop = 0.078

/// A stem's side from where it starts to flare, curving out into the foot's upper face: the
/// profile, rounded so the flare has no corner, ending a little way out on the foot.
func stemEdge(_ g: GlassGeometry) -> [P2] {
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
func flareX(_ flare: [P2], _ y: Double) -> Double {
  for i in 1..<flare.count where flare[i].y <= y {
    let a = flare[i - 1], b = flare[i]
    return lerp(a.x, b.x, (a.y - y) / max(1e-9, a.y - b.y))
  }
  return flare[flare.count - 1].x
}

/// A stemmed glass's bowl and stem, its stem flaring into the foot (`stemEdge`) instead of
/// running the profile out across it: the outline of the light or ink over the glass, without
/// the foot's disc.
func flaredBody(_ v: PlateView, _ g: GlassGeometry) -> [P2] {
  let edge = stemEdge(g).reversed() + g.side.filter { $0.y > stemFlareTop }
  return edge.map { v.p(V3($0.x, $0.y, 0)) } + v.ring(g.rimR + g.t, g.rimY, 0, -.pi)
    + edge.reversed().map { v.p(V3(-$0.x, $0.y, 0)) }
}

/// A stem's solid core down to where it flares, then fading down the flare in fine bands:
/// polygons with the share of `opacity` each takes.
func stemCore(_ v: PlateView, _ g: GlassGeometry, stopAtBowl: Bool) -> [(poly: [P2], k: Double)] {
  func mirrored(_ pts: [P2]) -> [P2] {
    pts.map { v.p(V3($0.x, $0.y, 0)) } + pts.reversed().map { v.p(V3(-$0.x, $0.y, 0)) }
  }
  let stem = g.side.filter {
    $0.y >= stemFlareTop && $0.x < 0.06 && (!stopAtBowl || $0.y < g.floorY)
  }
  var out: [(poly: [P2], k: Double)] = [(mirrored(stem), 1)]
  let flare = stemEdge(g)
  let end = flare[flare.count / 2].y, bands = 8
  for k in 0..<bands {
    let y0 = lerp(stemFlareTop, end, Double(k) / Double(bands))
    let y1 = lerp(stemFlareTop, end, Double(k + 1) / Double(bands))
    out.append(
      (
        mirrored([P2(flareX(flare, y0), y0), P2(flareX(flare, y1), y1)]),
        1 - (Double(k) + 0.5) / Double(bands)
      ))
  }
  return out
}

/// The flare's sides as runs that thin out onto the foot: (points, share of the stroke).
func flareStrokes(_ v: PlateView, _ g: GlassGeometry) -> [(run: [P2], k: Double)] {
  var out: [(run: [P2], k: Double)] = []
  for side in [1.0, -1] {
    let edge = stemEdge(g).map { v.p(V3(side * $0.x, $0.y, 0)) }
    let n = edge.count
    for (i, run) in [(0, n / 3 + 1), (n / 3, 2 * n / 3 + 1), (2 * n / 3, n)].enumerated() {
      out.append((Array(edge[run.0..<run.1]), Double(i)))
    }
  }
  return out
}

func spoonedHead(_ v: PlateView, at surfY: Double, radius: Double, spec: PlateSpec, key: PlateColor)
  -> [PlateNode]
{
  var o = [PlateNode]()
  let center = v.p(V3(0, surfY, 0))
  let r = radius * v.s * 0.89
  let cream = spec.foamColor ?? PlateColor("#f9edd4")
  for i in 0...10 {
    let x = Double(i - 5) / 5
    let c = center + P2(x, 0.11 + 0.10 * x * x) * (r * 0.82)
    o.append(
      .circle(c, r * (0.21 + 0.03 * cos(x * 21)), paint(fill: .color(cream.mix(key, 0.13)))))
  }
  o.append(.ellipse(center, rx: r, ry: 0.23 * r, rotation: nil, paint(fill: .color(cream))))
  for i in 0..<36 {
    let a = Double(i) * 2.4
    let c = center + P2(cos(a), sin(a) * 0.22) * (r * sqrt(Double(i) / 38))
    o.append(
      .circle(
        c, r * (i.isMultiple(of: 3) ? 0.032 : 0.016), paint(fill: .color(key), fillOpacity: 0.24))
    )
  }
  return o
}
