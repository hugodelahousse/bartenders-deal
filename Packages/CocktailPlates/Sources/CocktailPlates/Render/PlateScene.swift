import Foundation

// A plate as a display list: the drawing a style produces, in the plate's user space (a 300×400
// card, y down). `SceneRenderer` draws it with CoreGraphics; `SVGWriter` writes it as SVG (for
// export and for checking the port against the JS original, which wrote this tree as SVG).

/// One step of a path.
enum PathCommand {
  case move(P2)
  case line(P2)
  case close
  /// A dot drawn as a 0.01-long round-capped stroke (`M x y h.01` in the JS).
  case dot(P2)
  /// A full ellipse written as two half arcs (`M x-rx y a… a…`).
  case ellipse(center: P2, rx: Double, ry: Double)
}

struct PathData {
  var commands: [PathCommand] = []

  init() {}
  init(_ pts: [P2], closed: Bool = false) { add(pts, closed: closed) }

  /// `D(pts, close)` in the JS: a polyline, optionally closed. Nothing for no points.
  mutating func add(_ pts: [P2], closed: Bool = false) {
    guard let first = pts.first else { return }
    // On long compound paths (crushed ice), let subsequent appends grow geometrically.
    if commands.isEmpty { commands.reserveCapacity(pts.count + 1) }
    commands.append(.move(first))
    for p in pts.dropFirst() { commands.append(.line(p)) }
    if closed { commands.append(.close) }
  }
  mutating func addDot(_ p: P2) { commands.append(.dot(p)) }
  mutating func addEllipse(_ c: P2, _ rx: Double, _ ry: Double) {
    commands.append(.ellipse(center: c, rx: rx, ry: ry))
  }
}

enum Paint: Equatable {
  /// SVG `none`.
  case empty
  case color(PlateColor)
  /// A gradient or pattern in the scene's defs.
  case ref(String)
}

enum TextFace: Equatable {
  /// IBM Plex Mono 400: small caps lines.
  case mono
  /// Cormorant Garamond 500 italic: engraved titles.
  case serifItalic
  /// Big Shoulders Display 800: riso titles.
  case condensed
}

enum TextAnchor { case start, middle, end }

/// SVG presentation attributes. Nil means "not set here": fills, strokes and type inherit from
/// the enclosing group; the rest (opacity, blend, filter, clip, offset) belong to the element.
struct PlateStyle {
  var fill: Paint?
  var fillOpacity: Double?
  var stroke: Paint?
  var strokeWidth: Double?
  var strokeOpacity: Double?
  var roundJoin = false
  var roundCap = false
  var dash: [Double]?
  var face: TextFace?
  var fontSize: Double?
  var letterSpacing: Double?
  var anchor: TextAnchor?

  var opacity: Double?
  var multiply = false
  var filter: String?
  var clip: String?
  var offset: P2?
}

indirect enum PlateNode {
  case path(PathData, PlateStyle)
  case circle(P2, Double, PlateStyle)
  /// `rotation` in degrees, about the centre.
  case ellipse(P2, rx: Double, ry: Double, rotation: Double?, PlateStyle)
  case line(P2, P2, PlateStyle)
  case rect(CGRect, PlateStyle)
  case text(String, P2, PlateStyle)
  case group([PlateNode], PlateStyle)
}

enum ClipShape {
  case path(PathData)
  case circle(P2, Double)
}

enum PlateFilter: Hashable {
  /// Riso halftone grain: keeps the source where the noise is dense.
  case ink(scale: Double, bias: Double)
  static let grain = PlateFilter.ink(scale: 3.2, bias: -0.5)

  /// Lower the contrast of the ink gaps while retaining the same average coverage.
  static let drinkGrain = PlateFilter.ink(scale: 0.91, bias: 0.44)

  /// Riso paper tooth: a warm speckle multiplied over the whole sheet.
  case paper
}

enum PlateDef {
  case clip(id: String, ClipShape)
  /// Vertical, in user space.
  case linearGradient(id: String, y1: Double, y2: Double, stops: [(Double, PlateColor)])
  /// A grid of dots `size` apart, rotated by `rotation` degrees.
  case dotPattern(id: String, size: Double, rotation: Double, radius: Double, color: PlateColor)
  case filter(id: String, PlateFilter)
}

struct PlateScene {
  /// The visible part of the plate, in user units.
  var viewBox: CGRect
  var defs: [PlateDef] = []
  var nodes: [PlateNode] = []
  /// Ink blends with `screen` instead of `multiply`: a print on a dark ground, where inks lighten
  /// what's under them instead of darkening it.
  var screen = false
  /// No ground: `nodes[0]` is the glass's back wall (`groundNode`), drawn with the rest on a
  /// transparent canvas.
  var isClear = false
  /// Where the drawing splits, as indices into `nodes`, for an app icon's layers: the ground is
  /// `nodes[0]`, the drink in the glass runs up to `glassStart`, the glass and what's in front
  /// of it up to `overlayStart`, and the paper's texture over everything after that.
  var glassStart: Int?
  var overlayStart: Int?
  /// Drawn over everything: the ground fading in between two heights and solid below them (on a
  /// clear ground, the drawing fading out).
  /// Hides a stemmed glass's stem and foot when it's framed by its bowl.
  var fade: Fade?

  struct Fade {
    var from: Double
    var to: Double
    var color: PlateColor
  }
}
