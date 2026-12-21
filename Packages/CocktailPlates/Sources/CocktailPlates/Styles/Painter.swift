import Foundation

/// The fixed orthographic camera, fitted to an area of the card.
struct PlateView {
  let s: Double
  let cx: Double
  let by: Double

  init(_ m: DrinkModel, x: Double, y: Double, w: Double, h: Double) {
    let bottom = -m.glass.r0 * tilt
    let right = m.rightExtent
    s = min(w / (m.extentR + right), h / (m.top * cosTilt - bottom))
    cx = x + w / 2 - (right - m.extentR) * s / 2
    by = y + h + bottom * s
  }

  @inline(__always) func p(_ q: V3) -> P2 {
    P2(cx + q.x * s, by - (q.y * cosTilt - q.z * tilt) * s)
  }

  /// A horizontal circle of radius r at height y, from angle a0 to a1.
  func ring(_ r: Double, _ y: Double, _ a0: Double, _ a1: Double, _ n: Int = 72) -> [P2] {
    (0...n).map { i in
      let a = lerp(a0, a1, Double(i) / Double(n))
      return p(V3(r * cos(a), y, r * sin(a)))
    }
  }
}

enum PlateStyleKind { case engraved, riso }

/// How a style inks a garnish: fills, hatching, contours, dots and highlights. One garnish
/// builder serves both styles through this.
final class Painter {
  let kind: PlateStyleKind
  let id: String
  let ink: PlateColor
  let paper: PlateColor
  let look: GarnishLook
  private let dark: Bool
  /// Set while painting a part that's under the liquid: everything takes the drink's colour.
  var tint: PlateColor?
  var tintAmount = 0.4
  private(set) var defs: [PlateDef] = []
  private var clipCount = 0
  private let palette: [String: PlateColor]

  init(
    _ kind: PlateStyleKind, id: String, ink: PlateColor, paper: PlateColor,
    look: GarnishLook, dark: Bool
  ) {
    self.kind = kind
    self.id = id
    self.ink = ink
    self.paper = paper
    self.look = look
    self.dark = dark
    if look == .spot {
      palette = Self.spots.mapValues { $0.mix(ink, 0.09) }
      return
    }
    if look == .refined {
      // Keep botanical midtones, with stronger pigments at thumbnail sizes.
      palette = Self.botanical.merging(Self.spots) { base, pigment in base.mix(pigment, 0.68) }
      return
    }
    switch kind {
    case .engraved: palette = Self.natural.mapValues { PlateColor($0).mix(paper, 0.1) }
    case .riso: palette = Self.riso.mapValues { PlateColor($0) }
    }
  }

  func col(_ k: String) -> PlateColor {
    let c: PlateColor =
      look == .classic && kind == .riso && k == "pith"
      ? paper : (palette[k] ?? PlateColor(hex: k) ?? ink)
    return tint.map { c.mix($0, tintAmount) } ?? c
  }

  private var op: Double { kind == .engraved && tint != nil ? 0.5 : 1 }
  private static let misregister = P2(0.65, -0.5)

  func fill(_ pts: [P2], _ k: String, seam: Bool = false) -> PlateNode {
    let c = col(k)
    var st = PlateStyle(fill: .color(c))
    switch kind {
    case .engraved:
      if seam {
        st.stroke = .color(c)
        st.strokeWidth = 0.8
        st.roundJoin = true
      } else {
        st.offset = P2(0.4, 0.3)
      }
    case .riso:
      if seam {
        st.stroke = .color(c)
        st.strokeWidth = 0.45
      }
    }
    return .path(PathData(pts, closed: true), st)
  }

  func hatch(_ pts: [P2], closed: Bool = false) -> PlateNode {
    switch kind {
    case .engraved:
      .path(
        PathData(pts, closed: closed),
        PlateStyle(fill: .empty, stroke: .color(ink), strokeWidth: 0.3, strokeOpacity: 0.8 * op))
    case .riso:
      .path(
        PathData(pts, closed: closed),
        PlateStyle(fill: .empty, stroke: .color(ink), strokeWidth: 0.45, offset: Self.misregister))
    }
  }

  func contour(_ pts: [P2], closed: Bool = false, _ w: Double = 1) -> PlateNode {
    switch kind {
    case .engraved:
      .path(
        PathData(pts, closed: closed),
        PlateStyle(
          fill: .empty, stroke: .color(ink), strokeWidth: 0.62 * w, strokeOpacity: op,
          roundJoin: true, roundCap: true))
    case .riso:
      .path(
        PathData(pts, closed: closed),
        PlateStyle(
          fill: .empty, stroke: .color(ink), strokeWidth: 0.42 * w, strokeOpacity: 0.6,
          roundJoin: true, offset: Self.misregister))
    }
  }

  /// A thin line in a garnish colour (pith edges).
  func tline(_ pts: [P2], _ k: String, _ w: Double) -> PlateNode {
    .path(PathData(pts), PlateStyle(fill: .empty, stroke: .color(col(k)), strokeWidth: w))
  }

  func dot(_ p: P2) -> PlateNode {
    switch kind {
    case .engraved: .circle(p, 0.38, PlateStyle(fill: .color(ink), fillOpacity: 0.65 * op))
    case .riso: .circle(p, 0.6, PlateStyle(fill: .color(ink), offset: Self.misregister))
    }
  }

  func hi(_ pts: [P2]) -> PlateNode {
    switch kind {
    case .engraved:
      .path(
        PathData(pts, closed: true),
        PlateStyle(fill: .color(PlateColor("#fffdf6")), fillOpacity: 0.9 * op))
    case .riso: .path(PathData(pts, closed: true), PlateStyle(fill: .color(paper)))
    }
  }

  /// Registers a clip path and returns its id.
  func clip(_ pts: [P2]) -> String {
    let cid = id + "c" + String(clipCount)
    clipCount += 1
    defs.append(.clip(id: cid, .path(PathData(pts, closed: true))))
    return cid
  }

  /// A stick: an inked line with a coloured core (engraved), or a single ink line (riso).
  func rod(_ a: P2, _ b: P2, _ w: Double, _ k: String, into out: inout [PlateNode]) {
    if look != .classic {
      out.append(etch(PathData([a, b]), k, tone: 0.25, width: w))
      return
    }
    switch kind {
    case .engraved:
      out.append(
        .line(a, b, PlateStyle(stroke: .color(ink), strokeWidth: w + 1.1, strokeOpacity: op)))
      out.append(.line(a, b, PlateStyle(stroke: .color(col(k)), strokeWidth: w)))
    case .riso:
      out.append(.line(a, b, PlateStyle(stroke: .color(col(k)), strokeWidth: w + 0.4)))
    }
  }

  /// A solid pigment shape. Small adjoining panels may overlap by a hair to avoid seams.
  func wash(_ pts: [P2], _ k: String, tone: Double = 0, join: Bool = false) -> PlateNode {
    let c = toned(k, tone)
    return .path(
      PathData(pts, closed: true),
      PlateStyle(fill: .color(c), stroke: join ? .color(c) : nil, strokeWidth: join ? 0.16 : nil))
  }

  /// A batch of marks on the pigment. On riso plates the detail ink has its own registration;
  /// the style wraps both passes in the same grain as the other printed objects.
  func etch(_ path: PathData, _ k: String, tone: Double, width: Double) -> PlateNode {
    .path(
      path,
      PlateStyle(
        fill: .empty, stroke: .color(toned(k, tone)),
        strokeWidth: kind == .riso ? width * 1.22 : width,
        strokeOpacity: op, roundJoin: true, roundCap: true,
        offset: kind == .riso ? P2(0.28, -0.19) : nil))
  }

  func edge(_ pts: [P2], _ k: String, closed: Bool = false, width: Double = 0.38)
    -> PlateNode
  {
    etch(PathData(pts, closed: closed), k, tone: dark ? 0.55 : -0.55, width: width)
  }

  private func toned(_ k: String, _ tone: Double) -> PlateColor {
    let target = tone < 0 ? Self.shadow : paper
    return col(k).mix(target, abs(tone))
  }

  private static let shadow = PlateColor("#251f22")

  // Colour of the pigment before the style's key ink and any liquid tint.
  // swift-format-ignore
  private static let botanical = [
    "rind-orange": "#a16a3b", "flesh-orange": "#a7794f", "rind-lemon": "#a79856", "flesh-lemon": "#ada274",
    "rind-lime": "#6b8050", "flesh-lime": "#8e9b65", "rind-grapefruit": "#ac7753", "flesh-grapefruit": "#aa746d",
    "pith": "#c8b997", "leaf": "#57734d", "leaf-under": "#788769", "stem": "#748252", "cherry": "#7d3d43",
    "cherry-stem": "#8f8d56", "olive": "#81844f", "pimento": "#a26151", "berry": "#614456", "brass": "#948056",
    "bean": "#694c39", "anise": "#805d45", "seed": "#a78355", "rosemary": "#66795e", "wood": "#927652",
    "celery": "#82916b", "celery-pale": "#aab08c", "celery-shade": "#6c7956", "celery-leaf": "#7a865e",
    "celery-leaf-shade": "#596745", "leaf-shade": "#445b42", "onion": "#b9b096",
  ].mapValues { PlateColor($0) }

  // Saturated spot colours for a small print, with warm unbleached pith.
  // swift-format-ignore
  private static let spots = [
    "rind-orange": "#be4926", "flesh-orange": "#ed8d41", "rind-lemon": "#ca8a21", "flesh-lemon": "#efd16c",
    "rind-lime": "#387344", "flesh-lime": "#a8be6a", "rind-grapefruit": "#d16e3b", "flesh-grapefruit": "#e58076",
    "pith": "#ead9b1", "leaf": "#418043", "leaf-under": "#86a853", "leaf-shade": "#195039", "stem": "#629055",
    "cherry": "#961528", "olive": "#919440", "pimento": "#bb472e", "berry": "#49304a",
    "brass": "#b59b68", "bean": "#492c25", "anise": "#85452d", "seed": "#b58846", "rosemary": "#527258",
    "wood": "#986038", "celery": "#9eb361", "celery-pale": "#d6d68c", "onion": "#ebe1c8",
  ].mapValues { PlateColor($0) }

  // Garnish colours: natural (engraved, softened toward the paper) and riso spot inks.
  // swift-format-ignore
  static let natural: [String: String] = [
    "rind-orange": "#df6d1f", "flesh-orange": "#f2a446", "rind-lemon": "#e2b623", "flesh-lemon": "#f0d96c",
    "rind-lime": "#5b8f30", "flesh-lime": "#bdd468", "rind-grapefruit": "#e4843f", "flesh-grapefruit": "#e98276",
    "pith": "#f7eedb", "leaf": "#61814f", "leaf-under": "#a3b78c", "stem": "#7a7a45", "cherry": "#4a0611",
    "cherry-stem": "#6d5a2e", "olive": "#7d8a33", "pimento": "#c43a2a", "berry": "#2a1230", "brass": "#c9a456",
    "bean": "#4b2d18", "anise": "#7a4426", "seed": "#b0702f", "rosemary": "#4f6c47", "wood": "#8a5a32",
    "celery": "#c6d49a", "celery-pale": "#e4e6c0", "celery-shade": "#aebd84", "celery-leaf": "#859c5c",
    "celery-leaf-shade": "#6c8550", "leaf-shade": "#4d6b42", "onion": "#efe8d2",
  ]
  // swift-format-ignore
  static let riso: [String: String] = [
    "rind-orange": "#ff6c2f", "flesh-orange": "#ffb511", "rind-lemon": "#ffb511", "flesh-lemon": "#ffe800",
    "rind-lime": "#00a95c", "flesh-lime": "#e3ed55", "rind-grapefruit": "#ff6c2f", "flesh-grapefruit": "#ff7477",
    "pith": "#f3ecdf", "leaf": "#4f9a6a", "leaf-under": "#9cc7a4", "stem": "#407060", "cherry": "#a3122a",
    "cherry-stem": "#407060", "olive": "#93a03a", "pimento": "#f15060", "berry": "#5b3a78", "brass": "#d39a1e",
    "bean": "#7a4a2a", "anise": "#a2552c", "seed": "#e0a03a", "rosemary": "#407060", "wood": "#b0703a",
    "celery": "#bcd58e", "celery-pale": "#e4e7a6", "celery-shade": "#bcd58e", "celery-leaf": "#7fae6a",
    "celery-leaf-shade": "#7fae6a", "leaf-shade": "#4f9a6a", "onion": "#e9dccb",
  ]
}
