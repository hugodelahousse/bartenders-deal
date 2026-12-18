import Foundation

/// A piece of ice: a (rounded) cube, or a flat shard of crushed ice.
enum IcePiece {
  case cube(c: V3, size: V3, rot: V3)
  case shard(c: V3, pts: [V3], lit: Double)

  var c: V3 {
    switch self {
    case .cube(let c, _, _), .shard(let c, _, _): c
    }
  }
}

/// A garnish part: a 3D centre, a sort depth, and how it paints itself through a style's painter.
struct GarnishPrim {
  var c: V3
  var depth: Double
  var paint: (PlateView, Painter, inout [PlateNode]) -> Void
}

extension PlateSpec {
  public var hasLooseCubes: Bool { ice == .cubes && appearance?.packedIce != true }

  var hasMuddledMint: Bool {
    appearance?.muddled != false && glass == .highball && ice != .none && garnish.contains(.mint)
      && (garnish.contains(.wheelLime) || garnish.contains(.wedgeLime))
  }
}

/// The drink placed in 3D: liquid, ice, bubbles and garnish (`buildModel` in the JS). Every
/// style draws from the same model.
final class DrinkModel {
  let spec: PlateSpec
  let garnishLook: GarnishLook
  let glass: GlassGeometry
  /// Both native styles use the same serving. Classic preserves the reference artwork.
  let isNative: Bool
  let isCutTumbler: Bool
  let fillY: Double
  var top: Double
  var extentR: Double
  var rightExtent: Double { max(extentR, glass.rightRadius + 0.03) }
  var rand: SeededRandom
  var layer: (y: Double, color: PlateColor)?
  var foam: (y0: Double, y1: Double, bitters: Bool)?
  let salt: Bool
  let gilded: Bool
  let gradient: [PlateSpec.Stop]?
  let opacity: Double
  let opaque: Bool
  /// An opaque float hides the part of a cube in that layer only.
  var opaqueFloatY: Double? { isNative && spec.appearance?.opaqueFloat == true ? layer?.y : nil }
  var ice: [IcePiece] = []
  var spheres: [(c: V3, r: Double)] = []
  var crushed: (top: Double, h: Double, rt: Double)?
  var iceTop: Double?
  var bubbles: [(c: V3, r: Double)] = []
  var prims: [GarnishPrim] = []

  var color: PlateColor { spec.color }

  init(_ source: PlateSpec, style: PlateArtStyle, garnishLook: GarnishLook = .refined) {
    isNative = garnishLook != .classic
    self.garnishLook = isNative && style == .riso ? .spot : garnishLook
    var spec = source
    let finish = isNative ? source.appearance : nil
    if let finish {
      spec.color = finish.color
      spec.opacity = finish.opacity
      spec.layer = finish.layer
      spec.gradient = finish.gradient
      if finish.packedIce && spec.ice == .cubes { spec.ice = .crushed }
    }
    let g: GlassGeometry =
      isNative ? .serving(spec.glass, vessel: finish?.vessel) : .of(spec.glass)
    isCutTumbler = isNative && g.kind == .fluted
    self.spec = spec
    self.glass = g
    rand = SeededRandom(seed: plateHash(spec.seedName))
    let defaultFill: Double
    if isNative && spec.ice == .crushed {
      defaultFill = 0.98
    } else if isNative && spec.hasMuddledMint {
      defaultFill = 0.925
    } else {
      defaultFill = g.def.fill
    }
    let fill = spec.fill ?? defaultFill
    fillY = g.floorY + (g.rimY - g.floorY) * fill
    top = g.rimY + 0.03
    extentR = g.maxR + 0.03
    if let l = spec.layer { layer = (g.floorY + (fillY - g.floorY) * l.at, l.color) }
    if spec.foam {
      let depth = finish?.crema == true ? 0.023 : 0.045
      foam = (fillY, min(fillY + depth, g.rimY - 0.006), spec.bitters)
    }
    salt = spec.salt
    gilded = spec.gilded || g.def.gilded
    gradient = spec.gradient
    opacity = spec.opaque ? 1 : spec.opacity
    opaque = opacity >= 0.9

    buildIce()
    if spec.sparkling && !opaque { buildBubbles() }
    if finish?.straw == true { prims.append(drinkingStraw(self)) }
    for name in spec.garnish { prims += buildGarnish(self, name) }
  }

  func grow(_ y: Double, _ x: Double? = nil) {
    top = max(top, y)
    if let x { extentR = max(extentR, x) }
  }

  func colorAt(_ y: Double) -> PlateColor {
    if let layer, y > layer.y { return layer.color }
    guard let st = gradient else { return color }
    let u = clamp((y - glass.floorY) / (fillY - glass.floorY), 0, 1)
    for i in 1..<st.count where u <= st[i].at {
      let span = st[i].at - st[i - 1].at
      return st[i - 1].color.mix(st[i].color, (u - st[i - 1].at) / (span == 0 ? 1 : span))
    }
    return st[st.count - 1].color
  }

  // MARK: Ice

  private func buildIce() {
    let g = glass
    let rLow = g.rAt(g.floorY + 0.05)
    // Ice floats: about a tenth of each piece rides above the surface, and nothing goes where
    // the bowl is too narrow.
    func minR(_ y0: Double, _ y1: Double) -> Double {
      var m = Double.infinity
      for i in 0...8 {
        m = min(m, g.rAt(clamp(lerp(y0, y1, Double(i) / 8), g.floorY + 0.0005, g.rimY)))
      }
      return m
    }
    switch spec.ice {
    case .block:
      var s = min(rLow * 1.18, g.rAt(fillY) * 1.15, (fillY - g.floorY) * 1.05)
      while s > 0.05 {
        let y0 = max(g.floorY + 0.004, fillY + 0.1 * s - s)
        if minR(y0, min(y0 + s, g.rimY)) >= s * 0.64 {
          ice.append(
            .cube(
              c: V3(0, y0 + s / 2, 0), size: V3(s, s, s),
              rot: isNative ? V3(0.105, 0.54, -0.045) : V3(0, 0.74, 0.02)))
          iceTop = y0 + s
          break
        }
        s *= 0.96
      }
    case .sphere:
      var r = min(rLow * 0.86, (g.rimY - g.floorY) * 0.42, g.rAt(fillY) * 0.9)
      while r > 0.03 {
        let cy = max(g.floorY + r + 0.002, fillY - 0.8 * r)
        var ok = true
        var i = 0
        while i <= 10 && ok {
          let y = cy - r + 2 * r * Double(i) / 10
          if y > g.rimY { break }
          ok =
            max(0, r * r - (y - cy) * (y - cy)).squareRoot() <= g.rAt(max(y, g.floorY + 0.0005))
            - 0.004
          i += 1
        }
        if ok {
          spheres.append((V3(0, cy, 0), r))
          iceTop = cy + r
          break
        }
        r *= 0.96
      }
    case .cubes:
      let s = min(
        clamp(g.rAt(fillY) * (isNative ? 0.70 : 0.6), 0.1, isNative ? 0.187 : 0.165),
        g.rAt(fillY) * 0.95)
      var y = fillY + s * 0.12 - s * 0.5
      iceTop = y + s * 0.5
      var level = 0
      while y - s * 0.5 > g.floorY - 0.002 {
        let rl = minR(y - s * 0.5, min(y + s * 0.5, g.rimY))
        if rl < s * 0.72 { break }
        let rho = max(0, rl - s * 0.74)
        let capacity = rho < s * 0.5 ? 1 : Int(clamp((tau * rho / (s * 1.45)).rounded(.down), 1, 3))
        // Stagger pairs and singles so the highball doesn’t have two straight stacks.
        let single = isNative && capacity == 2 && level % 2 == 1
        let n = single ? 1 : capacity
        let off = rand.next() * tau
        level += 1
        for k in 0..<n {
          let a = off + tau * Double(k) / Double(n), rr = !isNative && n == 1 ? 0 : rho
          let cy = y + (rand.next() - 0.5) * s * (isNative ? 0.29 : 0.06)
          let sx = s * (0.92 + rand.next() * 0.1)
          let sy = s * (0.9 + rand.next() * 0.1)
          let sz = s * (0.92 + rand.next() * 0.1)
          let tiltRange = isNative ? 1.07 : 0.45
          let rx = (rand.next() - 0.5) * tiltRange
          let ry = rand.next() * tau
          let rz = (rand.next() - 0.5) * tiltRange
          ice.append(
            .cube(c: V3(rr * cos(a), cy, rr * sin(a)), size: V3(sx, sy, sz), rot: V3(rx, ry, rz)))
        }
        y -= s * (isNative ? 1.04 : 1)
      }
      if ice.isEmpty { iceTop = nil }
    case .crushed:
      let top = g.rimY - 0.006, rt = g.rAt(top)
      let h: Double
      if isNative && spec.appearance?.extraIce != nil {
        h = rt * 0.44
      } else if isNative && spec.appearance?.packedIce == true {
        h = min(0.135, rt * 0.4)
      } else {
        h = isNative ? min(0.064, rt * 0.26) : min(0.055, rt * 0.22)
      }
      crushed = (top, h, rt)
      iceTop = top + h
      if isNative {
        grow(top + h + 0.03)
        break
      }
      func shard(_ c: V3, _ n: V3, _ sz: Double) {
        let e1 = norm(cross(abs(n.y) > 0.9 ? V3(1, 0, 0) : V3(0, 1, 0), n)), e2 = cross(n, e1)
        let k = 4 + Int((rand.next() * 2).rounded(.down)), a0 = rand.next() * tau
        var pts: [V3] = []
        for j in 0..<k {
          let a = a0 + tau * (Double(j) + (rand.next() - 0.5) * 0.5) / Double(k)
          let r = sz * (0.55 + rand.next() * 0.6)
          pts.append(c + (e1 * (r * cos(a)) + e2 * (r * sin(a) * 0.8)))
        }
        ice.append(.shard(c: c, pts: pts, lit: rand.next()))
      }
      for _ in 0..<46 {
        let y = lerp(g.floorY + 0.03, top - 0.01, rand.next())
        let th = 0.25 + rand.next() * (.pi - 0.5), r = g.rAt(y) - 0.012
        if r < 0.03 { continue }
        let n = norm(V3(cos(th), (rand.next() - 0.5) * 0.5, sin(th)))
        let sz = 0.014 + rand.next() * 0.014
        shard(V3(r * cos(th), y, r * sin(th)), n, sz)
      }
      for _ in 0..<22 {
        let rho = rand.next().squareRoot() * rt * 0.86, th = rand.next() * tau
        let x = rho * cos(th), z = rho * sin(th)
        let y = top + h * (1 - (rho / rt) * (rho / rt)) + 0.004
        let nx = x * 2 * h / (rt * rt) + (rand.next() - 0.5) * 0.6
        let nz = z * 2 * h / (rt * rt) + (rand.next() - 0.5) * 0.6
        let sz = 0.014 + rand.next() * 0.012
        shard(V3(x, y, z), norm(V3(nx, 1, nz)), sz)
      }
    case .none:
      break
    }
    ice = ice.stableSorted { dot($0.c, viewDir) }
  }

  private func buildBubbles() {
    let g = glass
    for _ in 0..<70 {
      let y = g.floorY + 0.02 + rand.next() * (fillY - g.floorY - 0.03)
      let th = 0.15 + rand.next() * (.pi - 0.3)
      let rho = rand.next().squareRoot() * g.rAt(y) * 0.92
      let r = 0.004 + pow(rand.next(), 2) * 0.008
      bubbles.append((V3(rho * cos(th), y, rho * sin(th)), r))
    }
  }
}

// MARK: - Solid helpers

/// Rotation matrix, three.js 'XYZ' Euler order (R = Rx·Ry·Rz), as rows.
func euler(_ r: V3) -> (V3, V3, V3) {
  let ca = cos(r.x), sa = sin(r.x), cb = cos(r.y), sb = sin(r.y), cc = cos(r.z), sc = sin(r.z)
  return (
    V3(cb * cc, -cb * sc, sb),
    V3(ca * sc + sa * sb * cc, ca * cc - sa * sb * sc, -sa * cb),
    V3(sa * sc - ca * sb * cc, sa * cc + ca * sb * sc, ca * cb)
  )
}

@inline(__always) func mv(_ m: (V3, V3, V3), _ v: V3) -> V3 {
  V3(dot(m.0, v), dot(m.1, v), dot(m.2, v))
}

/// The faces of a cube that face the viewer: corners and normal.
func boxFaces(c: V3, size: V3, rot: V3) -> [(pts: [V3], n: V3)] {
  let r = euler(rot), h = size / 2
  var corners: [V3] = []
  for sx in [-1.0, 1] {
    for sy in [-1.0, 1] {
      for sz in [-1.0, 1] { corners.append(c + mv(r, V3(sx * h.x, sy * h.y, sz * h.z))) }
    }
  }
  let faces: [([Int], V3)] = [
    ([4, 6, 7, 5], V3(1, 0, 0)), ([0, 1, 3, 2], V3(-1, 0, 0)), ([2, 3, 7, 6], V3(0, 1, 0)),
    ([0, 4, 5, 1], V3(0, -1, 0)), ([1, 5, 7, 3], V3(0, 0, 1)), ([0, 2, 6, 4], V3(0, 0, -1)),
  ]
  return faces.map { (idx, n) in (idx.map { corners[$0] }, mv(r, n)) }
    .filter { dot($0.n, viewDir) > 0.02 }
}

/// Sutherland–Hodgman against the plane Y = y, keeping what's below.
func clipBelow(_ poly: [V3], _ y: Double) -> [V3] {
  var out: [V3] = []
  for i in 0..<poly.count {
    let a = poly[i], b = poly[(i + 1) % poly.count], ia = a.y <= y, ib = b.y <= y
    if ia { out.append(a) }
    if ia != ib { out.append(lerp3(a, b, (y - a.y) / (b.y - a.y))) }
  }
  return out
}

func clipAbove(_ poly: [V3], _ y: Double) -> [V3] {
  clipBelow(poly.map { V3($0.x, -$0.y, $0.z) }, -y).map { V3($0.x, -$0.y, $0.z) }
}
