import Foundation

extension CatalogArtBuilder {
  func risoProduce(_ kind: CatalogArtSpec.Produce) -> [PlateNode] {
    let print = ProducePrint(self)
    switch kind {
    case .lime: print.citrus("#75ac35", "#c2dc71", elongation: 1.13, segments: 9)
    case .lemon: print.citrus("#ffcb24", "#ffdb59", elongation: 1.25, segments: 10)
    case .orange: print.citrus("#ff792b", "#ff9e32", elongation: 1, segments: 10)
    case .grapefruit: print.citrus("#fea351", "#fa7264", elongation: 1, segments: 12)
    case .passionFruit: print.passionFruit()
    case .mint, .basil: print.sprig(basil: kind == .basil)
    case .pineapple: print.pineapple()
    case .ginger: print.ginger()
    case .chili: print.chili()
    case .celery: print.celery()
    case .cucumber: print.cucumber()
    case .berries: print.berries()
    case .grapes: print.grapes()
    case .egg: print.eggs()
    }
    return [solidPass(print.nodes)]
  }
}

/// Cut colour shapes on the 200 × 300 sheet. Darker second impressions and
/// local dot screens describe depth without a white gloss spot or keyline.
private final class ProducePrint {
  let builder: CatalogArtBuilder
  var nodes: [PlateNode] = []
  let dark = PlateColor("#132839")
  let green = PlateColor("#488947")
  let pale = PlateColor("#fff1c1")
  var random = SeededRandom(seed: 8137)

  init(_ builder: CatalogArtBuilder) { self.builder = builder }

  func fill(_ pts: [P2], _ color: PlateColor, _ alpha: Double = 1) {
    nodes.append(.path(PathData(pts, closed: true), paint(fill: .color(color), fillOpacity: alpha)))
  }
  func shade(_ pts: [P2], _ color: PlateColor) {
    let pattern = builder.dots(color, size: 4.1, rotation: 26, radius: 1.27)
    nodes.append(.path(PathData(pts, closed: true), paint(fill: .ref(pattern), fillOpacity: 0.68)))
  }
  func stroke(_ pts: [P2], _ color: PlateColor, _ width: Double) {
    nodes.append(
      .path(
        PathData(pts),
        paint(fill: .empty, stroke: color, width: width, roundJoin: true, roundCap: true)))
  }
  func oval(_ at: P2, _ rx: Double, _ ry: Double, _ angle: Double, _ color: PlateColor) {
    fill(ellipsePoints(at, rx, ry, angle), color)
  }

  /// A folded blade, with paired lateral veins and a serrated margin on mint.
  func leaf(
    _ base: P2, _ tip: P2, _ width: Double, _ bend: Double, _ color: PlateColor,
    teeth: Bool = false, softFold: Bool = false
  ) {
    let d = tip - base, n = P2(-d.y, d.x) / hypot(d.x, d.y)
    func pt(_ t: Double, _ side: Double) -> P2 {
      let wave = sin(.pi * t)
      let tooth = teeth ? 0.87 + 0.17 * (t * 10).truncatingRemainder(dividingBy: 1) : 1
      let w = pow(max(0, wave), teeth ? 0.72 : 0.85) * (1.18 - 0.38 * t)
      return base + d * t + n * (wave * bend + side * width * w * tooth)
    }
    let axis = (0...20).map { pt(Double($0) / 20, 0) }
    for side in [1.0, -1.0] {
      let contour = (0...80).map { pt(Double($0) / 80, side) }
      let half = axis + contour.reversed()
      fill(half, side > 0 ? color : color.mix(dark, softFold ? 0.10 : 0.39))
      if side < 0 && !softFold { shade(half, dark) }
      if !softFold {
        for k in 1...5 {
          let t = Double(k) * 0.13
          stroke(
            [pt(t, 0), pt(t + 0.11, side * 0.47), pt(t + 0.21, side * 0.83)], color.mix(pale, 0.28),
            0.84)
        }
      }
    }
    stroke(axis, color.mix(pale, 0.45), softFold ? 0.9 : 1.42)
  }

  func sprig(basil: Bool) {
    let a = basil ? PlateColor("#8cb53f") : PlateColor("#49a566")
    let b = basil ? PlateColor("#4a9039") : PlateColor("#238861")
    let stem = a.mix(pale, 0.25)
    let spine = [P2(74, 264), P2(90, 203), P2(92, 151), P2(107, 102), P2(108, 74)]
    stroke(GlassGeometry.catmull(spine, 8), b, 7)
    stroke(GlassGeometry.catmull(spine, 8), stem, 2)
    // The tips are small, upright and tightly paired. The lower leaves
    // have longer petioles and turn outwards under their own weight.
    let pairs: [(P2, P2, Double, Double)] = [
      (spine[4], P2(135, 29), 13, 3), (spine[4], P2(83, 36), 12, -2),
      (spine[3], P2(169, 67), 18, -5), (spine[3], P2(48, 69), 19, 6),
      (spine[2], P2(68, 83), 20, -7), (spine[2], P2(182, 125), 22, -11),
      (spine[1], P2(156, 159), 22, -9), (spine[2], P2(17, 111), 22, 3),
      (spine[1], P2(16, 191), 22, 12), (spine[1], P2(170, 222), 23, -13),
    ]
    for (i, part) in pairs.enumerated() {
      let (joint, tip, radius, bend) = part
      let base = joint + (tip - joint) * (basil ? 0.13 : 0.08)
      stroke([joint, base], stem, 3)
      leaf(base, tip, radius * (basil ? 1.28 : 0.90), bend, i % 3 == 0 ? b : a, teeth: !basil)
    }
  }

  func citrus(_ skin: String, _ flesh: String, elongation: Double, segments: Int) {
    let rind = PlateColor(skin), pulp = PlateColor(flesh)
    let radius = 62 / elongation, lemon = elongation > 1.2
    let center = P2(83, 128)
    func peel(_ a: Double) -> P2 {
      let t = cos(a), extra = lemon ? 0.145 * pow(abs(t), 35) : 0
      let x = t * 62 * (1 + extra), y = sin(a) * radius * (1 + 0.012 * sin(6 * a))
      return center + P2(0.89 * x + 0.456 * y, -0.456 * x + 0.89 * y)
    }
    let stem = peel(elongation > 1 ? 0 : -0.38)
    stroke([stem, stem + P2(0, -13)], green, 4)
    leaf(stem + P2(0, -8), P2(60, 43), 16, elongation > 1 ? 8 : -7, green, softFold: true)
    let fruit = (0..<96).map { peel(tau * Double($0) / 96) }
    fill(fruit, rind)
    var specks = PathData()
    for _ in 0..<105 {
      let a = tau * random.next(), q = random.next().squareRoot() * 0.96
      specks.addDot(center + (peel(a) - center) * q)
    }
    nodes.append(
      .path(specks, paint(stroke: pale, width: 1.42, strokeOpacity: 0.54, roundCap: true)))
    // A cut half angled toward the viewer, resting against the whole fruit.
    let c = P2(132, 190), r = lemon ? 53.0 : 55.0
    let axis = P2(0.91, -0.415), normal = P2(-axis.y, axis.x)
    func pt(_ a: Double, _ u: Double) -> P2 {
      c + (axis * cos(a) + normal * (sin(a) * 0.78)) * (u * r)
    }
    func ring(_ u: Double) -> [P2] { (0..<80).map { pt(tau * Double($0) / 80, u) } }
    // The outer arc of a half sphere is circular and tangent to the
    // cut face at both ends of its major axis.
    let peelArc = (0...48).map { i -> P2 in
      let a = .pi * Double(i) / 48
      return c + (axis * cos(a) + normal * sin(a)) * r
    }
    fill(peelArc, rind)
    fill(ring(1), rind)
    fill(ring(0.935), pale)
    for i in 0..<segments {
      let start = tau * Double(i) / Double(segments), span = tau / Double(segments)
      let section = (0...12).map {
        pt(start + 0.024 + (span - 0.048) * Double($0) / 12, 0.837 + random.next() * 0.024)
      }
      let color = pulp.mix(rind, random.next() * 0.18)
      fill(section + [pt(start + span * 0.7, 0.128), pt(start + span * 0.33, 0.091)], color)
      for k in 1...6 {
        let a = start + span * Double(k) / 7
        stroke(
          [pt(a, 0.16 + random.next() * 0.35), pt(a + 0.021, 0.58 + random.next() * 0.21)],
          color.mix(pale, 0.45), 0.74)
      }
    }
  }

  func passionFruit() {
    let peel = PlateColor("#813e65"), pulp = PlateColor("#ffae29")
    oval(P2(80, 120), 60, 65, 0.42, peel)
    let arc = (0...48).map { i -> P2 in
      let a = .pi * Double(i) / 48 - 0.29
      return P2(119, 177) + P2(cos(a), sin(a)) * 69
    }
    fill(arc, peel)
    oval(P2(119, 177), 69, 50, -0.29, peel)
    oval(P2(119, 177), 64, 45, -0.29, pale)
    oval(P2(119, 177), 57, 38, -0.29, pulp)
    for k in 0..<42 {
      let a = Double(k) * 2.4, r = sqrt(Double(k) / 42)
      let pt = P2(119, 177) + P2(cos(a) * 53, sin(a) * 33 - cos(a) * 11) * r
      oval(pt, 6.6, 4.6, a, pulp.mix(peel, random.next() * 0.67))
      oval(pt, 4.2, 2.3, a, dark)
    }
  }

  func pineapple() {
    let gold = PlateColor("#fdb337"), bronze = PlateColor("#a95220")
    let sage = PlateColor("#85a46b"), teal = PlateColor("#236354")
    // A barrel with fuller shoulders than an ellipse, tapering to a short, flat heel.
    let side = [
      P2(0, 106), P2(29, 111), P2(48, 130), P2(56, 167),
      P2(56, 210), P2(48, 233), P2(30, 245), P2(0, 248),
    ]
    let curve = GlassGeometry.catmull(side, 9)
    let body = curve.map { P2(78 + $0.x, $0.y) } + curve.reversed().map { P2(78 - $0.x, $0.y) }
    fill(body, bronze)
    let start = nodes.count
    // Offset neighbouring rows, compressing the eyes towards the sides and
    // dipping them at the front to follow the curvature of the fruit.
    for i in 0...12 {
      for j in -4...4 {
        let angle = (Double(j) + Double(i % 2) / 2 + 0.026 * Double(i)) * 0.45
        guard abs(angle) < 1.78 else { continue }
        let y = Double(i) * 12.7 + 104
        let radius = 57 - pow(abs(y - 185) / 80, 4) * 15
        let c = P2(78 + radius * sin(angle), y + cos(angle) * 10 + random.next() * 3)
        let w = max(5, 12.9 * cos(angle)), h = 11.5 + random.next() * 2
        func pt(_ x: Double, _ y: Double) -> P2 { c + P2(x * w, y * h - sin(angle) * x * 3) }
        let col = gold.mix(bronze, random.next() * 0.44 + max(0, sin(angle)) * 0.3)
          .mix(sage, i < 3 ? 0.47 : 0.06)
        fill(
          [
            pt(-1.15, -0.29), pt(0.12, -1.03), pt(1.12, -0.27), pt(0.91, 0.32),
            pt(0.08, 0.99), pt(-0.92, 0.39),
          ], col)
        let offset = random.next() * 0.3 - 0.15
        fill([pt(-0.94, 0), pt(-0.1, 0.39), pt(0.86, -0.09), pt(0.15, 0.88)], col.mix(pale, 0.33))
        fill(
          [
            pt(-0.46, -0.03), pt(offset - 0.05, -0.57), pt(0.46, -0.2),
            pt(offset + 0.1, 0.27),
          ], col.mix(bronze, 0.67))
        stroke([pt(-0.55, -0.06), pt(offset - 0.1, -0.58)], col.mix(pale, 0.77), 1.35)
        stroke(
          [pt(0.32, -0.25), pt(offset + 0.1, 0.22), pt(-0.22, 0.06)], bronze.mix(teal, 0.5), 1.6)
      }
    }
    let eyes = Array(nodes[start...])
    nodes.replaceSubrange(start..., with: [.group(eyes, PlateStyle(clip: builder.clip(body)))])

    // The central spears stand up. Progressively shorter blades fold out
    // over the shoulders with a light ridge along the fold.
    let crown = [
      (100, 106, 69, 20, -4), (93, 103, 123, 28, -2), (101, 112, 101, 15, 6),
      (101, 119, 38, 38, 11), (97, 122, 160, 35, -11), (108, 119, 78, 52, -5),
      (87, 125, 24, 63, 10), (107, 127, 170, 77, -17), (100, 130, 126, 59, -10),
      (98, 134, 49, 78, 2), (94, 133, 23, 110, 15), (102, 132, 159, 118, -16),
      (101, 136, 91, 83, -10), (99, 136, 133, 97, -7), (100, 137, 62, 116, 7),
    ]
    for (i, blade) in crown.enumerated() {
      let (x, y, tx, ty, bend) = blade
      let base = P2(78 + Double(x - 100), Double(y - 11))
      let tip = P2(78 + Double(tx - 100) * 0.84, Double(ty))
      let d = tip - base
      let normal = P2(-d.y, d.x) / hypot(d.x, d.y)
      let col = sage.mix(teal, Double((i * 5) % 7) * 0.15)
      func edge(_ t: Double, _ side: Double) -> P2 {
        let width = (1 - t) * (9 + t * 15)
        return base + d * t + normal * (Double(bend) * sin(t * .pi) + side * width)
      }
      let axis = (0...20).map { edge(Double($0) / 20, 0) }
      for side in [-1.0, 1.0] {
        let margin = (0...20).map { edge(Double($0) / 20, side) }
        fill(axis + margin.reversed(), side < 0 ? col : col.mix(dark, 0.46))
      }
      stroke(axis, col.mix(pale, 0.38), 0.87)
    }
    pineappleQuarter()
  }

  /// Crosswise wedge. Fibres fan out from the core to the scalloped skin.
  private func pineappleQuarter() {
    let core = P2(142, 173)
    let flesh = PlateColor("#ffdc52"), honey = PlateColor("#efad22")
    let rind = PlateColor("#8d5527")
    func rim(_ t: Double, depth: Double = 0) -> P2 {
      let a = (t - 0.5) * 1.46
      let r = 83 + depth + 2.1 * cos(t * tau * 7)
      return core + P2(sin(a - 0.15), cos(a - 0.15)) * r
    }
    let arc = (0...84).map { rim(Double($0) / 84) }
    let heel = (0...84).map { rim(Double($0) / 84, depth: 8) }
    let back = core + P2(-22, 4)
    fill(heel + [back], rind)
    for i in 0..<7 {
      let t = (Double(i) + 0.5) / 7
      let a = rim(t - 0.07, depth: 6), b = rim(t, depth: 10), c = rim(t + 0.07, depth: 6)
      fill([a, b, c, rim(t, depth: -3)], i % 2 == 0 ? green : honey)
      stroke([a, rim(t, depth: 5), c], pale, 1.2)
    }
    fill([back, core, arc.first!, arc.first! + P2(-9, -4)], pale)
    fill([core] + arc, flesh)
    for k in 0..<44 {
      let t = (Double(k) + 0.5) / 44
      let d = rim(t) - core
      fill(
        [
          core + d * (0.12 + random.next() * 0.39), rim(t - 0.012, depth: -4),
          rim(t + 0.009, depth: -random.next() * 19),
        ], k % 3 == 0 ? honey : pale, 0.58)
    }
    fill([core, core + (arc.last! - core) * 0.16, core + (arc.first! - core) * 0.19], pale, 0.7)
  }

  // A strip with varying width follows the centreline of a stalk, root or pepper.
  func stalk(_ points: [P2], _ radii: [Double], _ color: PlateColor, rings: Int = 0) {
    let spine = GlassGeometry.catmull(points, 10)
    func edge(_ i: Int, _ side: Double) -> P2 {
      let d = spine[min(i + 1, spine.count - 1)] - spine[max(i - 1, 0)]
      let j = min(i / 10, radii.count - 2)
      let r = lerp(radii[j], radii[j + 1], Double(i - j * 10) / 10)
      return spine[i] + P2(d.y, -d.x) * (side * r / hypot(d.x, d.y))
    }
    let right = spine.indices.map { edge($0, 1) }
    // Rounded terminations for the knuckles of a rhizome and the stem end.
    if rings > 0 {
      for (p, r) in [(points.first!, radii.first!), (points.last!, radii.last!)] where p.y < 220 {
        oval(p, r, r, 0, color)
      }
    }
    let shadow = color.mix(dark, 0.46)
    fill(right + spine.indices.reversed().map { edge($0, -1) }, color)
    fill(right + spine.indices.reversed().map { edge($0, 0.46) }, shadow)
    shade(right + spine.indices.reversed().map { edge($0, 0.15) }, shadow)
    stroke(
      spine.indices.dropFirst(4).dropLast(5).map { edge($0, -0.59) }, color.mix(pale, 0.57), 1.6)
    if rings > 0 {
      for k in 1...rings {
        let i = (spine.count - 3) * k / (rings + 1)
        stroke(
          [edge(i, -0.91), edge(i + 2, -0.39), edge(i + 1, 0.32), edge(i, 0.86)], shadow, 1.55)
      }
    }
  }

  func eggs() {
    // The narrow end of the egg curves more tightly than the broad end.
    func egg(_ c: P2, _ angle: Double, _ col: PlateColor) {
      let axis = P2(sin(angle), -cos(angle)), side = P2(cos(angle), sin(angle))
      let points = (0..<96).map { i -> P2 in
        let a = tau * Double(i) / 96, height = sin(a)
        return c + axis * (height * 72) + side * (cos(a) * 53 * (1 - 0.14 * height))
      }
      fill(points, col)
      let shadeInk = col.mix(dark, 0.42)
      let arc = Array(points[47...]) + points.prefix(23)
      let penumbra = ellipsePoints(c + P2(-19, -15), 58, 73, angle)
      let lit = ellipsePoints(c + P2(-25, -20), 55, 74, angle)
      let shadows: [PlateNode] = [
        .path(PathData(arc, closed: true), paint(fill: .color(shadeInk))),
        .path(PathData(penumbra, closed: true), paint(fill: .color(col))),
        .path(PathData(penumbra, closed: true), paint(fill: .ref(builder.dots(shadeInk)))),
        .path(PathData(lit, closed: true), paint(fill: .color(col))),
      ]
      nodes.append(.group(shadows, PlateStyle(clip: builder.clip(points))))
    }
    egg(P2(76, 122), -0.19, PlateColor("#efe5cc"))
    egg(P2(112, 194), 1.15, PlateColor("#e7ac70"))
  }

  func berry(_ p: P2, _ r: Double, _ color: PlateColor) {
    let arc = (0...22).map { i -> P2 in
      let a = -0.94 + Double(i) * 3.52 / 22
      return p + P2(cos(a), sin(a)) * r
    }
    let shadow = color.mix(dark, 0.46)
    oval(p, r, r, 0, color)
    fill(arc + GlassGeometry.catmull([arc.last!, p + P2(0.5, 0.31) * r, arc.first!], 9), shadow)
    if r > 12 { shade(arc, shadow) }
  }

  func grapes() {
    stroke([P2(78, 110), P2(108, 72), P2(145, 46)], PlateColor("#b28447"), 7)
    leaf(P2(106, 73), P2(34, 52), 21, 5, green, teeth: true)
    let yellow = PlateColor("#cdd45a")
    for (i, point) in [
      P2(53, 102), P2(139, 103), P2(113, 136), P2(60, 149), P2(119, 179), P2(75, 189),
      P2(99, 225), P2(94, 94), P2(161, 127), P2(85, 139), P2(37, 132), P2(104, 181), P2(133, 150),
    ].enumerated() {
      berry(
        point, 21 + random.next() * 6, yellow.mix(green, random.next() * 0.38 + (i < 7 ? 0.13 : 0)))
    }
  }

  func berries() {
    leaf(P2(105, 131), P2(73, 70), 18, 5, green, teeth: true)
    leaf(P2(105, 131), P2(145, 77), 20, -3, green, teeth: true)
    for (center, color) in [
      (P2(67, 147), PlateColor("#885382")), (P2(131, 180), PlateColor("#e63752")),
    ] {
      for k in (0..<29).reversed() {
        let r = sqrt(Double(k) / 29), a = Double(k) * 2.4
        let p = center + P2(cos(a) * 42, sin(a) * 46) * r
        berry(p, 12.7, color.mix(dark, random.next() * 0.27))
      }
    }
    for p in [P2(135, 117), P2(65, 205)] {
      berry(p, 25, PlateColor("#535b96"))
      let c = p - P2(5, 9)
      fill(
        (0..<10).map { i in
          let a = Double(i) * tau / 10
          return c + P2(cos(a), sin(a)) * (i.isMultiple(of: 2) ? 9.0 : 4.0)
        }, dark)
    }
  }

  func ginger() {
    let ochre = PlateColor("#d39756")
    stalk([P2(70, 165), P2(49, 146), P2(32, 128), P2(35, 110)], [25, 21, 15, 10], ochre, rings: 5)
    stalk(
      [P2(95, 170), P2(142, 156), P2(157, 148), P2(167, 127)], [26, 25, 18, 9], ochre, rings: 5)
    stalk([P2(85, 122), P2(101, 101), P2(98, 81), P2(104, 55)], [24, 17, 21, 14], ochre, rings: 4)
    stalk(
      [P2(103, 108), P2(101, 137), P2(87, 168), P2(61, 194), P2(54, 224)], [15, 24, 26, 26, 23],
      ochre, rings: 8)
    oval(P2(54, 224), 23, 12, 0.18, pale)
    oval(P2(54, 224), 20, 9, 0.18, PlateColor("#f3cc78"))
    for i in 0...1 {
      let p = P2(123 + Double(i) * 25, 219 - Double(i) * 12)
      oval(p + P2(0, 7), 25, 17, -0.38, ochre)
      oval(p, 25, 17, -0.38, pale)
      oval(p, 22, 14, -0.38, PlateColor("#f4cf86"))
    }
  }

  func chili() {
    for (base, sign) in [(P2(61, 87), 1.0), (P2(151, 96), -1.0)] {
      func p(_ x: Double, _ y: Double) -> P2 { base + P2(sign * x, y) }
      let red = sign > 0 ? PlateColor("#c53224") : PlateColor("#ff5334")
      stalk(
        [p(0, 0), p(-6, 19), p(-1, 67), p(25, 120), p(56, 147), p(84, 154)],
        [13, 23, 19, 13, 6, 0], red)
      stroke(GlassGeometry.catmull([p(-18, -48), p(-7, -39), p(0, -21), p(0, 0)], 8), green, 6)
      fill(
        [p(-19, 8), p(-8, -6), p(2, -10), p(12, -5), p(17, 9), p(4, 5), p(-5, 15), p(-12, 6)], green
      )
    }
  }

  func celery() {
    for k in -1...1 {
      let x = Double(k) * 50
      let tip = P2(98 + x, 106 - Double(k) * 16)
      let base = P2(95 + x * 0.29, 257)
      let color = PlateColor("#b0cc5a").mix(green, Double(k + 1) * 0.17)
      stalk([tip, (tip + base) / 2, base - P2(0, 16), base], [8, 13, 16, 19], color)
      for j in -1...1 {
        let end = tip + P2(Double(j) * 31, -49 + Double(abs(j)) * 23)
        stroke([tip, end], color, 6)
        leaf(tip, end - P2(1, 15), 14, 4, green.mix(color, random.next() * 0.55), teeth: true)
      }
    }
  }

  func cucumber() {
    let rind = PlateColor("#357843")
    oval(P2(125, 62), 25, 21, 0.34, rind)
    stalk(
      [P2(133, 45), P2(125, 59), P2(97, 114), P2(53, 168), P2(42, 196)], [9, 26, 31, 30, 20], rind)
    for c in [P2(66, 219), P2(116, 188), P2(142, 222)] {
      oval(c + P2(0, 12), 39, 25, -0.23, rind)
      oval(c, 39, 25, -0.23, green)
      oval(c, 35, 22, -0.23, PlateColor("#c0db83"))
      for i in 0..<3 {
        let a = Double(i) * tau / 3
        for j in -1...1 {
          let t = a + Double(j) * 0.34
          oval(c + P2(cos(t) * 16, sin(t) * 10), 6, 2.5, t, pale)
        }
      }
    }
  }
}
