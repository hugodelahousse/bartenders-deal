import RecipeKit
import simd

/// One vertex as the shader reads it: packed position, normal, uv (32 bytes).
struct MeshVertex {
  var px, py, pz: Float
  var nx, ny, nz: Float
  var u, v: Float

  init(_ p: SIMD3<Float>, _ n: SIMD3<Float>, _ uv: SIMD2<Float>) {
    (px, py, pz) = (p.x, p.y, p.z)
    (nx, ny, nz) = (n.x, n.y, n.z)
    (u, v) = (uv.x, uv.y)
  }

  var position: SIMD3<Float> { [px, py, pz] }
}

/// Material slot, matches `Kind` in Drink3DShaders.metal.
enum MeshKind: Int32 {
  case floor = 0, glass = 1, liquid = 2, ice = 3, garnish = 4, liquidTop = 5, glassRim = 6
  case citrusWheel = 7
}

struct MeshPart {
  var kind: MeshKind
  var vertices: [MeshVertex]
  var color = SIMD4<Float>(1, 1, 1, 1)
  var color2 = SIMD4<Float>(1, 1, 1, 1)
}

/// The drink's scene in world units: y up, the glass standing on y = 0, centered on the y axis.
struct DrinkScene {
  var parts: [MeshPart]
  /// Glass rim and base heights, liquid surface height.
  var rimY: Float
  var baseY: Float
  var liquidY: Float
  var radius: Float
  var height: Float

  /// The drink built from #31's parameters. Step 1 of #46 covers tumblers (no stem); other glasses
  /// fall back to a rocks glass until step 2.
  init(drink: ProceduralDrink, faceted: Bool) {
    var profile = GlassProfile.of(drink.glass)
    if profile.foot != nil || profile.body != nil { profile = .of(.rocks) }
    var height: Float = 1.25 * Float(profile.scale)
    let width = Float(profile.aspect) * height
    let wall: Float = 0.022
    var outer: [SIMD2<Float>] = profile.bowl.map {
      [Float($0.x) * width, height * (1 - Float($0.y))]
    }
    var baseY = Float(profile.base) * height
    /// Rows below this height are cut into vertical flutes.
    var cutBelow: Float = -1
    if drink.glass == .rocks || drink.glass == .doubleRocks {
      // A sculpted old-fashioned: flared rim, slight waist, heavy cut-glass base.
      height = drink.glass == .rocks ? 0.78 : 0.9
      let w: Float = drink.glass == .rocks ? 1 : 1.08
      let shape: [SIMD2<Float>] = [
        [0.410, 0.78], [0.402, 0.70], [0.387, 0.54], [0.381, 0.42], [0.384, 0.30],
        [0.396, 0.285], [0.399, 0.20], [0.394, 0.09], [0.378, 0.025], [0.356, 0],
      ]
      let k = SIMD2<Float>(w, height / 0.78)
      outer = shape.map { $0 * k }
      baseY = 0.17 * height / 0.78
      cutBelow = 0.29 * height / 0.78
    }
    let rimY = height
    let liquidY = rimY - Float(profile.fill) * (rimY - baseY)
    let segments = 64
    func innerRadius(at y: Float) -> Float { Self.radius(of: outer, at: y) - wall }
    let cut = cutBelow
    // Take A: everything in broad planes; B: smooth above the cut band.
    let outerFacets: (SIMD2<Float>) -> Int? = { p in
      p.y < cut ? 16 : (faceted ? 32 : nil)
    }

    var parts: [MeshPart] = []
    // Floor.
    parts.append(
      MeshPart(kind: .floor, vertices: Mesh.disk(radius: 3, y: 0, up: true, segments: 64)))

    // Glass: outer wall + bottom, inner wall + floor of the bowl, rim ring.
    var glass = Mesh.lathe(outer, segments: segments, facets: outerFacets, outward: true)
    glass += Mesh.disk(radius: outer.last!.x, y: 0.001, up: false, segments: segments)
    var inner: [SIMD2<Float>] = outer.filter { $0.y > baseY + 0.01 }.map {
      SIMD2<Float>($0.x - wall, $0.y)
    }
    inner.append(SIMD2<Float>(innerRadius(at: baseY), baseY))
    glass += Mesh.lathe(
      inner, segments: segments, facets: { _ in faceted ? 32 : nil }, outward: false)
    glass += Mesh.disk(radius: inner.last!.x, y: baseY, up: true, segments: segments)
    parts.append(MeshPart(kind: .glass, vertices: glass))
    parts.append(
      MeshPart(
        kind: .glassRim,
        vertices: Mesh.ring(
          inner: outer[0].x - wall, outer: outer[0].x, y: rimY, segments: segments)
      ))

    // Liquid: the inner wall below the surface, pulled in a hair.
    let liquid = SIMD4<Float>(drink.liquid)
    var liquidProfile: [SIMD2<Float>] = [SIMD2<Float>(innerRadius(at: liquidY) - 0.004, liquidY)]
    for p in inner where p.y < liquidY && p.y > baseY + 0.002 {
      liquidProfile.append(SIMD2<Float>(p.x - 0.004, p.y))
    }
    liquidProfile.append(SIMD2<Float>(innerRadius(at: baseY) - 0.004, baseY + 0.002))
    parts.append(
      MeshPart(
        kind: .liquid,
        vertices: Mesh.lathe(
          liquidProfile, segments: segments, facets: { _ in faceted ? 32 : nil }, outward: true),
        color: liquid))
    parts.append(
      MeshPart(
        kind: .liquidTop,
        vertices: Mesh.disk(
          radius: liquidProfile[0].x, y: liquidY, up: true, segments: segments, radialUV: true),
        color: liquid))

    // Ice.
    var rng = SplitMix(seed: drink.seed)
    let innerR = innerRadius(at: liquidY)
    switch drink.ice {
    case .bigCube:
      let size = innerR * 1.22
      let center = SIMD3<Float>(0.02, baseY + size * 0.5 + 0.06, 0.0)
      let rotation =
        simd_quatf(angle: 0.55, axis: [0, 1, 0]) * simd_quatf(angle: 0.12, axis: [1, 0, 0.3])
      parts.append(
        MeshPart(
          kind: .ice,
          vertices: Mesh.cube(
            size: size, center: center, rotation: rotation, jitter: 0.04, rng: &rng)))
    case .cubes, .cracked:
      let size = innerR * 0.62
      let minR = innerRadius(at: baseY)
      for i in 0..<3 {
        let angle = Float(i) * 2.1 + rng.float() * 0.5
        let center = SIMD3<Float>(
          cos(angle) * innerR * 0.25, liquidY - size * (0.2 + Float(i) * 0.4),
          sin(angle) * innerR * 0.25)
        let rotation = simd_quatf(
          angle: rng.float() * 3, axis: simd_normalize([rng.float(), 1, rng.float()]))
        var cube = Mesh.cube(
          size: size, center: center, rotation: rotation, jitter: 0.07, rng: &rng)
        // Keep every corner inside the liquid: no ice through the glass.
        Mesh.contain(&cube, radius: minR - 0.012, floor: baseY + 0.008)
        parts.append(MeshPart(kind: .ice, vertices: cube, color2: liquid))
      }
    case .crushed, .none:
      break
    }

    // Garnish: step 1 draws citrus twists and wheels.
    for garnish in drink.garnishes {
      if case .wheel(let color) = garnish {
        let r = outer[0].x * 0.62
        let rotation =
          simd_quatf(angle: -0.5, axis: [0, 1, 0]) * simd_quatf(angle: -0.1, axis: [0, 0, 1])
        parts.append(
          MeshPart(
            kind: .citrusWheel,
            vertices: Mesh.wheel(
              radius: r, thickness: 0.035,
              center: [-outer[0].x * 0.3, liquidY - 0.04, outer[0].x * 0.05],
              rotation: rotation),
            color: SIMD4<Float>(color), color2: [0.96, 0.84, 0.58, 1]))
      }
      if case .twist(let color) = garnish {
        parts.append(
          MeshPart(
            kind: .garnish,
            vertices: Mesh.twist(
              rimRadius: outer[0].x, rimY: rimY, liquidY: liquidY, seed: drink.seed),
            color: SIMD4<Float>(color), color2: [0.96, 0.84, 0.58, 1]))
      }
    }

    self.parts = parts
    self.rimY = rimY
    self.baseY = baseY
    self.liquidY = liquidY
    self.radius = outer.map(\.x).max() ?? 0.5
    self.height = height
  }

  static func radius(of profile: [SIMD2<Float>], at y: Float) -> Float {
    for (a, b) in zip(profile, profile.dropFirst()) where (y <= a.y && y >= b.y) {
      let t = (a.y - y) / max(a.y - b.y, 1e-5)
      return a.x + (b.x - a.x) * t
    }
    return profile.last?.x ?? 0
  }
}

extension SIMD4<Float> {
  init(_ c: RGBA) { self.init(Float(c.red), Float(c.green), Float(c.blue), Float(c.alpha)) }
}

/// Deterministic per-drink randomness.
struct SplitMix {
  var state: UInt64
  init(seed: UInt64) { state = seed }
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
  /// 0…1
  mutating func float() -> Float { Float(next() >> 40) / Float(1 << 24) }
}

/// Procedural mesh builders. Triangle lists, counter-clockwise seen from the normal's side.
enum Mesh {
  /// Revolves a profile of (radius, y) points around the y axis.
  /// `facets(row)`: shade that row as this many flat vertical planes, or smooth when nil.
  static func lathe(
    _ profile: [SIMD2<Float>], segments: Int, facets: (SIMD2<Float>) -> Int?, outward: Bool
  ) -> [MeshVertex] {
    var out: [MeshVertex] = []
    let sign: Float = outward ? 1 : -1
    func point(_ p: SIMD2<Float>, _ a: Float) -> SIMD3<Float> { [p.x * cos(a), p.y, p.x * sin(a)] }
    func normal(_ i: Int, _ a: Float) -> SIMD3<Float> {
      let prev = profile[max(i - 1, 0)], next = profile[min(i + 1, profile.count - 1)]
      let t = next - prev
      // Profile runs top → bottom; outward normal in the (r, y) plane.
      var n2 = simd_normalize(SIMD2<Float>(-t.y, t.x))
      if n2.x < 0 { n2 = -n2 }
      return sign * SIMD3<Float>(n2.x * cos(a), n2.y, n2.x * sin(a))
    }
    for s in 0..<segments {
      let a0 = Float(s) / Float(segments) * 2 * .pi
      let a1 = Float(s + 1) / Float(segments) * 2 * .pi
      for i in 0..<(profile.count - 1) {
        let p00 = point(profile[i], a0), p01 = point(profile[i], a1)
        let p10 = point(profile[i + 1], a0), p11 = point(profile[i + 1], a1)
        let v0 = Float(i) / Float(profile.count - 1), v1 = Float(i + 1) / Float(profile.count - 1)
        let u0 = Float(s) / Float(segments), u1 = Float(s + 1) / Float(segments)
        var quad: [(SIMD3<Float>, SIMD3<Float>, SIMD2<Float>)]
        let midRow = (profile[i] + profile[i + 1]) / 2
        if let count = facets(midRow) {
          let g = 2 * Float.pi / Float(count)
          let mid = (floor((a0 + a1) / 2 / g) + 0.5) * g
          let n = normal(i, mid)
          quad = [
            (p00, n, [u0, v0]), (p01, n, [u1, v0]), (p10, n, [u0, v1]), (p11, n, [u1, v1]),
          ]
        } else {
          quad = [
            (p00, normal(i, a0), [u0, v0]), (p01, normal(i, a1), [u1, v0]),
            (p10, normal(i + 1, a0), [u0, v1]), (p11, normal(i + 1, a1), [u1, v1]),
          ]
        }
        appendTriangle(&out, quad[0], quad[2], quad[1])
        appendTriangle(&out, quad[1], quad[2], quad[3])
      }
    }
    return out
  }

  static func disk(radius: Float, y: Float, up: Bool, segments: Int, radialUV: Bool = false)
    -> [MeshVertex]
  {
    var out: [MeshVertex] = []
    let n: SIMD3<Float> = up ? [0, 1, 0] : [0, -1, 0]
    let c = SIMD3<Float>(0, y, 0)
    for s in 0..<segments {
      let a0 = Float(s) / Float(segments) * 2 * .pi
      let a1 = Float(s + 1) / Float(segments) * 2 * .pi
      let p0 = SIMD3<Float>(radius * cos(a0), y, radius * sin(a0))
      let p1 = SIMD3<Float>(radius * cos(a1), y, radius * sin(a1))
      let uv0: SIMD2<Float> = radialUV ? [cos(a0), sin(a0)] : [p0.x, p0.z]
      let uv1: SIMD2<Float> = radialUV ? [cos(a1), sin(a1)] : [p1.x, p1.z]
      appendTriangle(&out, (c, n, [0, 0]), (p0, n, uv0), (p1, n, uv1))
    }
    return out
  }

  static func ring(inner: Float, outer: Float, y: Float, segments: Int) -> [MeshVertex] {
    var out: [MeshVertex] = []
    let n = SIMD3<Float>(0, 1, 0)
    for s in 0..<segments {
      let a0 = Float(s) / Float(segments) * 2 * .pi
      let a1 = Float(s + 1) / Float(segments) * 2 * .pi
      func p(_ r: Float, _ a: Float) -> SIMD3<Float> { [r * cos(a), y, r * sin(a)] }
      let q = [p(inner, a0), p(outer, a0), p(inner, a1), p(outer, a1)]
      appendTriangle(&out, (q[0], n, [0, 0]), (q[2], n, [1, 0]), (q[1], n, [0, 1]))
      appendTriangle(&out, (q[1], n, [0, 1]), (q[2], n, [1, 0]), (q[3], n, [1, 1]))
    }
    return out
  }

  /// A slightly irregular cube: corners jittered so it reads hand-made; every triangle flat-shaded.
  static func cube(
    size: Float, center: SIMD3<Float>, rotation: simd_quatf, jitter: Float, rng: inout SplitMix
  ) -> [MeshVertex] {
    var corners: [SIMD3<Float>] = []
    for i in 0..<8 {
      var p = SIMD3<Float>(
        i & 1 == 0 ? -0.5 : 0.5, i & 2 == 0 ? -0.5 : 0.5, i & 4 == 0 ? -0.5 : 0.5)
      p += SIMD3<Float>(rng.float() - 0.5, rng.float() - 0.5, rng.float() - 0.5) * jitter
      corners.append(rotation.act(p * size) + center)
    }
    // Faces as corner indices, counter-clockwise from outside.
    let faces = [
      [0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5],
    ]
    var out: [MeshVertex] = []
    for f in faces {
      let q = f.map { corners[$0] }
      let uv: [SIMD2<Float>] = [[0, 0], [1, 0], [1, 1], [0, 1]]
      for tri in [[0, 1, 2], [0, 2, 3]] {
        let a = q[tri[0]], b = q[tri[1]], c = q[tri[2]]
        var n = simd_normalize(simd_cross(b - a, c - a))
        if simd_dot(n, a + b + c - 3 * center) < 0 { n = -n }
        appendTriangle(&out, (a, n, uv[tri[0]]), (b, n, uv[tri[1]]), (c, n, uv[tri[2]]))
      }
    }
    return out
  }

  /// A citrus twist: a strip of peel wound into a corkscrew, standing in the drink and rising
  /// out of the glass on the right. Normals point out of the spiral (the zest); the back is pith.
  static func twist(rimRadius: Float, rimY: Float, liquidY: Float, seed: UInt64) -> [MeshVertex] {
    let turns: Float = 2.3, curl: Float = 0.075, width: Float = 0.075, length: Float = 0.46
    let steps = 160
    let axis = simd_normalize(SIMD3<Float>(0.3, 1, 0.12))
    let e1 = simd_normalize(simd_cross(axis, [0, 0, 1]))
    let e2 = simd_cross(axis, e1)
    let start = SIMD3<Float>(0.06, liquidY - 0.05, -0.04)
    var out: [MeshVertex] = []
    func frame(_ t: Float) -> (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>) {
      let a = t * turns * 2 * .pi
      // The spiral loosens towards the top, like a peel pulled from the drink.
      let r = curl * (0.85 + 0.35 * t)
      let radial = cos(a) * e1 + sin(a) * e2
      let center = start + axis * (t * length) + radial * r
      // Width runs along the axis, leaning with the strip's travel so the peel twists.
      let along = simd_normalize(axis + simd_cross(axis, radial) * 0.35)
      return (center, radial, along)
    }
    for i in 0..<steps {
      let t0 = Float(i) / Float(steps), t1 = Float(i + 1) / Float(steps)
      let (c0, n0, w0d) = frame(t0)
      let (c1, n1, w1d) = frame(t1)
      func w(_ t: Float) -> Float { width * min(1, min(t, 1 - t) * 10 + 0.25) }
      let a = c0 - w0d * w(t0) / 2, b = c0 + w0d * w(t0) / 2
      let c = c1 - w1d * w(t1) / 2, d = c1 + w1d * w(t1) / 2
      appendTriangle(&out, (a, n0, [t0, 0]), (c, n1, [t1, 0]), (b, n0, [t0, 1]))
      appendTriangle(&out, (b, n0, [t0, 1]), (c, n1, [t1, 0]), (d, n1, [t1, 1]))
    }
    return out
  }

  /// Moves a mesh so it stays inside a cylinder of `radius` and above `floor`.
  static func contain(_ mesh: inout [MeshVertex], radius: Float, floor: Float) {
    var shift = SIMD3<Float>.zero
    for v in mesh {
      let p = v.position
      let r = simd_length(SIMD2<Float>(p.x, p.z))
      if r > radius {
        let over = (r - radius) * simd_normalize(SIMD2<Float>(p.x, p.z))
        if abs(over.x) > abs(shift.x) { shift.x = over.x }
        if abs(over.y) > abs(shift.z) { shift.z = over.y }
      }
      shift.y = max(shift.y, floor - p.y)
    }
    for i in mesh.indices {
      mesh[i].px -= shift.x
      mesh[i].py += shift.y
      mesh[i].pz -= shift.z
    }
  }

  /// A half citrus wheel standing on its cut edge: two faces (uv = position on the unit disk) and
  /// the rind (uv.x = 2).
  static func wheel(radius: Float, thickness: Float, center: SIMD3<Float>, rotation: simd_quatf)
    -> [MeshVertex]
  {
    var out: [MeshVertex] = []
    let segments = 24
    func p(_ a: Float, _ r: Float, _ z: Float) -> SIMD3<Float> {
      rotation.act([r * cos(a) * radius, r * sin(a) * radius, z]) + center
    }
    let front = rotation.act([0, 0, 1]), back = -front
    for s in 0..<segments {
      let a0 = Float(s) / Float(segments) * .pi, a1 = Float(s + 1) / Float(segments) * .pi
      for (z, n) in [(thickness / 2, front), (-thickness / 2, back)] {
        appendTriangle(
          &out, (p(0, 0, z), n, [0, 0]), (p(a0, 1, z), n, [cos(a0), sin(a0)]),
          (p(a1, 1, z), n, [cos(a1), sin(a1)]))
      }
      let am = (a0 + a1) / 2
      let rn = rotation.act([cos(am), sin(am), 0])
      let q = [
        p(a0, 1, thickness / 2), p(a1, 1, thickness / 2), p(a0, 1, -thickness / 2),
        p(a1, 1, -thickness / 2),
      ]
      appendTriangle(&out, (q[0], rn, [2, 0]), (q[2], rn, [2, 0]), (q[1], rn, [2, 0]))
      appendTriangle(&out, (q[1], rn, [2, 0]), (q[2], rn, [2, 0]), (q[3], rn, [2, 0]))
    }
    return out
  }

  /// Appends a triangle, flipping its winding when `orient` (or always) so it is counter-clockwise
  /// seen from the side its normals point to.
  static func appendTriangle(
    _ out: inout [MeshVertex], _ a: (SIMD3<Float>, SIMD3<Float>, SIMD2<Float>),
    _ b: (SIMD3<Float>, SIMD3<Float>, SIMD2<Float>),
    _ c: (SIMD3<Float>, SIMD3<Float>, SIMD2<Float>),
    orient: Bool = true
  ) {
    let geometric = simd_cross(b.0 - a.0, c.0 - a.0)
    let wanted = a.1 + b.1 + c.1
    if orient && simd_dot(geometric, wanted) < 0 {
      out += [MeshVertex(a.0, a.1, a.2), MeshVertex(c.0, c.1, c.2), MeshVertex(b.0, b.1, b.2)]
    } else {
      out += [MeshVertex(a.0, a.1, a.2), MeshVertex(b.0, b.1, b.2), MeshVertex(c.0, c.1, c.2)]
    }
  }
}
