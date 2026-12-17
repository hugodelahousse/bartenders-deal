import Foundation

extension Painter {
  /// Keep the screen in register with the glass, even across adjacent folds of peel or leaf.
  func halftone(_ points: [P2], dense: Bool = false) -> PlateNode {
    .path(
      PathData(points, closed: true),
      paint(fill: .ref(id + (dense ? "d1" : "d2")), fillOpacity: 0.78))
  }

  /// One spot and a crescent of overprint. Small parts (berry drupelets, seeds, pick)
  /// keep their silhouette without a separate outline or catchlight.
  func spotFruit(
    _ o: BallOptions, body: [P2], c: P2, rx: Double, ry: Double, angle: Double,
    into out: inout [PlateNode]
  ) {
    func at(_ x: Double, _ y: Double) -> P2 {
      c + P2(x * rx * cos(angle) - y * ry * sin(angle), x * rx * sin(angle) + y * ry * cos(angle))
    }
    let tone = o.col == "berry" ? 0.12 * sin(o.c.x * 118 + o.c.y * 74) : 0
    out.append(wash(body, o.col, tone: tone))
    if min(rx, ry) > 2 {
      let shade =
        (0...20).map { i -> P2 in
          let a = lerp(-0.84, 2.64, Double(i) / 20)
          return at(cos(a), sin(a))
        }
        + (0...20).map { i -> P2 in
          let a = lerp(2.32, -0.58, Double(i) / 20)
          return at(0.92 * cos(a) - 0.22, 0.85 * sin(a) - 0.24)
        }
      out.append(wash(shade, o.col, tone: -0.52))
      out.append(halftone(shade))
    }
    if o.pimento {
      out.append(wash(ellipsePoints(at(-0.68, -0.03), rx * 0.18, ry * 0.32, angle, 14), "pimento"))
    }
    if o.groove {
      out.append(
        etch(
          PathData([at(-0.9, 0), at(-0.32, -0.16), at(0.32, 0.12), at(0.9, 0)]),
          o.col, tone: 0.53, width: 0.48))
    }
  }
}

private func garnishSurface(_ m: DrinkModel) -> Double {
  // A broad garnish settles between the chips, below the highest point of the mound.
  if let bed = m.crushed { return bed.top + 0.18 * bed.h }
  return max(m.foam?.y1 ?? m.fillY, m.iceTop ?? m.fillY)
}

/// Group paired garnishes around a single point of contact with the glass.
func servingGarnish(_ m: DrinkModel, _ name: PlateGarnish) -> [GarnishPrim]? {
  let g = m.glass, garnishes = m.spec.garnish
  let flag = garnishes.contains(.wheelOrange) && garnishes.contains(.cherry)
  switch name {
  case .wheelOrange, .wheelLime, .wheelGrapefruit, .wheelLemon,
    .wedgeOrange, .wedgeLime, .wedgeGrapefruit, .wedgeLemon:
    let lime = name == .wheelLime || name == .wedgeLime
    if lime && m.spec.ice != .none {
      var pieces = [citrusSlice(m, name, .onIce)]
      if m.spec.hasMuddledMint && !m.opaque {
        pieces.append(citrusSlice(m, name, .muddled))
        pieces += muddledMint(m)
      }
      return pieces
    }
    if name == .wheelOrange {
      if flag { return [citrusSlice(m, name, .flag)] }
      if m.crushed == nil && m.iceTop != nil && m.fillY > g.floorY {
        return [citrusSlice(m, name, .tucked)]
      }
    }
    return [citrusSlice(m, name, .rim)]
  case .twist where garnishes.contains(.olives) && m.spec.glass == .martini:
    // The Dry Martini's lemon oil is expressed over the glass, leaving the olive pick.
    return []
  case .twist, .peel:
    let lemon = name == .twist
    // A curled strip of zest lying across the drink.
    let height = garnishSurface(m)
    let length = min(0.34, g.rAt(m.fillY) * 1.18)
    let up = norm(V3(1, 0.04, 0.29))
    let offset = garnishes.contains(.cherry) ? 0.32 : 0.09
    let start = V3(g.rimR * offset, height + 0.013, -g.rimR * 0.07) - up * (length * 0.5)
    let width = min(0.036, length * (lemon ? 0.074 : 0.15))
    m.grow(height + 0.11)
    return primPeel(
      PeelOptions(
        b: start, up: up, side: norm(cross(up, V3(0, 0, 1))), length: length,
        w: width, strip: true, twist: lemon ? 5.9 : 2.14,
        curl: 0.34, bend: 0.12, citrus: lemon ? "lemon" : "orange"), look: .spot)
  case .mint where m.spec.ice == .none:
    // On a drink served up, a small sprig lies on the surface.
    let base = V3(-g.rimR * 0.22, (m.foam?.y1 ?? m.fillY) + 0.008, -0.032)
    return [(-1.0, 0.23, 0.3), (0.55, 0.36, -0.7), (0.89, 0.1, 0.66)].map { x, y, z in
      let u = norm(V3(x, y, z)), w = norm(cross(V3(0, 0.7, 0.7), u))
      return primLeaf(
        LeafOptions(
          b: base, u: u, v: w, length: 0.112, w: 0.034, shape: .mint,
          col: "leaf", shade: "leaf-shade", under: "leaf-under", curl: -0.12, bend: 0.05,
          fold: 0.32, teeth: (7, 0.18)))
    }
  case .cherry:
    let r = g.rimR, size = clamp(r * 0.131, 0.03, 0.049)
    if flag {
      // The pick goes through both pieces and into the ice or foam.
      let surface = garnishSurface(m)
      let c = V3(0.28 * r, surface + size * 0.60, 0.53 * r)
      let axis = norm(V3(0.63, 1, -0.64))
      let head = c + axis * max(size * 3.8, (g.rimY - surface) * 1.36)
      m.grow(head.y + 0.018)
      return [
        primStick(head, c, 0.0026, "brass"),
        primBall(BallOptions(c: head, b: 0.008, col: "brass")), cocktailCherry(c, size),
      ]
    }
    // Rest the pick on the lip. The cherry hangs below the surface of a clear
    // drink, or sits on the pick above an opaque drink or a cap of crushed ice.
    let rest = V3(-r * 0.96, g.rimY + 0.009, 0.27 * r)
    let onTop = m.crushed != nil || m.opacity > 0.65 || m.foam != nil
    let fraction = 0.72
    let endY: Double
    if onTop {
      let fruitY = garnishSurface(m) + 0.4 * size
      endY = rest.y + (fruitY - rest.y) / fraction
    } else {
      // A narrow, tall glass can have more headroom than the usual dip
      // allows. Lower the pick until the cherry itself reaches the liquid.
      let dipped = rest.y + (m.fillY - 0.7 * size - rest.y) / fraction
      endY = max(g.floorY + size, min(m.fillY - 2.75 * size, dipped))
    }
    let end = V3(0.21 * r, endY, onTop ? 0.23 * r : -0.32 * r)
    let tip = rest + norm(rest - end) * 0.074
    let fruit = lerp3(rest, end, fraction)
    m.grow(max(tip.y + 0.032, fruit.y + size), abs(tip.x) + 0.015)
    return [
      primStick(tip, rest, 0.0026, "brass"), primStick(rest, end, 0.0026, "brass", -0.15),
      primBall(BallOptions(c: tip, b: 0.007, col: "brass")), cocktailCherry(fruit, size),
    ]
  default: return nil
  }
}

/// The dark contact shadow leaves one red shoulder visible under the syrup glints.
private func cocktailCherry(_ center: V3, _ size: Double) -> GarnishPrim {
  GarnishPrim(c: center, depth: dot(center, viewDir)) { v, s, out in
    let c = v.p(center), scale = size * v.s
    func p(_ x: Double, _ y: Double) -> P2 { c + P2(x, y) * scale }
    func arc(_ a: Double, _ b: Double) -> [P2] {
      (0...42).map { i in
        let t = lerp(a, b, Double(i) / 42)
        let x = cos(t), y = sin(t)
        let dimple = y < 0 ? 0.14 * exp(-pow((x - 0.21) * 4, 2)) : 0
        return p(x * (1 - 0.055 * y), y * 0.96 + dimple + 0.052 * x)
      }
    }
    out.append(s.wash(arc(0, tau), "cherry", tone: -0.73))
    let shoulder =
      arc(2.48, 5.85) + [
        p(0.54, -0.47), p(0.29, -0.27), p(0.12, 0.04), p(-0.1, 0.23), p(-0.47, 0.36),
        p(-0.74, 0.38),
      ]
    out.append(s.wash(shoulder, "cherry", tone: -0.15))
    out.append(
      s.wash(arc(3.04, 4.81) + [p(-0.3, -0.77), p(-0.51, -0.6), p(-0.85, -0.15)], "cherry"))
    out.append(
      s.wash(arc(0.18, 2.13) + [p(-0.1, 0.76), p(0.4, 0.71), p(0.76, 0.47)], "cherry", tone: -0.51))
    if s.kind == .engraved {
      var lines = PathData()
      for i in 0..<5 {
        let r = 0.90 - Double(i) * 0.105
        lines.add(
          (0...14).map { j in
            let a = lerp(-0.26 + Double(i) * 0.08, 2.35 - Double(i) * 0.14, Double(j) / 14)
            return p(r * cos(a), r * sin(a))
          })
      }
      out.append(s.etch(lines, "cherry", tone: 0.19, width: 0.32))
      out.append(s.edge(arc(0, tau), "cherry", closed: true))
    }
    let gleam = [
      p(-0.74, -0.25), p(-0.68, -0.46), p(-0.56, -0.59), p(-0.39, -0.64), p(-0.48, -0.51),
      p(-0.66, -0.3),
    ]
    out.append(s.wash(gleam, "cherry", tone: 0.86))
    out.append(
      s.wash(
        ellipsePoints(p(-0.22, -0.67), scale * 0.074, scale * 0.046, -0.24, 9), "cherry", tone: 0.64
      ))
    out.append(
      s.wash(
        ellipsePoints(p(0.59, 0.42), scale * 0.12, scale * 0.037, -0.87, 10), "cherry", tone: 0.42))
  }
}

/// Leaves caught between the ice and the wall, with a few folded together at the heel.
private func muddledMint(_ m: DrinkModel) -> [GarnishPrim] {
  let g = m.glass, h = m.fillY - g.floorY
  let leaves: [(x: Double, y: Double, angle: Double, length: Double, roll: Double)] = [
    (-0.04, 0.06, 2.85, 0.70, 0.4), (-0.3, 0.07, 1.82, 0.50, -0.5),
    (-0.31, 0.12, 0.22, 0.7, -0.1), (0.26, 0.09, 1.14, 0.63, 0.74),
    (0.64, 0.38, 1.85, 0.72, -0.76), (-0.39, 0.50, 2.09, 0.82, 0.16),
    (-0.23, 0.76, -0.13, 0.86, 0.67), (0.06, 0.72, -1.81, 0.72, -0.36),
  ]
  return leaves.map { leaf in
    let y = g.floorY + h * leaf.y, r = g.rAt(y)
    let length = min(leaf.length * r, 0.24 * h)
    let u = V3(cos(leaf.angle), sin(leaf.angle), 0)
    let x = leaf.x * r, reach = max(abs(x), abs(x + u.x * length))
    // Alternate near and far faces so some of the leaves show through a cube.
    let z = sqrt(max(0, r * r - reach * reach)) * (leaf.roll > 0.3 ? -0.42 : 0.78)
    let n = V3(0, 0, 1), side = cross(n, u) * cos(leaf.roll) + n * sin(leaf.roll)
    return primLeaf(
      LeafOptions(
        b: V3(x, y, z), u: u, v: side, length: length, w: length * 0.32, shape: .mint,
        col: "leaf", shade: "leaf-shade", under: "leaf-under", curl: -0.18, bend: 0.09,
        fold: 0.34, teeth: (7, 0.19)))
  }
}

private enum CitrusPlacement { case rim, flag, tucked, onIce, muddled }

/// A citrus cut on the lip or tucked against the ice. The cut face and its skin
/// share a projection so the thickness follows the angle of the slice.
private func citrusSlice(_ m: DrinkModel, _ name: PlateGarnish, _ placement: CitrusPlacement)
  -> GarnishPrim
{
  let g = m.glass, r = g.rimR
  var random = SeededRandom(seed: plateHash(m.spec.seedName + name.rawValue))
  let tucked = placement == .tucked
  let wheel =
    name.isWheel && placement == .rim && !m.spec.garnish.contains(.mint) && m.crushed == nil
  let c: V3, ex: V3, ey: V3, depth: V3
  switch placement {
  case .tucked:
    // A half orange stands between the ice and the near wall. Its lower end
    // takes the colour of the drink, and the front rim prints over it.
    let radius = min(0.21, 0.65 * r, (m.fillY - g.floorY) * 0.74)
    c = V3(0.30 * r, m.fillY + radius * (g.stemmed ? 0.29 : -0.06), 0.72 * r)
    ex = norm(V3(g.stemmed ? -0.58 : -0.24, 1, -0.13)) * radius
    ey = norm(V3(0.75, 0.14, -0.65)) * radius
    depth = V3(0.014, 0, 0.017)
  case .flag:
    c = V3(0.37 * r, garnishSurface(m) + 0.11 * r, 0.38 * r)
    ex = V3(0.49, 0.09, -0.17) * r
    ey = V3(-0.02, 0.265, -0.32) * r
    depth = V3(0.002, 0.012, 0.008)
  case .onIce:
    let radius = clamp(r * 0.54, 0.09, 0.166)
    let height = garnishSurface(m)
    c = V3((m.spec.hasMuddledMint ? 0.37 : 0.20) * r, height + 0.009, 0.27 * r)
    ex = norm(V3(0.91, 0.29, -0.32)) * radius
    ey = norm(V3(-0.3, 0.52, -0.9)) * radius
    depth = V3(0.006, 0.029, 0.012)
  case .muddled:
    let radius = min(r * 0.59, (m.fillY - g.floorY) * 0.24)
    c = V3(-0.33 * r, lerp(g.floorY, m.fillY, 0.42), 0.29 * r)
    ex = norm(V3(0.88, -0.22, 0.38)) * radius
    ey = norm(V3(-0.28, -0.71, 0.54)) * radius
    depth = V3(0.01, 0.003, 0.034)
  case .rim:
    let radius = clamp(r * (wheel ? 0.42 : 0.54), 0.085, 0.152)
    let yaw = wheel ? lerp(0.69, 0.95, random.next()) : 0.42
    let lean = wheel ? lerp(0.34, 0.62, random.next()) : 0.36
    let across = V3(cos(yaw), 0, -sin(yaw))
    let normal = V3(sin(yaw), 0, cos(yaw))
    let up = V3(0, cos(lean), 0) + normal * sin(lean)
    let angle = wheel ? -0.13 : lerp(0.31, 0.73, random.next())
    ex = (across * cos(angle) + up * sin(angle)) * radius
    ey = (up * cos(angle) - across * sin(angle)) * radius * (wheel ? 1 : -0.78)
    depth = cross(across, up) * (wheel ? 0.014 : 0.052)
    c = V3(r * (wheel ? 0.85 : 0.75), g.rimY, r * 0.53) + ey * (wheel ? 0.22 : -0.57)
  }
  m.grow(c.y + hypot(ex.y, ey.y) + 0.024, c.x + hypot(ex.x, ey.x) + 0.014)
  let rind = "rind-" + name.citrus, flesh = "flesh-" + name.citrus
  let start = wheel ? -Double.pi / 2 : 0
  let span = wheel ? tau : Double.pi
  let count = wheel ? 10 : 5
  let cuts = (0...count).map { i in
    let jitter = i == 0 || i == count ? 0 : (random.next() - 0.5) * 0.19
    return start + span * Double(i) / Double(count) + jitter
  }
  let anchor: V3
  switch placement {
  case .tucked: anchor = V3(c.x, m.fillY, c.z)
  case .rim: anchor = V3(c.x, g.rimY, c.z)
  case .onIce, .muddled, .flag: anchor = c
  }
  let fill = m.fillY, liquid = m.colorAt(m.fillY), opacity = m.opacity
  return GarnishPrim(c: anchor, depth: dot(c, viewDir)) { v, s, out in
    func position(_ a: Double, _ r: Double) -> V3 {
      let edge = r * (1 + 0.021 * sin(3 * a) + 0.013 * cos(5 * a))
      return c + (ex * cos(a) + ey * sin(a)) * edge
    }
    func point(_ a: Double, _ r: Double, back: Bool = false) -> P2 {
      v.p(position(a, r) - (back ? depth : .zero))
    }
    func face(_ r: Double, back: Bool = false) -> [P2] {
      let slit = wheel ? 0.045 : 0
      let arc = (0...60).map { i in
        point(start + lerp(slit, span - slit, Double(i) / 60), r, back: back)
      }
      return arc + [point(start, wheel ? 0.18 : 0, back: back)]
    }
    if placement == .flag {
      // Bridge the straight cut through the thickness of the slice.
      let edge = [point(0, 1), point(.pi, 1), point(.pi, 1, back: true), point(0, 1, back: true)]
      out.append(s.wash(edge, "pith", tone: -0.15))
    } else if !tucked || opacity < 0.9 {
      let skin = face(1, back: true)
      out.append(s.wash(skin, rind, tone: -0.25))
      if !tucked {
        if s.kind == .engraved {
          var marks = PathData()
          for j in 0..<(count * 6) {
            let a = start + span * Double(j) / Double(count * 6)
            marks.add([point(a, 1, back: true), point(a + 0.035, 1)])
          }
          out.append(s.etch(marks, rind, tone: -0.73, width: 0.36))
        } else {
          out.append(s.halftone(skin, dense: wheel))
        }
      }
    }
    // A slightly out-of-register pulp pass. Taper the membranes towards the heart
    // and leave a little paper between the rounded shoulders of adjacent segments.
    var segments = PathData(), pulp = PathData()
    for i in 0..<count {
      let a = cuts[i], b = cuts[i + 1], mid = (a + b) * 0.5
      let outer = 0.84 + 0.018 * sin(5 * mid)
      var lobe = [
        point(mid, wheel ? 0.09 : 0.03), point(a + 0.046, 0.35),
        point(a + 0.026, outer - 0.12),
      ]
      for j in 0...8 {
        let t = Double(j) / 8
        lobe.append(point(lerp(a + 0.08, b - 0.08, t), outer - 0.03 * cos(tau * t)))
      }
      lobe += [point(b - 0.025, outer - 0.09), point(b - 0.052, 0.32)]
      segments.add(lobe, closed: true)
      if s.kind == .engraved {
        for j in 1...6 {
          let u = lerp(a, b, Double(j) / 7)
          let end = outer - 0.065 - 0.06 * cos(Double(i + j) * 4.5)
          pulp.add([point(u, 0.24 + 0.17 * sin(u * 27)), point(u + 0.014, end)])
        }
      }
    }
    let shift = s.kind == .riso ? P2(0.53, -0.36) : nil
    var slice = [
      s.wash(face(1), rind), s.wash(face(0.92), "pith"),
      PlateNode.path(segments, paint(fill: .color(s.col(flesh)), offset: shift)),
    ]
    if s.kind == .engraved {
      slice.append(s.etch(pulp, flesh, tone: 0.63, width: 0.35))
      slice.append(s.etch(segments, flesh, tone: -0.31, width: 0.26))
      slice.append(s.edge(face(1), rind, closed: true, width: 0.5))
    } else {
      slice.append(s.halftone(face(0.86)))
    }
    guard tucked else {
      out += slice
      return
    }
    let arc = (0...60).map { position(.pi * Double($0) / 60, 1) }
    if opacity >= 0.9 {
      let exposed = clipAbove(arc, fill).map(v.p)
      if exposed.count >= 3 { out.append(.group(slice, PlateStyle(clip: s.clip(exposed)))) }
    } else {
      out += slice
      let wet = clipBelow(arc, fill).map(v.p)
      out.append(
        .path(
          PathData(wet, closed: true),
          paint(fill: .color(liquid), fillOpacity: lerp(0.54, 1, opacity))))
    }
  }
}

/// A narrow straw embedded in the ice and leaning toward the far rim.
func drinkingStraw(_ m: DrinkModel) -> GarnishPrim {
  let g = m.glass
  let base = V3(0.25 * g.rimR, garnishSurface(m) - 0.028, -0.11 * g.rimR)
  let top = V3(0.8 * g.rimR, g.rimY + 0.29, -0.32 * g.rimR)
  m.grow(top.y + 0.024)
  let side = norm(cross(top - base, viewDir)) * 0.014
  return GarnishPrim(c: top, depth: dot(base, viewDir)) { v, s, out in
    let edges = [base + side, top + side, top - side, base - side]
    out.append(s.wash(edges.map(v.p), "wood"))
    out.append(
      s.etch(
        PathData([v.p(base - side * 0.7), v.p(top - side * 0.7)]), "wood", tone: 0.6, width: 0.68))
    out.append(
      s.wash(ellipsePoints(v.p(top), 0.014 * v.s, 0.005 * v.s, 0.48, 12), "wood", tone: -0.8))
  }
}
