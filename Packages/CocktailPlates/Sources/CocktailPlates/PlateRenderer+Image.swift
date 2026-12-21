import CoreGraphics
import Foundation

extension PlateRenderer {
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
}
