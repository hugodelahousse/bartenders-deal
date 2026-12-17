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
  /// Leaves the ground out (for a dark one): the drink is drawn on a transparent canvas, so it
  /// sits on any dark surface (a card, a list row) instead of in a box. Its glass and liquid stay
  /// see-through, each with its own opacity, so a drink behind it shows through dimmed
  /// (`groundNode`). The colour still sets the ink (light on dark) and the glass's back wall.
  public var isClear: Bool

  public init(_ color: PlateColor?, texture: Bool = true, isClear: Bool = false) {
    self.color = color
    self.texture = texture
    self.isClear = isClear
  }

  /// The style's own paper: the plates as designed.
  public static let paper = PlateGround(nil)
  /// Black, for dark interfaces.
  public static let black = PlateGround(PlateColor(r: 0, g: 0, b: 0))

  /// A copy without its own paper texture.
  public var untextured: PlateGround { PlateGround(color, texture: false, isClear: isClear) }

  /// A copy whose ground isn't drawn (`isClear`).
  public var clear: PlateGround { PlateGround(color, texture: texture, isClear: true) }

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
  public static let version = 20

  /// The plate as an image, `request.pixelWidth` wide. Opaque (the paper fills it), or on a
  /// clear ground (`PlateGround.isClear`) transparent around the drink and see-through in it.
  public static func image(_ request: PlateRequest) -> CGImage? {
    let scene = scene(
      request.spec, style: request.style, layout: request.layout, ground: request.ground)
    let renderer = SceneRenderer(scene, width: request.pixelWidth, height: request.pixelHeight)
    guard scene.isClear, let overlay = scene.overlayStart, overlay < scene.nodes.count else {
      return renderer.render()
    }
    // The paper's grain goes on the ink only, not on the clear ground around it.
    guard
      let drink = renderer.render(nodes: scene.nodes[..<overlay], opaque: false, fade: true),
      let texture = renderer.render(
        nodes: [neutral(scene)] + scene.nodes[overlay...], opaque: true)
    else { return nil }
    return printing(texture, onto: drink, screen: scene.screen)
  }

  /// A ground the overlay leaves as it is: white under multiply, black under screen.
  private static func neutral(_ scene: PlateScene) -> PlateNode {
    .rect(
      scene.viewBox,
      PlateStyle(
        fill: .color(
          scene.screen ? PlateColor(r: 0, g: 0, b: 0) : PlateColor(r: 255, g: 255, b: 255))))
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
    // The overlay (riso's paper grain) goes on the drink and glass only, not the plain ground:
    // it's drawn alone on a neutral ground, then printed onto each layer where it has ink.
    let neutral = neutral(scene)
    guard let first = nodes.first,
      let groundImage = renderer.render(nodes: [first], opaque: true),
      let contents = renderer.render(nodes: nodes[1..<glass], opaque: false),
      let glassImage = renderer.render(nodes: nodes[glass..<overlay], opaque: false)
    else { return nil }
    guard overlay < nodes.count else {
      return IconLayers(ground: groundImage, contents: contents, glass: glassImage)
    }
    guard let texture = renderer.render(nodes: [neutral] + nodes[overlay...], opaque: true),
      let texturedContents = printing(texture, onto: contents, screen: scene.screen),
      let texturedGlass = printing(texture, onto: glassImage, screen: scene.screen)
    else { return nil }
    return IconLayers(ground: groundImage, contents: texturedContents, glass: texturedGlass)
  }

  /// `layer` with `texture` multiplied into its colour (screened, for a dark plate), its
  /// coverage unchanged.
  private static func printing(_ texture: CGImage, onto layer: CGImage, screen: Bool) -> CGImage? {
    let w = layer.width, h = layer.height
    let info =
      CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    func pixels(_ image: CGImage) -> CGContext? {
      let ctx = CGContext.bitmap(
        width: w, height: h, space: space, bitmapInfo: info, bytesPerRow: w * 4)
      ctx?.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
      return ctx
    }
    guard let out = pixels(layer), let tex = pixels(texture), let o = out.data, let t = tex.data
    else { return nil }
    let op = o.bindMemory(to: UInt8.self, capacity: w * h * 4)
    let tp = t.bindMemory(to: UInt8.self, capacity: w * h * 4)
    // `tp` points into `tex`'s memory: keep it alive until the loop is done with it.
    defer { withExtendedLifetime(tex) {} }
    for i in 0..<(w * h) {
      let a = Int(op[i * 4 + 3])
      guard a > 0 else { continue }
      for c in 0..<3 {
        let d = Int(op[i * 4 + c]), k = Int(tp[i * 4 + c])
        // Premultiplied: multiply is d·k; screen is d + a·k − d·k.
        op[i * 4 + c] = UInt8(screen ? min(a, d + (a * k - d * k) / 255) : d * k / 255)
      }
    }
    return out.makeImage()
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
    let model = DrinkModel(spec, style: style, garnishLook: garnishLook)
    return switch style {
    case .engraved: engravedScene(model, id: id, layout: layout, ground: ground)
    case .riso: risoScene(model, id: id, layout: layout, ground: ground)
    }
  }
}
