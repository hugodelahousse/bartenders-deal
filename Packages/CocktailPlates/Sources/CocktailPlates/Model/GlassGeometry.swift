import Foundation

/// The glasses a plate can draw. Each is a lathe: an interior radius profile from floor to rim,
/// a wall thickness, and construction details (stem and foot, flutes, a faceted knop, kiriko cuts).
public enum PlateGlass: String, Codable, Hashable, Sendable, CaseIterable {
  case fluted, nick, coupe, martini, kiriko, flute, goblet, highball, heavy

  public var label: String { GlassGeometry.definition(self).label }
}

struct GlassDefinition {
  struct Flutes {
    var n: Double
    var amp: Double
    var y0: Double
    var y1: Double
  }
  struct Knop {
    var y: Double
    var h: Double
    var r: Double
    var facets: Double
  }
  struct Kiriko {
    var n: Int
    var y0: Double
    var y1: Double
  }
  var label: String
  var stemmed: Bool
  var t: Double
  var smooth: Bool
  var fill: Double
  var inner: [P2]
  var foot = 0.0
  var stemR = 0.0
  var stemTop = 0.0
  var knop: Knop? = nil
  var flutes: Flutes? = nil
  var kiriko: Kiriko? = nil
  var gilded = false
  /// Optional heel joining a straight base to a shaped interior wall.
  var heel: [P2] = []
}

/// A glass, resampled into radius functions and cached dimensions (`buildGlass` in the JS).
struct GlassGeometry {
  let kind: PlateGlass
  let def: GlassDefinition
  var label: String { def.label }
  var stemmed: Bool { def.stemmed }
  let t: Double
  let inner: [P2]
  let side: [P2]
  let rimR: Double
  let rimY: Double
  let floorY: Double
  let r0: Double
  let maxR: Double
  /// Side-on outline of a loop handle, outside the rotationally symmetric bowl.
  private(set) var handle: [P2] = []
  var rightRadius: Double { max(maxR, handle.map { $0.x }.max() ?? 0) }

  // swift-format-ignore
  static func definition(_ kind: PlateGlass) -> GlassDefinition {
    switch kind {
    case .fluted:
      GlassDefinition(label: "Fluted tumbler", stemmed: false, t: 0.026, smooth: false, fill: 0.55,
        inner: [P2(0, 0.17), P2(0.318, 0.17), P2(0.333, 0.176), P2(0.34, 0.19), P2(0.37, 0.8)],
        flutes: .init(n: 26, amp: 0.014, y0: 0.012, y1: 0.58))
    case .nick:
      GlassDefinition(label: "Nick & Nora", stemmed: true, t: 0.011, smooth: true, fill: 0.8,
        inner: [P2(0, 0.535), P2(0.12, 0.548), P2(0.215, 0.59), P2(0.28, 0.66), P2(0.305, 0.745), P2(0.297, 0.855)],
        foot: 0.235, stemR: 0.016, stemTop: 0.505, knop: .init(y: 0.255, h: 0.075, r: 0.04, facets: 8), gilded: true)
    case .coupe:
      GlassDefinition(label: "Ribbed coupe", stemmed: true, t: 0.011, smooth: true, fill: 0.8,
        inner: [P2(0, 0.5), P2(0.16, 0.512), P2(0.28, 0.548), P2(0.37, 0.605), P2(0.43, 0.67), P2(0.455, 0.73)],
        foot: 0.27, stemR: 0.017, stemTop: 0.47, flutes: .init(n: 34, amp: 0.009, y0: 0.478, y1: 0.645))
    case .martini:
      GlassDefinition(label: "Martini", stemmed: true, t: 0.011, smooth: false, fill: 0.78,
        inner: [P2(0, 0.5), P2(0.035, 0.512), P2(0.5, 0.88)], foot: 0.27, stemR: 0.015, stemTop: 0.48)
    case .kiriko:
      GlassDefinition(label: "Kiriko tumbler", stemmed: false, t: 0.024, smooth: false, fill: 0.84,
        inner: [P2(0, 0.15), P2(0.31, 0.15), P2(0.325, 0.158), P2(0.332, 0.17), P2(0.35, 0.76)],
        kiriko: .init(n: 18, y0: 0.035, y1: 0.5))
    case .flute:
      GlassDefinition(label: "Champagne flute", stemmed: true, t: 0.009, smooth: true, fill: 0.8,
        inner: [P2(0, 0.385), P2(0.04, 0.405), P2(0.082, 0.48), P2(0.106, 0.62), P2(0.114, 0.8), P2(0.11, 0.98), P2(0.102, 1.14)],
        foot: 0.22, stemR: 0.012, stemTop: 0.36)
    case .goblet:
      GlassDefinition(label: "Wine goblet", stemmed: true, t: 0.01, smooth: true, fill: 0.6,
        inner: [P2(0, 0.43), P2(0.1, 0.437), P2(0.2, 0.47), P2(0.28, 0.53), P2(0.325, 0.61), P2(0.335, 0.7), P2(0.32, 0.8), P2(0.295, 0.9)],
        foot: 0.27, stemR: 0.016, stemTop: 0.41)
    case .highball:
      GlassDefinition(label: "Highball", stemmed: false, t: 0.022, smooth: false, fill: 0.8,
        inner: [P2(0, 0.12), P2(0.24, 0.12), P2(0.254, 0.128), P2(0.26, 0.145), P2(0.27, 1.08)],
        flutes: .init(n: 22, amp: 0.011, y0: 0.012, y1: 0.7))
    case .heavy:
      GlassDefinition(label: "Heavy rocks", stemmed: false, t: 0.03, smooth: false, fill: 0.62,
        inner: [P2(0, 0.22), P2(0.296, 0.22), P2(0.318, 0.232), P2(0.326, 0.25), P2(0.36, 0.74)])
    }
  }

  private static let cache: [PlateGlass: GlassGeometry] = Dictionary(
    uniqueKeysWithValues: PlateGlass.allCases.map { ($0, GlassGeometry(build: $0)) })

  /// Geometry is pure and the same for every drink in a glass, so it's built once.
  static func of(_ kind: PlateGlass) -> GlassGeometry { cache[kind]! }

  /// Both prints keep the original coupe, Martini and flute. The other silhouettes
  /// are built once here so the bowl, liquid, ice and garnish share one profile.
  static func serving(_ kind: PlateGlass, vessel: DrinkAppearance.Vessel?) -> GlassGeometry {
    switch kind {
    case .fluted, .kiriko, .heavy: .cutTumbler
    case .nick: .nickGlass
    case .goblet: vessel == .irishCoffee ? .coffeeGlass : .wineGlass
    case .highball: vessel == .hurricane ? .hurricaneGlass : .collinsGlass
    case .coupe, .martini, .flute: .of(kind)
    }
  }

  // swift-format-ignore
  private static let nickGlass = GlassGeometry(
    build: .nick,
    definition: GlassDefinition(
      label: "Nick & Nora", stemmed: true, t: 0.010, smooth: true, fill: 0.8,
      inner: [P2(0, 0.539), P2(0.081, 0.553), P2(0.166, 0.610), P2(0.222, 0.713),
        P2(0.239, 0.837), P2(0.229, 0.971)],
      foot: 0.219, stemR: 0.012, stemTop: 0.515, gilded: true))

  // swift-format-ignore
  private static let wineGlass = GlassGeometry(
    build: .goblet,
    definition: GlassDefinition(
      label: "Wine goblet", stemmed: true, t: 0.010, smooth: true, fill: 0.6,
      inner: [P2(0, 0.518), P2(0.091, 0.533), P2(0.198, 0.588), P2(0.271, 0.681),
        P2(0.290, 0.809), P2(0.258, 1.030), P2(0.218, 1.122)],
      foot: 0.232, stemR: 0.012, stemTop: 0.494))

  private static let collinsGlass = GlassGeometry(
    build: .highball,
    definition: GlassDefinition(
      label: "Collins", stemmed: false, t: 0.017, smooth: false, fill: 0.8,
      inner: [P2(0, 0.073), P2(0.211, 0.073), P2(0.212, 0.092), P2(0.213, 1.165)],
      heel: [P2(0.216, 0), P2(0.225, 0.006), P2(0.228, 0.017), P2(0.228, 0.064)]))

  // swift-format-ignore
  private static let hurricaneGlass = GlassGeometry(
    build: .highball,
    definition: GlassDefinition(
      label: "Hurricane", stemmed: true, t: 0.010, smooth: true, fill: 0.8,
      inner: [P2(0, 0.179), P2(0.106, 0.196), P2(0.195, 0.248), P2(0.256, 0.354),
        P2(0.267, 0.472), P2(0.235, 0.644), P2(0.200, 0.836), P2(0.211, 0.980),
        P2(0.264, 1.125)],
      foot: 0.229, stemR: 0.022, stemTop: 0.155))

  private static let coffeeGlass: GlassGeometry = {
    var glass = GlassGeometry(
      build: .goblet,
      definition: GlassDefinition(
        label: "Irish coffee", stemmed: true, t: 0.010, smooth: true, fill: 0.76,
        inner: [
          P2(0, 0.242), P2(0.115, 0.255), P2(0.197, 0.304), P2(0.224, 0.406),
          P2(0.214, 0.559), P2(0.224, 0.706), P2(0.251, 0.792),
        ],
        foot: 0.218, stemR: 0.024, stemTop: 0.218,
        knop: .init(y: 0.148, h: 0.052, r: 0.048, facets: 10)))
    // Both ends meet the wall of the tulip. Trace back along the inside
    // so the opening between the bowl and the handle stays clear.
    let top = glass.rimY - 0.106, bottom = glass.floorY + 0.126
    let a = glass.rOut(top) - 0.004, b = glass.rOut(bottom) - 0.004
    let h = top - bottom
    func edge(span: Double, inset: Double) -> [P2] {
      catmull(
        [
          P2(a, top - inset), P2(a + span * 0.55, top - inset + 0.012),
          P2(a + span * 0.93, top - inset - 0.026), P2(a + span, top - h * 0.34),
          P2(b + span * 0.71, bottom + h * 0.26 + inset * 0.43),
          P2(b + span * 0.32, bottom + inset + 0.018), P2(b, bottom + inset),
        ], 10)
    }
    glass.handle = edge(span: 0.179, inset: 0) + edge(span: 0.137, inset: 0.044).reversed()
    return glass
  }()

  /// The lowball has a shallow, solid heel and a very slight taper. Its cuts
  /// are printed on the surface, so the outer profile stays smooth.
  static let cutTumbler = GlassGeometry(
    build: .fluted,
    definition: GlassDefinition(
      label: "Fluted tumbler", stemmed: false, t: 0.018, smooth: false, fill: 0.70,
      inner: [P2(0, 0.135), P2(0.312, 0.135), P2(0.327, 0.14), P2(0.333, 0.156), P2(0.355, 0.75)]))

  private init(build kind: PlateGlass, definition: GlassDefinition? = nil) {
    let g = definition ?? Self.definition(kind)
    self.kind = kind
    self.def = g
    let inner = g.smooth ? Self.catmull(g.inner, 14) : Self.linear(g.inner, 0.02)
    let n = inner.count
    let rimR = inner[n - 1].x, rimY = inner[n - 1].y, floorY = inner[0].y, t = g.t
    var side: [P2] = []
    if !g.heel.isEmpty {
      side = g.heel + inner.filter { $0.y > floorY && $0.y < rimY }.map { P2($0.x + t, $0.y) }
    } else if !g.stemmed {
      let a = g.inner[g.inner.count - 2], b = g.inner[g.inner.count - 1]
      let wall = { (y: Double) in a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y) }
      let rb = wall(0) + t
      side.append(P2(rb - 0.01, 0))
      side.append(P2(rb - 0.002, 0.005))
      var y = 0.02
      while y < rimY - 0.005 {
        side.append(P2(wall(y) + t, y))
        y += 0.015
      }
    } else {
      let f = g.foot, s = g.stemR, top = g.stemTop
      side += [
        P2(f, 0), P2(f, 0.006), P2(f * 0.95, 0.011), P2(f * 0.7, 0.019), P2(f * 0.4, 0.03),
        P2(s * 2.6, 0.048), P2(s * 1.35, 0.078), P2(s, 0.11),
      ]
      var y = 0.15
      if let k = g.knop {
        while y < k.y - k.h / 2 - 0.02 {
          side.append(P2(s, y))
          y += 0.04
        }
        side += [
          P2(s, k.y - k.h / 2 - 0.008), P2(k.r * 0.5, k.y - k.h / 2 + 0.002),
          P2(k.r * 0.88, k.y - k.h * 0.26), P2(k.r, k.y - k.h * 0.08), P2(k.r, k.y + k.h * 0.08),
          P2(k.r * 0.88, k.y + k.h * 0.26), P2(k.r * 0.5, k.y + k.h / 2 - 0.002),
          P2(s, k.y + k.h / 2 + 0.008),
        ]
        y = k.y + k.h / 2 + 0.05
      }
      while y < top - 0.04 {
        side.append(P2(s, y))
        y += 0.04
      }
      side.append(P2(s * 1.06, top - 0.018))
      side.append(P2(s * 1.9, top + 0.004))
      for i in 1..<n {
        let p = inner[i], q = inner[i - 1]
        let l = ((p.x - q.x) * (p.x - q.x) + (p.y - q.y) * (p.y - q.y)).squareRoot()
        let o = P2(p.x + (p.y - q.y) / l * t, p.y - (p.x - q.x) / l * t)
        if o.x > s * 1.9 + 0.01 && o.y < rimY - 0.003 { side.append(o) }
      }
    }
    side.append(P2(rimR + t, rimY))
    self.t = t
    self.inner = inner
    self.side = side
    self.rimR = rimR
    self.rimY = rimY
    self.floorY = floorY
    self.r0 = side[0].x
    self.maxR = side.map { $0.x }.max()! + (g.flutes?.amp ?? 0)
  }

  /// Interior radius at height y.
  func rAt(_ y: Double) -> Double {
    var i = inner.count - 1
    while i > 0 {
      let a = inner[i - 1], b = inner[i]
      if b.y > a.y && y >= a.y && y <= b.y { return lerp(a.x, b.x, (y - a.y) / (b.y - a.y)) }
      i -= 1
    }
    return y >= rimY ? rimR : 0
  }

  /// Outer radius at height y (before flutes and facets).
  func rOut(_ y: Double) -> Double {
    var i = side.count - 1
    while i > 0 {
      let a = side[i - 1], b = side[i]
      if b.y > a.y && y >= a.y && y <= b.y { return lerp(a.x, b.x, (y - a.y) / (b.y - a.y)) }
      i -= 1
    }
    return side[0].x
  }

  func ribAt(_ th: Double) -> Double { pow(0.5 + 0.5 * cos((def.flutes?.n ?? 0) * th), 0.45) }

  /// Angular modulation of the outer surface: flutes and a faceted knop.
  func modR(_ r: Double, _ y: Double, _ th: Double) -> Double {
    var r = r
    if let f = def.flutes {
      let w = smoothstep(f.y0, f.y0 + 0.03, y) * (1 - smoothstep(f.y1 - 0.04, f.y1, y))
      r += f.amp * ribAt(th) * w
    }
    if let k = def.knop, y > k.y - k.h / 2, y < k.y + k.h / 2, r > def.stemR * 1.05 {
      let a = tau / k.facets
      let m = (th.truncatingRemainder(dividingBy: a) + a).truncatingRemainder(dividingBy: a)
      r *= cos(.pi / k.facets) / cos(m - .pi / k.facets)
    }
    return r
  }

  /// Interior wall section between two heights (for liquid volumes).
  func innerBetween(_ y0: Double, _ y1: Double, inset: Double) -> [P2] {
    func ins(_ r: Double) -> Double { max(0, r - inset) }
    var pts: [P2] = []
    if y0 <= floorY + 1e-6 {
      for p in inner where p.y < y1 - 1e-4 {
        pts.append(P2(ins(p.x), p.y + (p.y == floorY ? inset : 0)))
      }
    } else {
      pts.append(P2(0, y0))
      pts.append(P2(ins(rAt(y0)), y0))
      for p in inner where p.y > y0 && p.y < y1 - 1e-4 { pts.append(P2(ins(p.x), p.y)) }
    }
    pts.append(P2(ins(rAt(y1)), y1))
    return pts
  }

  static func catmull(_ pts: [P2], _ seg: Int) -> [P2] {
    var out: [P2] = []
    for i in 0..<(pts.count - 1) {
      let p0 = pts[max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[min(i + 2, pts.count - 1)]
      for s in 0..<seg {
        let t = Double(s) / Double(seg), t2 = t * t, t3 = t2 * t
        func k(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
          0.5
            * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d)
              * t3)
        }
        out.append(P2(k(p0.x, p1.x, p2.x, p3.x), k(p0.y, p1.y, p2.y, p3.y)))
      }
    }
    out.append(pts[pts.count - 1])
    return out
  }

  static func linear(_ pts: [P2], _ step: Double) -> [P2] {
    var out = [pts[0]]
    for i in 0..<(pts.count - 1) {
      let a = pts[i], b = pts[i + 1]
      let len = ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y)).squareRoot()
      let n = max(1, Int((len / step).rounded(.up)))
      for s in 1...n {
        let t = Double(s) / Double(n)
        out.append(P2(lerp(a.x, b.x, t), lerp(a.y, b.y, t)))
      }
    }
    return out
  }
}
