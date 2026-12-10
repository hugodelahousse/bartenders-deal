import CoreGraphics
import Foundation

/// The two print styles. Both draw from the same drink model.
public enum PlateArtStyle: String, Codable, Hashable, Sendable, CaseIterable {
  /// A spec card: fine ink linework, hatching and stipple on cream stock.
  case engraved
  /// A riso overprint: flat spot inks in multiply, halftone grain, slight misregistration.
  case riso
}

/// What the plate is printed on.
public struct PlateGround: Hashable, Codable, Sendable {
  /// Nil: the style's own paper (cream). Otherwise a flat colour: on a dark one, ink turns light,
  /// glass and ice turn to faint light instead of paper, and riso inks screen instead of
  /// multiplying.
  public var color: PlateColor?
  /// Draws the style's paper tooth (riso). Off when the host lays one texture over the whole
  /// page instead (`PlateTexture.paper`), so plates don't end in a visible edge.
  public var texture: Bool

  public init(_ color: PlateColor?, texture: Bool = true) {
    self.color = color
    self.texture = texture
  }

  /// The style's own paper: the plates as designed.
  public static let paper = PlateGround(nil)
  /// Black, for dark interfaces.
  public static let black = PlateGround(PlateColor(r: 0, g: 0, b: 0))

  /// A copy without its own paper texture.
  public var untextured: PlateGround { PlateGround(color, texture: false) }

  /// Dark enough that ink has to be light to read on it.
  var isDark: Bool {
    guard let c = color else { return false }
    return 0.2126 * Double(c.r) + 0.7152 * Double(c.g) + 0.0722 * Double(c.b) < 110
  }
}

/// How a glass-only plate is framed in its slot.
public struct PlateFraming: Hashable, Codable, Sendable {
  /// Width ÷ height of the image.
  public var aspect: Double
  /// Space around the drink, as a fraction of its size.
  public var padding: Double
  /// Fractions of the height kept clear of the drink (for the app's own text over the art).
  public var topInset: Double
  public var bottomInset: Double
  /// How far a stemmed glass may be enlarged so its bowl, not the whole glass, fills the frame.
  /// The stem and foot then run off the bottom. 1 frames the whole glass.
  public var bowlZoom: Double

  public init(
    aspect: Double, padding: Double = 0.1, topInset: Double = 0, bottomInset: Double = 0,
    bowlZoom: Double = 1
  ) {
    self.aspect = aspect
    self.padding = padding
    self.topInset = topInset
    self.bottomInset = bottomInset
    self.bowlZoom = bowlZoom
  }
}

public enum PlateLayout: Hashable, Codable, Sendable {
  /// The full 3:4 card: drink, title, number, glass and footer lines.
  case card
  /// Just the drink on paper, framed for a slot (cards, rows, heroes). No type.
  case glass(PlateFraming)

  /// Width ÷ height.
  public var aspect: Double {
    switch self {
    case .card: 0.75
    case .glass(let f): f.aspect
    }
  }
}

/// One plate image: what to draw and at what size. Also the cache key.
public struct PlateRequest: Hashable, Codable, Sendable {
  public var spec: PlateSpec
  public var style: PlateArtStyle
  public var layout: PlateLayout
  public var ground: PlateGround
  public var pixelWidth: Int

  public init(
    spec: PlateSpec, style: PlateArtStyle, layout: PlateLayout, ground: PlateGround = .paper,
    pixelWidth: Int
  ) {
    self.spec = spec
    self.style = style
    self.layout = layout
    self.ground = ground
    self.pixelWidth = max(1, pixelWidth)
  }

  public var pixelHeight: Int { max(1, Int((Double(pixelWidth) / layout.aspect).rounded())) }

  /// A width at least `pixels` from a short list (384, 768, 1152, 1536), so slots of similar
  /// sizes share one cached image instead of each drawing their own.
  public static func bucketedWidth(_ pixels: Double) -> Int {
    let step = 384
    return min(4, max(1, Int((pixels / Double(step)).rounded(.up)))) * step
  }
}

/// Draws plates. Pure and thread-safe: call it from any thread. `PlateCache` wraps it with
/// memory and disk caching and background rendering.
public enum PlateRenderer {
  /// Bump when the drawing changes, so cached images are redrawn.
  public static let version = 9

  /// The plate as an image, `request.pixelWidth` wide. Opaque (the paper fills it).
  public static func image(_ request: PlateRequest) -> CGImage? {
    let scene = scene(
      request.spec, style: request.style, layout: request.layout, ground: request.ground)
    return SceneRenderer(scene, width: request.pixelWidth, height: request.pixelHeight).render()
  }

  /// The plate in three layers for an Icon Composer app icon, `pixelWidth` square: the ground
  /// (opaque, with the paper's texture), the drink in the glass, and the glass with what's in
  /// front of it (both transparent). Stacked, they make the plate `image` draws.
  public static func iconLayers(
    _ spec: PlateSpec, style: PlateArtStyle, framing: PlateFraming, ground: PlateGround,
    pixelWidth: Int
  ) -> IconLayers? {
    let scene = scene(spec, style: style, layout: .glass(framing), ground: ground)
    let height = max(1, Int((Double(pixelWidth) / framing.aspect).rounded()))
    let renderer = SceneRenderer(scene, width: pixelWidth, height: height)
    let nodes = scene.nodes
    let glass = scene.glassStart ?? nodes.count, overlay = scene.overlayStart ?? nodes.count
    guard let first = nodes.first,
      let groundImage = renderer.render(nodes: [first] + nodes[overlay...], opaque: true),
      let contents = renderer.render(nodes: nodes[1..<glass], opaque: false),
      let glassImage = renderer.render(nodes: nodes[glass..<overlay], opaque: false)
    else { return nil }
    return IconLayers(ground: groundImage, contents: contents, glass: glassImage)
  }

  public struct IconLayers: Sendable {
    public var ground: CGImage
    public var contents: CGImage
    public var glass: CGImage
  }

  /// The plate as SVG (fonts referenced by family name, not embedded).
  public static func svg(
    _ spec: PlateSpec, style: PlateArtStyle, layout: PlateLayout = .card,
    ground: PlateGround = .paper,
    id: String = "cp"
  ) -> String {
    SVGWriter.svg(scene(spec, style: style, layout: layout, ground: ground, id: id))
  }

  static func scene(
    _ spec: PlateSpec, style: PlateArtStyle, layout: PlateLayout, ground: PlateGround = .paper,
    id: String = "cp", garnishLook: GarnishLook = .refined
  ) -> PlateScene {
    let model = DrinkModel(spec, garnishLook: garnishLook)
    return switch style {
    case .engraved: engravedScene(model, id: id, layout: layout, ground: ground)
    case .riso: risoScene(model, id: id, layout: layout, ground: ground)
    }
  }
}
