import Foundation

// Garnish library: 3D parts that paint through a style's `Painter`, and the builders that place
// each garnish on a drink. Each part paints fill → shading (hatch / stipple) → contour → highlight.

enum GarnishLook { case classic, refined, spot }

func ellipsePoints(_ c: P2, _ rx: Double, _ ry: Double, _ ang: Double, _ n: Int = 40) -> [P2] {
  let ca = cos(ang), sa = sin(ang)
  return (0..<n).map { i in
    let t = tau * Double(i) / Double(n), x = rx * cos(t), y = ry * sin(t)
    return P2(c.x + x * ca - y * sa, c.y + x * sa + y * ca)
  }
}

/// A frame along a ribbon: point, tangent, width direction, normal, half width.
struct RibbonFrame {
  var p: V3
  var t: V3
  var w: V3
  var n: V3
  var hw: Double
  var pale = false
}

func makeRibbon(_ pts: [V3], _ w0: V3, _ hwMax: Double, _ taperMin: Double) -> [RibbonFrame] {
  pts.indices.map { i in
    let t = norm(pts[min(i + 1, pts.count - 1)] - pts[max(i - 1, 0)])
    let w = norm(w0 - t * dot(w0, t)), n = cross(t, w)
    let u = Double(i) / Double(pts.count - 1)
    let hw = hwMax * (taperMin + (1 - taperMin) * pow(sin(.pi * u), 0.55))
    return RibbonFrame(p: pts[i], t: t, w: w, n: n, hw: hw)
  }
}

// MARK: - Parts

struct BallOptions {
  var c: V3
  var a: Double? = nil
  var b: Double
  var dir: V3? = nil
  var col: String
  var pimento = false
  var groove = false
  var dimple = false
  var hi = true
  var w: Double? = nil
  var bias = 0.0
}

func primBall(_ o: BallOptions) -> GarnishPrim {
  GarnishPrim(c: o.c, depth: dot(o.c, viewDir) + o.bias) { v, s, out in
    let c = v.p(o.c)
    var rx = o.b * v.s, ry = o.b * v.s, ang = 0.0
    if let dir = o.dir, let a = o.a, a != 0 {
      let e = v.p(o.c + dir * a), dx = e.x - c.x, dy = e.y - c.y
      rx = max((dx * dx + dy * dy).squareRoot(), ry * 0.9)
      ang = atan2(dy, dx)
    }
    if o.dimple {
      rx = o.b * 1.13 * v.s
      ry = o.b * 0.88 * v.s
    }
    let body: [P2] =
      o.dimple
      ? (0..<56).map { k in
        let f = tau * Double(k) / 56
        let q = atan2(sin(f - .pi / 2), cos(f - .pi / 2)) / 0.32
        let dn = 1 - 0.17 * exp(-(q * q)), fl = sin(f) < 0 ? 0.94 : 1
        return P2(c.x + rx * cos(f) * dn, c.y - ry * sin(f) * dn * fl)
      }
      : ellipsePoints(c, rx, ry, ang)
    if s.look == .spot {
      s.spotFruit(o, body: body, c: c, rx: rx, ry: ry, angle: ang, into: &out)
      return
    }
    if s.look == .refined {
      paintFruit(o, body: body, c: c, rx: rx, ry: ry, angle: ang, view: v, painter: s, into: &out)
      return
    }
    let id = s.clip(body), r = min(rx, ry)
    out.append(s.fill(body, o.col))
    var h: [PlateNode] = []
    for k in 0..<7 {
      let f = 1.04 + Double(k) * 0.07
      h.append(
        s.hatch(
          ellipsePoints(P2(c.x - 0.42 * r, c.y - 0.5 * r), rx * f, ry * f, ang, 36), closed: true))
    }
    out.append(.group(h, PlateStyle(clip: id)))
    if o.pimento, let dir = o.dir, let a = o.a {
      let pc = v.p(o.c - dir * (a * 0.8))
      out.append(s.fill(ellipsePoints(pc, r * 0.42, r * 0.36, ang), "pimento"))
      out.append(s.contour(ellipsePoints(pc, r * 0.42, r * 0.36, ang), closed: true, 0.6))
    }
    if o.groove {
      let ca = cos(ang), sa = sin(ang)
      let g = (0...16).map { i -> P2 in
        let t = -0.8 + 1.6 * Double(i) / 16, x = t * rx, y = 0.16 * ry * sin(t * .pi * 1.2)
        return P2(c.x + x * ca - y * sa, c.y + x * sa + y * ca)
      }
      out.append(s.contour(g, 1.1))
    }
    out.append(s.contour(body, closed: true, o.w ?? 1))
    if o.dimple {
      let d = (0...12).map { i -> P2 in
        let t = -1 + 2 * Double(i) / 12
        return P2(c.x + t * rx * 0.24, c.y - ry * 0.8 + (1 - t * t) * ry * 0.1)
      }
      out.append(s.contour(d, 0.5))
    }
    if o.hi && r > 1.2 {
      out.append(
        o.dimple
          ? s.hi(ellipsePoints(P2(c.x - 0.42 * r, c.y - 0.3 * r), r * 0.1, r * 0.05, -0.9, 12))
          : s.hi(ellipsePoints(P2(c.x - 0.36 * r, c.y - 0.42 * r), r * 0.24, r * 0.12, -0.6, 16)))
    }
  }
}

/// The ink follows the curvature of the fruit, with a few broken flecks on the lit shoulder.
private func paintFruit(
  _ o: BallOptions, body: [P2], c: P2, rx: Double, ry: Double, angle: Double,
  view v: PlateView, painter s: Painter, into out: inout [PlateNode]
) {
  let ca = cos(angle), sa = sin(angle), r = min(rx, ry)
  func at(_ x: Double, _ y: Double) -> P2 {
    return c + P2(rx * x * ca - ry * y * sa, rx * x * sa + ry * y * ca)
  }
  out.append(s.wash(body, o.col))
  if r > 2.3 {
    // A lower hemisphere in shadow. Bend the hatches around it and keep the shoulder open.
    let shadow = (0...18).map { i -> P2 in
      let a = lerp(0.13, .pi - 0.22, Double(i) / 18)
      return at(0.92 * cos(a), 0.92 * sin(a))
    }
    let terminator = (0...10).map { i -> P2 in
      let t = Double(i) / 10
      return at(lerp(-0.9, 0.91, t), lerp(0.20, 0.12, t) + 0.22 * sin(.pi * t))
    }
    out.append(s.wash(shadow + terminator, o.col, tone: -0.22))
    var shade = PathData(), pores = PathData(), sheen = PathData()
    for j in 0..<7 {
      let y = 0.01 + Double(j) * 0.123
      let span = (1 - y * y).squareRoot() * 0.85
      shade.add(
        (0...9).map { i in
          let t = Double(i) / 9
          return at(lerp(-span * min(0.92, 0.13 + y), span, t), y + 0.13 * sin(.pi * t))
        })
    }
    for j in 0..<19 {
      let t = Double(j) * 2.399963, d = (Double(j) / 19).squareRoot()
      pores.addDot(at(d * 0.74 * cos(t), 0.13 + d * 0.64 * sin(t)))
    }
    sheen.add([at(-0.57, -0.32), at(-0.49, -0.46), at(-0.38, -0.53), at(-0.29, -0.54)])
    sheen.addDot(at(-0.63, -0.20))
    out.append(s.etch(shade, o.col, tone: -0.53, width: 0.27))
    out.append(s.etch(pores, o.col, tone: 0.27, width: 0.30))
    if o.hi { out.append(s.etch(sheen, o.col, tone: 0.68, width: 0.33)) }
  }
  out.append(s.edge(body, o.col, closed: true, width: r > 3 ? 0.35 : 0.25))
  if o.dimple {
    let dimple = (0...10).map { i -> P2 in
      let x = lerp(-0.26, 0.22, Double(i) / 10)
      return at(x, -0.75 + 0.13 * sin(Double(i) * .pi / 10))
    }
    out.append(s.etch(PathData(dimple), o.col, tone: -0.5, width: 0.46))
  }
  if o.pimento, let dir = o.dir, let a = o.a {
    let pc = v.p(o.c - dir * (a * 0.59))
    out.append(s.wash(ellipsePoints(pc, r * 0.36, r * 0.29, angle, 16), o.col, tone: -0.51))
    out.append(s.wash(ellipsePoints(pc, r * 0.24, r * 0.19, angle, 14), "pimento"))
    out.append(s.etch(PathData([pc + P2(-r * 0.13, 0), pc]), "pimento", tone: 0.24, width: 0.23))
  }
  if o.groove {
    let groove = (0...14).map { i -> P2 in
      let x = lerp(-0.82, 0.87, Double(i) / 14)
      return at(x, 0.17 * sin(x * .pi * 1.2))
    }
    out.append(s.etch(PathData(groove), o.col, tone: -0.70, width: 0.55))
  }
}

private func sprigCherry(_ m: DrinkModel) -> [GarnishPrim] {
  let g = m.glass, surface = m.foam?.y1 ?? m.fillY
  let r = g.rAt(surface)
  let height = max(surface, min(m.iceTop ?? surface, g.rimY - 0.027))
  let c = V3(-r * 0.44, height + 0.027, -r * 0.31)
  let size = clamp(g.rimR * 0.14, 0.032, 0.044)
  let stem = (0...14).map { i -> V3 in
    let t = Double(i) / 14
    return c + V3(size * (0.13 - 1.78 * t * t), size * (0.55 + 2.40 * t), 0.008 * t)
  }
  let tip = stem[stem.count - 1]
  m.grow(tip.y + 0.015, abs(tip.x) + 0.015)
  let cherry = primBall(BallOptions(c: c, b: size, col: "cherry", dimple: true))
  let stalk = GarnishPrim(c: c, depth: cherry.depth + 0.001) { v, s, out in
    let path = PathData(stem.map(v.p))
    out.append(s.etch(path, "cherry-stem", tone: -0.17, width: 0.88))
    out.append(s.etch(path, "cherry-stem", tone: 0.37, width: 0.35))
  }
  return [cherry, stalk]
}

func primStick(_ a: V3, _ b: V3, _ r: Double, _ col: String, _ bias: Double = 0) -> GarnishPrim {
  let m = lerp3(a, b, 0.5)
  return GarnishPrim(c: m, depth: dot(m, viewDir) + bias) { v, s, out in
    s.rod(v.p(a), v.p(b), max(r * 2 * v.s, 0.8), col, into: &out)
  }
}

enum LeafShape {
  case mint, needle, celery, pod

  func half(_ t: Double) -> Double {
    switch self {
    case .mint: return pow(t, 0.5) * pow(1 - t, 0.75) / 0.41
    case .needle: return pow(sin(.pi * min(t * 1.05, 1)), 0.45)
    case .celery:
      let b = pow(t, 0.75) * pow(1 - t, 0.4) / 0.476
      let p = (t - 0.56) / 0.05, q = (t - 0.8) / 0.045
      return b * (1 - 0.42 * exp(-(p * p)) - 0.36 * exp(-(q * q)))
    case .pod: return pow(t, 0.35) * pow(1 - t, 0.5) / 0.42
    }
  }
}

struct LeafOptions {
  var b: V3
  var u: V3
  var v: V3
  var length: Double
  var w: Double
  var shape: LeafShape
  var col: String
  var shade: String? = nil
  var under: String? = nil
  var curl = 0.0
  var bend = 0.0
  var fold = 0.0
  var teeth: (n: Double, amp: Double)? = nil
  var quiet = false
  var bias = 0.0
}

func primLeaf(_ o: LeafOptions) -> GarnishPrim {
  let n0 = cross(o.u, o.v), f = o.fold
  func mid(_ t: Double) -> V3 {
    (o.b + o.u * (o.length * t))
      + (n0 * (o.length * o.curl * t * t) + o.v * (o.length * o.bend * sin(.pi * t)))
  }
  func tooth(_ t: Double) -> Double {
    guard let teeth = o.teeth else { return 1 }
    return 1 + teeth.amp * pow((t * teeth.n).truncatingRemainder(dividingBy: 1), 1.8)
      * smoothstep(0.04, 0.18, t) * (1 - smoothstep(0.86, 1, t))
  }
  func half(_ t: Double, refined: Bool) -> Double {
    if refined && o.shape == .pod {
      // Broad shoulders taper to the sharp beak of the seed pod.
      return o.w * smoothstep(0, 0.27, t) * (1 - t) / 0.73
    }
    return o.w * o.shape.half(clamp(t, 0, 1))
  }
  func dir(_ s: Double) -> V3 { norm(o.v * (s * cos(f)) + n0 * sin(f)) }
  func nrm(_ s: Double) -> V3 { norm(n0 * cos(f) + o.v * (-s * sin(f))) }
  let m5 = mid(0.5), needle = o.shape == .needle
  return GarnishPrim(c: m5, depth: dot(m5, viewDir) + o.bias) { v, s, out in
    let refined = s.look != .classic
    let n = needle ? 20 : refined ? 60 : 72
    let m = (0...n).map { mid(Double($0) / Double(n)) }
    let mp = m.map(v.p)
    struct Half {
      var d: V3
      var e: [V3]
      var facing: Bool
      var lit: Double
      var depth: Double
    }
    let halves = [1.0, -1].map { sg -> Half in
      let d = dir(sg)
      let e = m.indices.map { i in
        m[i] + d * (half(Double(i) / Double(n), refined: refined) * tooth(Double(i) / Double(n)))
      }
      let nn = nrm(sg), facing = dot(nn, viewDir) > 0
      return Half(
        d: d, e: e, facing: facing, lit: dot(facing ? nn : -nn, lightDir),
        depth: dot(m5 + d * (o.w * 0.5), viewDir))
    }.stableSorted { $0.depth }
    let q = o.quiet
    let nv: Int =
      needle ? 0 : o.shape == .celery ? (q ? 2 : 4) : o.shape == .pod ? 3 : (q ? 4 : 6)
    let span = 0.74
    func vein(_ h: Half, _ t0: Double, _ sc: Double) -> [P2] {
      var p: [P2] = []
      var qq = 0.0
      while qq <= 1.001 {
        let t = min(t0 + qq * 0.24, 0.98)
        p.append(v.p(mid(t) + h.d * (half(t, refined: refined) * pow(qq, 0.8) * sc)))
        qq += 0.125
      }
      return p
    }
    for h in halves {
      let col = !h.facing ? (o.under ?? o.col) : (h.lit < 0.35 && o.shade != nil ? o.shade! : o.col)
      if s.look == .spot {
        let panel = mp + h.e.map(v.p).reversed()
        let relief = (h.lit - 0.54) * 0.55
        out.append(s.wash(panel, col, tone: relief, join: true))
        if !needle && h.lit < 0.56 && s.tint == nil { out.append(s.halftone(panel)) }
        if o.shape == .mint {
          var ribs = PathData()
          for t in [0.12, 0.29, 0.46, 0.63] { ribs.add(vein(h, t, 0.81)) }
          out.append(s.etch(ribs, col, tone: 0.28, width: 0.31))
        }
        continue
      }
      if refined {
        let rim = h.e.map(v.p)
        let tone = (0.45 - h.lit) * -0.34
        out.append(s.wash(mp + rim.reversed(), col, tone: tone, join: true))
        var ribs = PathData(), hatch = PathData()
        for k in 0..<nv {
          let t = 0.06 + Double(k) * 0.70 / Double(nv)
          let rib = vein(h, t, 0.88)
          ribs.add(rib)
          if o.shape == .mint {
            let end = t + 0.19
            let fork = v.p(mid(end) + h.d * (half(end, refined: refined) * 0.95))
            ribs.add([rib[5], fork])
            hatch.add(vein(h, t + 0.05, h.lit < 0.38 ? 0.88 : 0.46))
          }
        }
        if needle { ribs.add(Array(mp[2..<(n - 2)])) }
        out.append(s.etch(hatch, col, tone: -0.42, width: 0.20))
        out.append(s.etch(ribs, col, tone: 0.44, width: o.shape == .mint ? 0.28 : 0.21))
        out.append(s.edge(rim, col, width: needle ? 0.24 : 0.33))
        continue
      }
      out.append(s.fill(mp + h.e.map(v.p).reversed(), col, seam: true))
      for k in 0..<nv {
        out.append(s.contour(vein(h, 0.08 + Double(k) * span / Double(nv), 0.92), q ? 0.3 : 0.4))
      }
      let dens =
        q ? (h.lit < 0.3 ? 1 : 0) : h.lit < 0.15 ? 3 : h.lit < 0.4 ? 2 : h.lit < 0.62 ? 1 : 0
      for k in 0..<nv where dens > 0 {
        for j in 1...dens {
          let t0 = 0.08 + (Double(k) + Double(j) / Double(dens + 1)) * span / Double(nv)
          out.append(s.hatch(vein(h, t0, 0.86)))
        }
      }
      if needle && h.lit < 0.3 { out.append(s.hatch(Array(mp[2..<(n - 2)]))) }
      out.append(s.contour(h.e.map(v.p), needle ? 0.6 : q ? 0.55 : 0.8))
    }
    let midrib = Array(mp[0..<(n - 2)])
    if s.look == .spot {
      if !needle { out.append(s.etch(PathData(midrib), o.col, tone: 0.56, width: 0.48)) }
    } else if refined {
      out.append(s.etch(PathData(midrib), o.col, tone: 0.53, width: needle ? 0.22 : 0.35))
    } else {
      out.append(s.contour(midrib, needle ? 0.35 : q ? 0.4 : 0.6))
    }
  }
}

struct PeelOptions {
  var b: V3
  var up: V3
  var side: V3
  var length: Double
  var w: Double
  var strip: Bool
  var twist = 0.0
  var curl = 0.0
  var bend = 0.0
  var citrus: String
  var thick = 0.004
  var helix: (r: Double, turns: Double)? = nil
  var bias = 0.0
}

func primPeel(_ o: PeelOptions, look: GarnishLook) -> [GarnishPrim] {
  let refined = look != .classic
  let n = o.helix != nil ? 90 : o.strip ? 36 : 22
  let face0 = norm(cross(o.side, o.up))
  func rot(_ v: V3, _ ax: V3, _ a: Double) -> V3 {
    (v * cos(a) + cross(ax, v) * sin(a)) + ax * (dot(ax, v) * (1 - cos(a)))
  }
  let bendDirection = look == .spot ? o.side : face0
  var pts: [V3] = []
  for i in 0...n {
    let u = Double(i) / Double(n), th = o.helix.map { $0.turns * tau * u } ?? 0
    var p = (o.b + o.up * (o.length * u)) + bendDirection * (-o.bend * o.length * sin(.pi * u))
    if let hx = o.helix { p = p + (o.side * (hx.r * cos(th)) + face0 * (hx.r * sin(th))) }
    pts.append(p)
  }
  struct Frame {
    var p: V3
    var sd: V3
    var n: V3
    var hw: Double
  }
  let frames = (0...n).map { i -> Frame in
    let u = Double(i) / Double(n)
    let t = norm(pts[min(i + 1, n)] - pts[max(i - 1, 0)])
    let sd0 = o.helix != nil ? o.up : rot(o.side, o.up, o.twist * u)
    let sd = norm(sd0 - t * dot(sd0, t)), nn = norm(cross(sd, t))
    let hw =
      o.strip
      ? o.w
        * (refined
          ? 0.26 + 0.74 * pow(min(1, u * 6, (1 - u) * 6), 0.55)
          : pow(min(1, u * 7, (1 - u) * 7), 0.35))
      : o.w * pow(sin(.pi * u), 0.34) * (1 - 0.12 * u)
    return Frame(p: pts[i], sd: sd, n: nn, hw: hw)
  }
  func e(_ f: Frame, _ v: Double) -> V3 {
    (f.p + f.sd * (f.hw * v)) + f.n * (-o.curl * f.hw * v * v)
  }
  func t(_ f: Frame, _ v: Double) -> V3 { e(f, v) - f.n * o.thick }
  let rind = "rind-" + o.citrus, step = look == .spot ? 3 : o.helix != nil ? 5 : o.strip ? 6 : 4
  var out: [GarnishPrim] = []
  for i0 in stride(from: 0, to: n, by: step) {
    let i1 = min(n, i0 + step), middle = frames[(i0 + i1) >> 1], mid = middle.p
    out.append(
      GarnishPrim(c: mid, depth: dot(mid, viewDir) + o.bias) { v, s, out in
        if refined {
          let skinFacing = dot(middle.n, viewDir) > 0
          let pig = skinFacing ? rind : "pith"
          let lit = dot(skinFacing ? middle.n : -middle.n, lightDir)
          let turn = (lit - 0.4) * 0.19
          let slice = frames[i0...i1]
          func face(_ f: Frame, _ u: Double) -> V3 { skinFacing ? e(f, u) : t(f, u) }

          if s.look == .spot {
            func band(_ a: Double, _ b: Double) -> [P2] {
              slice.map { v.p(face($0, a)) } + slice.reversed().map { v.p(face($0, b)) }
            }
            out.append(
              s.wash(band(-1, 1), pig, tone: turn + (skinFacing ? 0.08 : -0.08), join: true))
            out.append(s.halftone(band(lit < 0.4 ? -1 : 0.25, 1)))
            out.append(
              s.etch(
                PathData(slice.map { v.p(face($0, -1)) }), skinFacing ? "pith" : rind, tone: 0,
                width: 0.61))
            return
          }

          // Lay down the cut edges first, then the visible side of the strip.
          for u in [-1.0, 1.0] {
            let sk = slice.map { v.p(e($0, u)) }, pi = slice.map { v.p(t($0, u)) }
            out.append(s.wash(sk + pi.reversed(), "pith", tone: -0.22, join: true))
            out.append(s.etch(PathData(skinFacing ? pi : sk), "pith", tone: -0.31, width: 0.22))
          }
          let left = slice.map { v.p(face($0, -1)) }, right = slice.map { v.p(face($0, 1)) }
          out.append(s.wash(left + right.reversed(), pig, tone: turn, join: true))
          if skinFacing {
            // Light catches the convex shoulder of the peel, then falls toward the cut edge.
            let shoulder = slice.map { v.p(face($0, -0.72)) }
            let crest = slice.map { v.p(face($0, -0.13)) }
            out.append(s.wash(shoulder + crest.reversed(), pig, tone: turn + 0.15))
          }

          let shade = lit < 0.35 ? -0.42 : -0.27
          var pores = PathData(), ribs = PathData()
          var random = SeededRandom(seed: UInt32(i0) &+ plateHash(o.citrus))
          for i in i0..<i1 {
            let a = frames[i], b = frames[i + 1]
            let count = skinFacing ? 5 : 2
            for _ in 0..<count {
              let u = lerp(-0.84, 0.84, random.next())
              let p = lerp3(face(a, u), face(b, u), random.next())
              pores.addDot(v.p(p))
            }
            if !skinFacing || i.isMultiple(of: 2) {
              let u = lerp(-0.8, 0.8, random.next())
              ribs.add([v.p(face(a, u)), v.p(face(b, u + 0.12))])
            }
          }
          out.append(s.etch(pores, pig, tone: shade - 0.09, width: skinFacing ? 0.48 : 0.26))
          out.append(s.etch(ribs, pig, tone: 0.36, width: 0.24))
          out.append(s.edge(left, pig, width: 0.29))
          out.append(s.edge(right, pig, width: 0.29))
          if o.strip && i0 == 0 { out.append(s.edge([left[0], right[0]], pig, width: 0.31)) }
          if o.strip && i1 == n {
            out.append(s.edge([left[left.count - 1], right[right.count - 1]], pig, width: 0.31))
          }
          return
        }
        for i in i0..<i1 {
          let a = frames[i], b = frames[i + 1]
          for vv in [-1.0, 1] {
            out.append(
              s.fill([t(a, vv), t(b, vv), e(b, vv), e(a, vv)].map(v.p), "pith", seam: true))
          }
        }
        var back: [PlateNode] = [], front: [PlateNode] = []
        for i in i0..<i1 {
          let a = frames[i], b = frames[i + 1]
          for (v0, v1) in [(-1.0, 0.0), (0, 1)] {
            var sh: [PlateNode] = []
            let q = [e(a, v0), e(b, v0), e(b, v1), e(a, v1)]
            let g = norm(cross(e(a, v1) - e(a, v0), b.p - a.p)), isFront = dot(g, viewDir) > 0
            let lit = dot(isFront ? g : -g, lightDir)
            sh.append(s.fill(q.map(v.p), isFront ? rind : "pith", seam: true))
            let dens = lit < 0.12 ? 3 : lit < 0.4 ? 2 : lit < 0.6 ? 1 : 0
            if o.strip {
              if dens > 0 {
                for j in 1...dens {
                  let w = v0 + (v1 - v0) * Double(j) / Double(dens + 1)
                  sh.append(s.hatch([v.p(e(a, w)), v.p(e(b, w))]))
                }
              }
            } else if isFront {
              // Citrus skin: pores, denser in shade, and the pale cut edge along the piece's rim.
              for j in 0..<(dens + 1) {
                let h =
                  sin(Double(i + 1) * 12.9898 + (v0 + 2) * 78.233 + Double(j) * 37.719) * 43758.5453
                let fu = h - h.rounded(.down), fv = (h * 7.13).truncatingRemainder(dividingBy: 1)
                sh.append(s.dot(v.p(e(fu < 0.5 ? a : b, lerp(v0, v1, 0.12 + 0.76 * abs(fv))))))
              }
              let ev = v0 < 0 ? -1.0 : 1, ew = v0 < 0 ? 0.13 : 0.07
              sh.append(
                s.fill(
                  [e(a, ev), e(b, ev), e(b, ev * (1 - ew)), e(a, ev * (1 - ew))].map(v.p), "pith",
                  seam: true))
            }
            if isFront { front += sh } else { back += sh }
          }
        }
        out += back
        out += front
        for vv in [-1.0, 1] { out.append(s.contour(frames[i0...i1].map { v.p(e($0, vv)) }, 0.85)) }
        if i0 == 0 && o.strip {
          out.append(s.contour([v.p(e(frames[0], -1)), v.p(e(frames[0], 1))], 0.7))
        }
        if i1 == n && o.strip {
          out.append(s.contour([v.p(e(frames[n], -1)), v.p(e(frames[n], 1))], 0.7))
        }
      })
  }
  return out
}

/// Celery: a rounded, ribbed stalk with its wide face to the viewer.
func primStalk(_ frames: [RibbonFrame]) -> [GarnishPrim] {
  func p(_ f: RibbonFrame, _ u: Double) -> V3 { f.p + f.w * (f.hw * u) }
  return (0..<(frames.count - 1)).map { i in
    let a = frames[i], b = frames[i + 1], mid = lerp3(a.p, b.p, 0.5)
    return GarnishPrim(c: mid, depth: dot(mid, viewDir)) { v, s, out in
      func q(_ u0: Double, _ u1: Double) -> [P2] {
        [p(a, u0), p(b, u0), p(b, u1), p(a, u1)].map(v.p)
      }
      func ln(_ u: Double) -> [P2] { [v.p(p(a, u)), v.p(p(b, u))] }
      if s.look == .spot {
        out.append(s.wash(q(-1, 1), a.pale ? "celery-pale" : "celery", join: true))
        out.append(s.halftone(q(0.1, 1)))
        out.append(s.hi(q(-0.65, -0.51)))
        return
      }
      if s.look == .refined {
        let pigment = a.pale ? "celery-pale" : "celery"
        out.append(s.wash(q(1, -1), pigment, join: true))
        out.append(s.wash(q(0.37, 1), pigment, tone: -0.25, join: true))
        var ribs = PathData()
        for u in [-0.74, -0.46, -0.09, 0.37, 0.71] { ribs.add(ln(u)) }
        out.append(s.etch(ribs, pigment, tone: 0.34, width: 0.21))
        out.append(s.edge(ln(1), pigment, width: 0.33))
        out.append(s.edge(ln(-1), pigment, width: 0.33))
        if i == frames.count - 2 {
          out.append(s.edge([v.p(p(b, 1)), v.p(p(b, -1))], pigment, width: 0.43))
        }
        return
      }
      out.append(s.fill(q(1, -1), a.pale ? "celery-pale" : "celery", seam: true))
      out.append(s.fill(q(0.5, 1), a.pale ? "celery" : "celery-shade", seam: true))
      out.append(s.hi(q(-0.5, -0.32)))
      for u in [-0.3, 0.45] { out.append(s.contour(ln(u), 0.35)) }
      out.append(s.hatch(ln(0.78)))
      out.append(s.contour(ln(1), 0.75))
      out.append(s.contour(ln(-1), 0.75))
      if i == 0 { out.append(s.contour([v.p(p(a, 1)), v.p(p(a, -1))], 0.75)) }
      if i == frames.count - 2 { out.append(s.contour([v.p(p(b, 1)), v.p(p(b, -1))], 0.75)) }
    }
  }
}

/// The front half of the liquid's ring around something entering the surface.
func primMeniscus(_ c: V3, _ ea: V3, _ eb: V3, _ ra: Double, _ rb: Double) -> GarnishPrim {
  let m = c + V3(0, 0.001, 0)
  return GarnishPrim(c: m, depth: dot(m, viewDir) + 0.012) { v, s, out in
    let pts = (0...24).map { i -> P2 in
      let a = Double.pi * Double(i) / 24
      return v.p(m + (ea * (ra * cos(a)) + eb * (rb * sin(a))))
    }
    out.append(s.contour(pts, 0.6))
  }
}

/// Samples a straight-ish stem by arc length, with one sample exactly at the waterline so parts
/// split cleanly there.
func stemSamples(_ len: Double, _ n: Int, _ sw: Double) -> [Double] {
  var ss = (0...n).map { len * Double($0) / Double(n) }
  if sw > 0 && sw < len {
    ss.append(sw)
    ss.sort()
  }
  var out: [Double] = []
  for (i, v) in ss.enumerated() where i == 0 || v - ss[i - 1] > 1e-4 { out.append(v) }
  return out
}

struct WheelOptions {
  var citrus: String
  var c: V3
  var r: Double
  var yaw: Double
  var d: Double
}

func primWheel(_ w: WheelOptions) -> GarnishPrim {
  GarnishPrim(c: w.c, depth: dot(w.c, viewDir)) { v, s, o in
    let ex = V3(cos(w.yaw), 0, -sin(w.yaw)), ey = V3(0, 1, 0), n = V3(sin(w.yaw), 0, cos(w.yaw))
    func pt(_ c: V3, _ rho: Double, _ a: Double) -> V3 {
      c + (ex * (rho * cos(a)) + ey * (rho * sin(a)))
    }
    func circ(_ c: V3, _ rho: Double, _ k: Int = 72) -> [P2] {
      (0..<k).map { v.p(pt(c, rho, tau * Double($0) / Double(k))) }
    }
    let back = w.c - n * w.d, rind = "rind-" + w.citrus, flesh = "flesh-" + w.citrus
    o.append(s.fill(circ(back, w.r), rind))
    for k in 0..<40 {
      let a = tau * Double(k) / 40
      o.append(s.hatch([v.p(pt(w.c, w.r, a)), v.p(pt(back, w.r, a))]))
    }
    o.append(s.contour(circ(back, w.r), closed: true, 0.8))
    o.append(s.fill(circ(w.c, w.r), rind))
    for k in 0..<30 {
      let a = tau * Double(k) / 30 + 0.1, rr = w.r * (0.93 + 0.05 * Double((k * 7) % 3) / 2)
      o.append(s.dot(v.p(pt(w.c, rr, a))))
    }
    o.append(s.fill(circ(w.c, w.r * 0.88), "pith"))
    let kk = 10
    for k in 0..<kk {
      let a0 = tau * Double(k) / Double(kk) + 0.06, a1 = tau * Double(k + 1) / Double(kk) - 0.06
      let am = (a0 + a1) / 2
      var wp = [v.p(pt(w.c, w.r * 0.1, am))]
      for i in 0...10 { wp.append(v.p(pt(w.c, w.r * 0.8, lerp(a0, a1, Double(i) / 10)))) }
      o.append(s.fill(wp, flesh))
      for f in [0.28, 0.5, 0.72] {
        let a = lerp(a0, a1, f)
        o.append(s.hatch([v.p(pt(w.c, w.r * 0.3, lerp(am, a, 0.5))), v.p(pt(w.c, w.r * 0.74, a))]))
      }
      o.append(s.contour(wp, closed: true, 0.45))
    }
    o.append(s.contour(circ(w.c, w.r * 0.88), closed: true, 0.4))
    o.append(s.contour(circ(w.c, w.r), closed: true, 1))
  }
}

/// A thin citrus cross-section, with a notch in the lower edge that fits over the rim.
func refinedWheel(_ w: WheelOptions, seed: UInt32) -> GarnishPrim {
  let ex = V3(cos(w.yaw), 0, -sin(w.yaw))
  let upright = V3(0, 1, 0)
  let exTilted = ex * cos(0.23) + upright * sin(0.23)
  let ey = upright * cos(0.23) - ex * sin(0.23)
  let back = w.c - cross(exTilted, ey) * w.d
  let slit = -.pi / 2 - 0.13
  let rind = "rind-" + w.citrus, flesh = "flesh-" + w.citrus
  return GarnishPrim(c: w.c, depth: dot(w.c, viewDir)) { v, s, out in
    func point(_ c: V3, _ r: Double, _ a: Double) -> P2 {
      v.p(c + (exTilted * cos(a) + ey * sin(a)) * (r * w.r))
    }
    func face(_ c: V3, _ r: Double) -> [P2] {
      let opening = 0.11
      return (0...48).map { point(c, r, slit + lerp(opening, tau - opening, Double($0) / 48)) }
        + [point(c, 0.5, slit)]
    }

    let skin = face(w.c, 1), underside = face(back, 1)
    out.append(s.wash(underside, rind, tone: -0.29))
    out.append(s.edge(underside, rind, closed: true, width: 0.29))
    var skinMarks = PathData()
    for i in 0..<42 {
      let a = slit + lerp(0.13, tau - 0.13, Double(i) / 41)
      skinMarks.add([point(back, 0.985, a), point(w.c, 1, a)])
    }
    out.append(s.etch(skinMarks, rind, tone: 0.35, width: 0.23))
    out.append(s.wash(skin, rind))
    out.append(s.wash(face(w.c, 0.94), "pith", tone: -0.14))
    out.append(s.wash(face(w.c, 0.88), flesh, tone: 0.06))

    var random = SeededRandom(seed: seed)
    let count = 10
    let first = slit + 0.22
    let step = tau / Double(count)
    let angles = (0..<count).map { first + Double($0) * step + (random.next() - 0.5) * 0.14 }
    var membranes = PathData(), vesicles = PathData(), pulp = PathData(), pores = PathData()
    for i in angles.indices {
      let a = angles[i], next = i < count - 1 ? angles[i + 1] : first + tau
      membranes.add([
        point(w.c, 0.11, a - 0.16), point(w.c, 0.30, a + 0.015),
        point(w.c, 0.65, a - 0.014), point(w.c, 0.88, a),
      ])
      for j in 0..<18 {
        let r = 0.20 + random.next().squareRoot() * 0.64
        let b = lerp(a + 0.09, next - 0.09, random.next())
        if r > 0.44 && abs(b - slit - tau) < 0.13 { continue }
        if j.isMultiple(of: 3) {
          pulp.addDot(point(w.c, r, b))
        } else {
          vesicles.add([
            point(w.c, r - 0.032, b), point(w.c, r + 0.026, b + (random.next() - 0.5) * 0.052),
          ])
        }
      }
      for _ in 0..<4 {
        let b = lerp(a, next, random.next())
        if abs(b - slit - tau) >= 0.13 { pores.addDot(point(w.c, 0.965, b)) }
      }
    }
    out.append(s.etch(vesicles, flesh, tone: 0.49, width: 0.23))
    out.append(s.etch(pulp, flesh, tone: -0.47, width: 0.38))
    out.append(s.etch(membranes, flesh, tone: 0.61, width: 0.38))
    out.append(
      s.wash(
        ellipsePoints(point(w.c, 0, 0), w.r * v.s * 0.075, w.r * v.s * 0.1, 0, 12),
        "pith", tone: -0.10))
    out.append(s.etch(pores, rind, tone: -0.34, width: 0.36))
    out.append(s.edge(skin, rind, closed: true))
  }
}

struct WedgeOptions {
  var c: V3
  var ex: V3
  var ey: V3
  var n: V3
  var a: Double
  var b: Double
  var d: Double
  var citrus: String
  /// Clips the wedge to one side of the slit, as fractions of `a`.
  var xr = (-1.0, 1.0)
  /// The part's centre for depth sorting and classification, when it isn't `c`.
  var cc: V3? = nil
}

/// A lengthwise citrus wedge: half-ellipse cut face, rind behind.
func primWedge(_ w: WedgeOptions) -> GarnishPrim {
  let lo = w.xr.0 * w.a, hi = w.xr.1 * w.a
  let c = w.cc ?? w.c + (w.ex * ((lo + hi) / 2) + w.ey * (w.b * 0.3))
  return GarnishPrim(c: c, depth: dot(w.c, viewDir) + 0.02) { v, s, o in
    func at(_ cc: V3, _ x: Double, _ y: Double) -> P2 { v.p(cc + (w.ex * x + w.ey * y)) }
    func yOf(_ x: Double, _ sx: Double, _ sy: Double) -> Double {
      let q = x / (w.a * sx)
      return w.b * sy * max(0, 1 - q * q).squareRoot()
    }
    func span(_ sx: Double) -> (Double, Double) { (max(lo, -w.a * sx), min(hi, w.a * sx)) }
    func arc(_ cc: V3, _ sx: Double, _ sy: Double, _ k: Int = 40) -> [P2] {
      let (x0, x1) = span(sx)
      if x1 <= x0 { return [] }
      return (0...k).map { i in
        let x = lerp(x0, x1, Double(i) / Double(k))
        return at(cc, x, yOf(x, sx, sy))
      }
    }
    func shape(_ cc: V3, _ sx: Double, _ sy: Double) -> [P2] {
      let a = arc(cc, sx, sy), (x0, x1) = span(sx)
      return a.isEmpty ? a : a + [at(cc, x1, 0), at(cc, x0, 0)]
    }
    func base(_ cc: V3, _ sx: Double) -> [P2] {
      let (x0, x1) = span(sx)
      return [at(cc, x0, 0), at(cc, x1, 0)]
    }
    func inX(_ x: Double) -> Bool { x >= lo - 1e-9 && x <= hi + 1e-9 }
    let back = w.c - w.n * w.d, rind = "rind-" + w.citrus, flesh = "flesh-" + w.citrus
    if s.look == .refined {
      let outer = shape(w.c, 1, 1), skin = shape(back, 1, 1)
      o.append(s.wash(skin, rind, tone: -0.3))
      var cuts = PathData()
      for i in 0...27 {
        let x = w.a * lerp(-0.98, 0.98, Double(i) / 27)
        guard inX(x) else { continue }
        let y = yOf(x, 1, 1)
        cuts.add([at(back, x, y), at(w.c, x, y)])
      }
      o.append(s.etch(cuts, rind, tone: 0.34, width: 0.26))
      o.append(s.wash(outer, rind))
      o.append(s.wash(shape(w.c, 0.96, 0.94), "pith", tone: -0.13))
      o.append(s.wash(shape(w.c, 0.91, 0.86), flesh))
      var random = SeededRandom(seed: plateHash(w.citrus))
      var membranes = PathData(), pores = PathData(), vesicles = PathData()
      for i in 0..<32 {
        let x = w.a * lerp(-0.86, 0.86, (Double(i) + random.next()) / 32)
        let x1 = x * 0.92
        guard inX(x), inX(x1) else { continue }
        let y = yOf(x, 0.91, 0.86)
        if i % 5 == 2 { membranes.add([at(w.c, x1, 0), at(w.c, x, y)]) }
        for _ in 0..<4 {
          let q = 0.15 + random.next() * 0.78
          vesicles.add([at(w.c, lerp(x1, x, q), y * q), at(w.c, x, y * (q + 0.06))])
        }
        pores.addDot(at(w.c, x, yOf(x, 1, 0.977)))
      }
      o.append(s.etch(vesicles, flesh, tone: 0.28, width: 0.22))
      o.append(s.etch(membranes, flesh, tone: 0.5, width: 0.32))
      o.append(s.etch(pores, rind, tone: -0.35, width: 0.33))
      o.append(s.edge(outer, rind, closed: true))
      return
    }
    o.append(s.fill(shape(back, 1, 1), rind))
    for k in 0...28 {
      let x = w.a * (-1 + 2 * Double(k) / 28)
      if !inX(x) { continue }
      let y = yOf(x, 1, 1)
      o.append(s.hatch([at(w.c, x, y), at(back, x, y)]))
    }
    o.append(s.contour(arc(back, 1, 1), 0.8))
    for k in 0..<26 {
      let x = w.a * (-0.95 + 1.9 * (Double(k) * 0.618).truncatingRemainder(dividingBy: 1))
      if !inX(x) { continue }
      o.append(s.dot(at(back, x, 0.985 * yOf(x, 1, 1) + 0.002)))
    }
    o.append(s.fill(shape(w.c, 1, 1), rind))
    o.append(s.fill(shape(w.c, 0.96, 0.9), "pith"))
    o.append(s.fill(shape(w.c, 0.9, 0.8), flesh))
    for k in [0.38, 0.64] {
      let a = arc(w.c, 0.9 * (0.45 + k * 0.55), 0.8 * k, 30)
      o.append(s.contour(a.count > 2 ? Array(a[1..<(a.count - 1)]) : [], 0.4))
    }
    for i in 1..<15 {
      let x = w.a * (-0.8 + 1.6 * Double(i) / 15)
      if !inX(x) || !inX(x * 0.92) { continue }
      let q = x / (0.9 * w.a), y2 = 0.74 * w.b * max(0, 1 - q * q).squareRoot()
      o.append(s.hatch([at(w.c, x * 0.92, 0.08 * w.b), at(w.c, x, y2)]))
    }
    o.append(
      s.tline(
        [
          at(w.c, clamp(-0.86 * w.a, lo, hi), 0.03 * w.b),
          at(w.c, clamp(0.86 * w.a, lo, hi), 0.03 * w.b),
        ],
        "pith", 1.6))
    o.append(s.contour(arc(w.c, 0.9, 0.8), 0.45))
    o.append(s.contour(base(w.c, 0.9), 0.45))
    o.append(s.contour(arc(w.c, 1, 1), 1))
    o.append(s.contour(base(w.c, 1), 1))
  }
}

// MARK: - Builders: place a garnish on a drink

private struct Pose {
  var b: V3
  var up: V3
  var side: V3
  var length: Double
  var mode: Mode
  enum Mode { case lean, float, tuck }
}

// swift-format-ignore: long but mirrors the JS builder one branch per garnish
func buildGarnish(_ m: DrinkModel, _ name: PlateGarnish) -> [GarnishPrim] {
  let g = m.glass, refined = m.garnishLook != .classic
  if refined, let parts = servingGarnish(m, name) { return parts }
  var prims: [GarnishPrim] = []

  func pickWith(_ fruits: [(t: Double, ball: BallOptions)]) {
    let p =
      refined
      ? V3(-g.rimR * 0.91, g.rimY + 0.006, g.rimR * 0.42)
      : V3(-(g.rimR + g.t * 0.5), g.rimY + 0.006, 0.02)
    let by =
      refined
      ? max(g.floorY + 0.035, m.fillY - 0.14)
      : g.floorY + (m.fillY - g.floorY) * 0.24
    let b = V3(g.rAt(by) * (refined ? 0.38 : 0.3), by, refined ? 0.022 : 0.03)
    let d = norm(b - p), a = p - d * (refined ? 0.09 : 0.075)
    func seg(_ t: Double) -> V3 { lerp3(a, b, t) }
    for i in 0..<20 {
      prims.append(primStick(seg(Double(i) / 20), seg(Double(i + 1) / 20), 0.0042, "brass", -0.02))
    }
    prims.append(
      primBall(BallOptions(c: a, b: refined ? 0.009 : 0.016, col: "brass", w: 0.8)))
    for f in fruits {
      var o = f.ball
      o.c = lerp3(p, b, f.t)
      o.dir = d
      prims.append(primBall(o))
    }
    m.grow(a.y + 0.03, abs(a.x) + 0.03)
  }
  // A point low against the inner wall at angle th, leaning on it.
  func tucked(_ th: Double, _ len: Double, _ top: Double) -> (b: V3, up: V3, side: V3) {
    let up = norm(V3(cos(th) * 0.16, 1, sin(th) * 0.16)),
      by = max(g.floorY + 0.02, top - len * up.y)
    let r = min(g.rAt(by), g.rAt(min(top, g.rimY))) * 0.72
    return (V3(r * cos(th), by, r * sin(th)), up, V3(-sin(th), 0, cos(th)))
  }
  // Where a citrus peel sits depends on the drink: floating flat on an ice-free drink, leaning on
  // a big block or sphere, or tucked between cubes / crushed ice and the wall.
  func citrusPose(_ len: Double, _ th: Double, _ lift: Double) -> Pose {
    var len = len
    let er = V3(cos(th), 0, sin(th)), et = V3(-sin(th), 0, cos(th))
    let ice = m.spec.ice
    if (ice == .block && !m.ice.isEmpty) || (ice == .sphere && !m.spheres.isEmpty) {
      var rc: Double, yc: Double
      if ice == .block, case .cube(_, let size, _) = m.ice[0] {
        rc = size.x * 0.56
        yc = m.iceTop! - 0.015
      } else {
        let sp = m.spheres[0]
        yc = sp.c.y + sp.r * 0.45
        rc = sp.r * 0.9 + 0.012
      }
      let lean = 0.38, up = norm(er * -sin(lean) + V3(0, cos(lean), 0)),
        touch = er * rc + V3(0, yc, 0)
      var b = touch - up * (len - 0.045)
      if b.y < g.floorY + 0.012 {
        let cut = (g.floorY + 0.012 - b.y) / up.y
        b = b + up * cut
        len -= cut
      }
      return Pose(b: b, up: up, side: -et, length: len, mode: .lean)
    }
    if ice == .none || m.iceTop == nil {
      let surf = m.foam?.y1 ?? m.fillY, r = g.rAt(surf), cr = r * 0.22
      let c = V3(cr * cos(0.7), surf + lift, cr * sin(0.7))
      len = min(len, 2 * (r * 0.9 - cr))
      let up = norm(V3(1, -0.06, 0.28))
      return Pose(
        b: c - up * (len / 2), up: up, side: norm(cross(up, V3(0, 1, 0))), length: len, mode: .float
      )
    }
    let t = tucked(th, len, g.rimY + 0.06)
    return Pose(b: t.b, up: t.up, side: t.side, length: len, mode: .tuck)
  }
  func tilted(_ t: Pose, _ k: Double) -> Pose {
    var t = t
    let up = t.mode == .tuck ? norm(t.up + t.side * k) : t.up
    t.side = norm(t.side - up * dot(t.side, up))
    t.up = up
    return t
  }
  let bigIce = m.spec.ice == .block || m.spec.ice == .sphere

  switch name {
  case .peel:  // a wide orange peel, curled
    let t = tilted(
      citrusPose(
        clamp(g.rimR * 0.75, 0.15, 0.22), bigIce ? 1.15 : 0.55,
        refined ? 0.025 : 0.008), -0.45)
    let fl = t.mode == .float
    prims += primPeel(
      PeelOptions(
        b: t.b, up: t.up, side: t.side, length: t.length, w: t.length * 0.25, strip: false,
        twist: refined ? 1.05 : fl ? 0.15 : 0.8, curl: fl ? 0.8 : 0.95,
        bend: refined ? 0.19 : fl ? 0 : 0.06, citrus: "orange", thick: refined ? 0.006 : 0.008),
      look: m.garnishLook)
    m.grow(g.rimY + 0.09)
  case .twist:  // a lemon corkscrew
    var t = tilted(
      citrusPose(
        clamp(g.rimR * 0.6, 0.13, 0.18), bigIce ? 1.9 : 2.2,
        refined ? 0.033 : -0.004), 0.35)
    if refined && t.mode == .float {
      t.b += V3(g.rimR * 0.24, 0.006, -g.rimR * 0.25)
    }
    prims += primPeel(
      PeelOptions(
        b: t.b, up: t.up, side: t.side, length: t.length, w: refined ? 0.014 : 0.017,
        strip: true, curl: refined ? 0.36 : 0, citrus: "lemon",
        thick: refined ? 0.0042 : 0.003, helix: (refined ? 0.028 : 0.024, 1.35 * t.length / 0.16)),
      look: m.garnishLook)
    m.grow(g.rimY + 0.09)
  case .wheelOrange, .wheelLemon, .wheelLime, .wheelGrapefruit:
    if refined {
      let r = clamp(g.rimR * 0.34, 0.074, 0.112)
      let c = V3(g.rimR * 0.94, g.rimY + r * 0.40, g.rimR * 0.38)
      let wheel = WheelOptions(citrus: name.citrus, c: c, r: r, yaw: 0.91, d: 0.012)
      prims.append(refinedWheel(wheel, seed: plateHash(m.spec.seedName + name.rawValue)))
      m.grow(c.y + r + 0.01, c.x + r * 0.66 + 0.015)
      break
    }
    let r = clamp(g.rimR * 0.44, 0.1, 0.14)
    let w = WheelOptions(
      citrus: name.citrus, c: V3(g.rimR + g.t / 2, g.rimY - 0.012, 0), r: r, yaw: -0.5, d: 0.02)
    prims.append(primWheel(w))
    m.grow(w.c.y + r + 0.02, w.c.x + r + 0.04)
  case .cherry:
    if refined {
      prims += sprigCherry(m)
    } else {
      pickWith([(0.7, BallOptions(c: .zero, b: 0.04, col: "cherry", dimple: true))])
    }
  case .olives:
    let positions = refined ? [0.47, 0.63, 0.79] : [0.46, 0.63, 0.8]
    pickWith(
      positions.enumerated().map { index, position in
        (
          position,
          BallOptions(
            c: .zero, a: refined ? 0.042 : 0.05, b: refined ? 0.032 : 0.038,
            col: "olive", pimento: !refined || index == 0)
        )
      })
  case .onions:
    // Pearl onions: rounder and paler than olives, no pimento.
    let positions = refined ? [0.5, 0.66, 0.82] : [0.48, 0.65, 0.82]
    pickWith(positions.map { ($0, BallOptions(c: .zero, b: refined ? 0.03 : 0.035, col: "onion")) })
  case .berry:
    let rest = max(m.fillY, m.iceTop ?? 0)
    // On foam the fruit rests above the liquid. Among chips it settles into the ice.
    let height = m.foam.map { $0.y1 + 0.039 } ?? (rest - 0.008)
    let c =
      refined
      ? V3(-g.rimR * 0.29, height, g.rimR * (m.foam == nil ? 0.34 : -0.12))
      : V3(-g.rAt(m.fillY) * 0.25, min(rest, g.rimY + 0.02) + 0.03, g.rAt(m.fillY) * 0.25)
    let n = 34
    for i in 0..<n {
      let yy = 1 - 2 * (Double(i) + 0.5) / Double(n), rr = (1 - yy * yy).squareRoot(),
        a = Double(i) * 2.39996
      prims.append(
        primBall(
          BallOptions(
            c: c + V3(0.03 * rr * cos(a), 0.037 * yy, 0.03 * rr * sin(a)) * (refined ? 1.31 : 1),
            b: refined ? 0.017 : 0.0135, col: "berry",
            w: 0.7)))
    }
    m.grow(c.y + (refined ? 0.075 : 0.06))
  case .mint:  // Short tops bunched together, stems down in the drink
    let hb = herbBase(m, 0.075), face = norm(V3(0, 0.5, 0.87)),
      ctr = V3(
        -hb.r * (refined ? 0.32 : 0.22),
        hb.y,
        refined ? -hb.r * 0.20 : -hb.r * 0.3)
    let sprays =
      refined
      ? [(0.58, 0.241, 0.0), (2.38, 0.286, 1), (4.2, 0.202, 2), (3.5, 0.167, 3)]
      : [(0.6, 0.12, 0.0), (2.5, 0.1, 1), (4.4, 0.105, 2)]
    for (ak, len, k) in sprays {
      let up = norm(
        refined
          ? V3(0.42 * cos(ak) - 0.11, 1, 0.36 * sin(ak)) : V3(0.32 * cos(ak), 1, 0.32 * sin(ak)))
      let base = ctr + V3(0.012 * cos(ak), 0, 0.012 * sin(ak))
      func s0(_ s: Double) -> V3 { base + up * s }
      let start = refined ? min(0, (hb.y - base.y) / up.y) : 0
      let ss = stemSamples(len - start, 8, (m.fillY - base.y) / up.y - start)
      for i in 0..<(ss.count - 1) {
        prims.append(primStick(s0(start + ss[i]), s0(start + ss[i + 1]), 0.0034, "stem", -0.004))
      }
      func leafAt(
        _ s: Double, _ phi: Double, _ el: Double, _ l: Double, _ fold: Double, _ curl: Double
      ) {
        let o3 = V3(cos(phi), 0, sin(phi)), out = norm(o3 - up * dot(o3, up))
        let u = norm(out * cos(el) + up * sin(el))
        let bearing = refined ? V3(cos(phi + 1.4) * 0.55, sin(phi) * 0.32, cos(phi) * 0.24) : .zero
        var nt = norm(up * 0.55 + face * 0.85 + bearing)
        nt = norm(nt - u * dot(nt, u))
        let pet = s0(s) + u * 0.01
        prims.append(primStick(s0(s), pet, 0.0026, "stem", 0.001))
        let bend = (refined ? 0.15 : 0.06) * (m.rand.next() - 0.5)
        prims.append(
          primLeaf(
            LeafOptions(
              b: pet, u: u, v: cross(nt, u), length: l,
              w: l * (refined ? 0.29 : 0.54),
              shape: .mint, col: "leaf",
              shade: "leaf-shade", under: "leaf-under", curl: curl, bend: bend, fold: fold,
              teeth: refined ? (8, 0.24) : (9, 0.12), quiet: true)))
      }
      let p0 = ak + 0.4 + k * 0.7
      if refined {
        // A lower pair of broad leaves conceals the cut stems at the ice.
        if k == 0 || k == 2 {
          leafAt(0.081, p0 - 0.42, 0.27, 0.181, 0.37, -0.16)
          leafAt(0.086, p0 + 2.96, 0.48, 0.156, 0.19, -0.24)
        }
        leafAt(len - 0.11, p0, 0.47, len * 0.68, 0.33, -0.11)
        leafAt(len - 0.10, p0 + .pi, 0.36, len * 0.78, 0.45, -0.13)
        leafAt(len - 0.056, p0 + 1.6, 0.77, len * 0.65, 0.33, -0.15)
        leafAt(len - 0.041, p0 - 1.6, 0.62, len * 0.57, 0.33, -0.19)
        leafAt(len - 0.02, p0, 0.97, len * 0.47, 0.29, -0.06)
        leafAt(len, p0 + .pi, 0.80, len * 0.37, 0.35, 0.03)
      } else {
        leafAt(len - 0.05, p0, 0.2, 0.092, 0.32, -0.28)
        leafAt(len - 0.05, p0 + .pi, 0.2, 0.086, 0.32, -0.28)
        leafAt(len - 0.016, p0 + 1.5, 0.75, 0.06, 0.48, -0.12)
        leafAt(len - 0.016, p0 + 1.5 + .pi, 0.75, 0.056, 0.48, -0.12)
        leafAt(len, p0, 1.3, 0.03, 0.85, 0)
        leafAt(len, p0 + .pi, 1.3, 0.027, 0.85, 0)
      }
    }
    m.grow(ctr.y + (refined ? 0.403 : 0.2), hb.r + 0.1)
  case .rosemary:  // two short tips, mostly in the drink
    let hb = herbBase(m, 0.07), ctr = V3(-hb.r * 0.2, hb.y, -hb.r * 0.32)
    for (ak, len) in [(0.3, 0.17), (2.6, 0.15)] {
      let up = norm(V3(0.28 * cos(ak), 1, 0.2 * sin(ak))),
        base = ctr + V3(0.01 * cos(ak), 0, 0.01 * sin(ak))
      func s0(_ s: Double) -> V3 { base + up * s }
      let ss = stemSamples(len, 8, (m.fillY - base.y) / up.y)
      for i in 0..<(ss.count - 1) {
        prims.append(primStick(s0(ss[i]), s0(ss[i + 1]), 0.003, "wood", -0.004))
      }
      var phi = ak, s = len * 0.3
      while s < len - 0.003 {
        let o3 = V3(cos(phi), 0, sin(phi)), out = norm(o3 - up * dot(o3, up))
        let u = norm(out * 0.72 + up * 0.7), side = norm(cross(up, out)),
          v = norm(side - u * dot(side, u))
        let q = s / len
        prims.append(
          primLeaf(
            LeafOptions(
              b: s0(s), u: u, v: v, length: 0.04 * (1 - 0.45 * q * q * q), w: 0.0055,
              shape: .needle,
              col: "rosemary", under: "leaf-under", curl: 0.05)))
        phi += 2.4
        s += 0.0068
      }
    }
    m.grow(hb.y + 0.2, hb.r + 0.06)
  case .anise:
    let top = m.iceTop ?? m.fillY, c = V3(0.02, top + 0.012, 0.05), nrm = norm(V3(0.1, 0.7, 0.7))
    let e1 = norm(cross(V3(0, 0, 1), nrm)), e2 = cross(nrm, e1)
    for k in 0..<8 {
      let a = tau * Double(k) / 8 + 0.2, u = e1 * cos(a) + e2 * sin(a), v = cross(nrm, u)
      let length = refined ? 0.068 + 0.005 * sin(Double(k) * 2.39) : 0.054
      prims.append(
        primLeaf(
          LeafOptions(
            b: c + u * 0.006, u: u, v: v, length: length, w: refined ? 0.012 : 0.018,
            shape: .pod, col: "anise", under: "anise", curl: 0.12,
            fold: refined ? -0.36 : 0, bias: 0.001)))
      if k % 2 == 0 {
        prims.append(
          primBall(
            BallOptions(
              c: (c + u * 0.033) + nrm * 0.007, a: refined ? 0.009 : 0.011,
              b: refined ? 0.005 : 0.008, dir: u, col: "seed", w: 0.6, bias: 0.01)))
      }
    }
    prims.append(
      primBall(BallOptions(c: c + nrm * 0.004, b: 0.008, col: "anise", w: 0.7, bias: 0.02)))
    m.grow(c.y + (refined ? 0.08 : 0.06))
  case .wedgeLime, .wedgeLemon, .wedgeOrange, .wedgeGrapefruit:  // slit onto the rim, cut face out
    let th = 0.32, er = V3(cos(th), 0, sin(th)), et = V3(-sin(th), 0, cos(th))
    let a = refined ? clamp(g.rimR * 0.39, 0.077, 0.11) : clamp(g.rimR * 0.5, 0.09, 0.13)
    let b = a * 0.62
    let ex = norm(er + V3(0, 0.1, 0)), ey = norm(cross(et, ex))
    let c = er * (g.rimR + g.t * 0.5) + V3(0, g.rimY - b * 0.22, 0)
    let w = WedgeOptions(
      c: c, ex: ex, ey: ey, n: et, a: a, b: b, d: refined ? 0.019 : 0.026,
      citrus: name.citrus)
    var left = w
    left.xr = (-1, 0)
    left.cc = er * (g.rimR - a * 0.45) + V3(0, g.rimY - 0.01, 0)
    var right = w
    right.xr = (0, 1)
    prims.append(primWedge(left))
    prims.append(primWedge(right))
    m.grow(c.y + b + 0.03, abs(c.x) + a + 0.03)
  case .celery:
    let hw0 = 0.027, th = -2.2, rc = g.rimR - hw0 * 1.2
    let r2 = g.rAt(g.floorY + 0.02)
    let base = V3(r2 * 0.1, g.floorY + 0.018, r2 * -0.15),
      rest = V3(rc * cos(th), g.rimY, rc * sin(th))
    let up = norm(rest - base), len = hypot3(rest - base) + (refined ? 0.19 : 0.1),
      face = V3(0, 0.3, 0.95)
    let side0 = norm(cross(up, face))
    func at(_ s: Double) -> V3 {
      let k = max(0, (s - len + 0.1) / 0.1)
      return (base + up * s) + side0 * (-0.01 * k * k)
    }
    let ss = stemSamples(len, 44, (m.fillY - base.y) / up.y), pts = ss.map(at)
    var fr = makeRibbon(pts, V3(1, 0, 0.3), hw0, 1)
    for i in fr.indices {
      let u = ss[i] / len
      fr[i].hw = hw0 * (1 - 0.3 * u * u)
      fr[i].pale = u < 0.5
    }
    prims += primStalk(fr)
    if let wi = ss.firstIndex(where: { abs(base.y + up.y * $0 - m.fillY) < 1e-6 }), wi > 0 {
      let f = fr[wi]
      func hz(_ v: V3) -> V3 { norm(V3(v.x, 0, v.z)) }
      prims.append(primMeniscus(f.p, hz(f.w), hz(f.n), f.hw * 1.12, f.hw * 0.55))
    }
    let tip = pts[pts.count - 1]
    if refined {
      // A few lobed leaves on the celery heart.
      for (lean, length) in [(-0.46, 0.105), (0.25, 0.13), (0.89, 0.092)] {
        let u = norm(up + side0 * lean)
        let start = tip - up * (length * 0.55)
        prims.append(
          primLeaf(
            LeafOptions(
              b: start, u: u, v: norm(cross(face, u)), length: length,
              w: 0.022, shape: .celery, col: "celery", shade: "stem", under: "leaf-under",
              curl: -0.24, fold: 0.41, teeth: (5, 0.26))))
      }
    }
    m.grow(tip.y + (refined ? 0.088 : 0.04), abs(tip.x) + 0.06)
  case .beans:
    let y = (m.foam?.y1 ?? m.fillY) + 0.008
    let beans =
      refined
      ? [(-0.031, 0.01, 0.6), (0.009, 0.135, -0.35), (0.041, -0.043, -0.7)]
      : [(-0.075, 0.03, 0.3), (0, 0.07, -0.25), (0.075, 0.03, 0.9)]
    for (x, z, a) in beans {
      prims.append(
        primBall(
          BallOptions(
            c: V3(x, y, z), a: 0.024, b: 0.016, dir: V3(cos(a), 0, sin(a)), col: "bean",
            groove: true, w: 0.8)))
    }
  }
  return prims
}

private func herbBase(_ m: DrinkModel, _ depth: Double) -> (y: Double, r: Double) {
  let g = m.glass
  let rest = max(m.fillY, min(m.iceTop ?? 0, g.rimY)), r = g.rAt(min(rest, g.rimY))
  return (rest - depth, r)
}
