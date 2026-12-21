import CoreGraphics
import Foundation
import ImageIO
import RecipeKit
import Synchronization
import Testing
import UniformTypeIdentifiers

@testable import CocktailPlates

/// Renders bitmaps. Set `PLATE_RENDER_DIR` to write every seed's plates there as PNGs.
@Suite struct RenderTests {
  static let layouts: [(String, PlateLayout)] = [
    ("card", .card),
    ("glass", .glass(PlateFraming(aspect: 2.0 / 3.0, bottomInset: 0.28))),
  ]

  /// A sample of seeds (every one with `PLATE_RENDER_DIR`), in every style and layout.
  @Test(arguments: PlateArtStyle.allCases)
  func seedsRender(style: PlateArtStyle) throws {
    let dir = ProcessInfo.processInfo.environment["PLATE_RENDER_DIR"].map {
      URL(fileURLWithPath: $0)
    }
    for (i, seed) in try Seeds.all().enumerated() where dir != nil || i % 15 == 0 {
      let spec = PlateSpec(recipe: seed.recipe, number: i + 1)
      for (name, layout) in Self.layouts {
        let request = PlateRequest(
          spec: spec, style: style, layout: layout, pixelWidth: dir == nil ? 120 : 600)
        let image = try #require(PlateRenderer.image(request), "\(seed.recipe.id) \(name)")
        #expect(image.width == request.pixelWidth && image.height == request.pixelHeight)
        if let dir {
          try writePNG(
            image, to: dir.appendingPathComponent("\(seed.recipe.id).\(style.rawValue).\(name).png")
          )
        }
      }
    }
  }

  /// Renders that overlap come out the same as one alone: Core Graphics can swap colours between
  /// threads that paint translucent shapes at once (#235, `SceneRenderer.mixing`).
  @Test(arguments: PlateArtStyle.allCases)
  func overlappingRendersMatch(style: PlateArtStyle) throws {
    let requests = try Seeds.all().prefix(16).enumerated().map {
      PlateRequest(
        spec: PlateSpec(recipe: $1.recipe, number: $0 + 1), style: style,
        layout: Self.layouts[1].1, ground: .black, pixelWidth: 240)
    }
    func pixels(_ request: PlateRequest) -> Data? {
      PlateRenderer.image(request)?.dataProvider?.data as Data?
    }
    let alone = try requests.map { try #require(pixels($0)) }
    let differing = Atomic(0)
    DispatchQueue.concurrentPerform(iterations: 128) { i in
      let k = i % requests.count
      if pixels(requests[k]) != alone[k] { differing.add(1, ordering: .relaxed) }
    }
    #expect(differing.load(ordering: .relaxed) == 0)
  }

  /// With `PLATE_PROFILE` set, prints how long a plate takes at thumbnail and detail sizes. Run
  /// it in release: `swift test -c release -Xswiftc -enable-testing --filter timing`.
  @Test func timing() throws {
    guard ProcessInfo.processInfo.environment["PLATE_PROFILE"] != nil else { return }
    let specs = try Seeds.all().prefix(40).enumerated().map {
      PlateSpec(recipe: $1.recipe, number: $0 + 1)
    }
    let environment = ProcessInfo.processInfo.environment
    let classic = environment["PLATE_GARNISH_LOOK"] == "classic"
    let ground: PlateGround = environment["PLATE_PROFILE_GROUND"] == "black" ? .black : .paper
    for style in PlateArtStyle.allCases {
      for (name, layout, width) in [
        ("glass", Self.layouts[1].1, 240), ("glass", Self.layouts[1].1, 480),
        ("card", PlateLayout.card, 1170),
      ] {
        let clock = ContinuousClock()
        let elapsed = clock.measure {
          for spec in specs {
            let scene = PlateRenderer.scene(
              spec, style: style, layout: layout, ground: ground,
              garnishLook: classic ? .classic : .refined)
            _ = SceneRenderer(
              scene, width: width,
              height: Int(
                (Double(width) / layout.aspect)
                  .rounded())
            ).render()
          }
        }
        let ms =
          Double(elapsed.components.attoseconds) / 1e15 + Double(elapsed.components.seconds) * 1000
        print(
          "plate \(style.rawValue) \(name) @\(width)px: \(String(format: "%.1f", ms / Double(specs.count))) ms"
        )
      }
    }
  }
}

func writePNG(_ image: CGImage, to url: URL) throws {
  let dest = try #require(
    CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
  CGImageDestinationAddImage(dest, image, nil)
  #expect(CGImageDestinationFinalize(dest))
}

/// Lets visual samples and timings compare the legacy and current artwork at identical sizes.
private func sampleImage(_ request: PlateRequest) -> CGImage? {
  if ProcessInfo.processInfo.environment["PLATE_GARNISH_LOOK"] == "classic" {
    let scene = PlateRenderer.scene(
      request.spec, style: request.style, layout: request.layout, ground: request.ground,
      garnishLook: .classic)
    return SceneRenderer(scene, width: request.pixelWidth, height: request.pixelHeight).render()
  }
  return PlateRenderer.image(request)
}

/// With `PLATE_RENDER_DIR` set, writes a few plates on black, in both styles and layouts.
/// Set `PLATE_GARNISH_LOOK=classic` to regenerate the legacy samples.
@Test func darkGroundSamples() throws {
  guard let dir = ProcessInfo.processInfo.environment["PLATE_RENDER_DIR"] else { return }
  let ids: Set = [
    "iba.negroni", "iba.dry-martini", "iba.mojito", "iba.espresso-martini", "iba.pina-colada",
    "iba.margarita", "iba.whiskey-sour", "common.gin-and-tonic", "iba.bloody-mary",
    "iba.sherry-cobbler", "iba.manhattan", "common.oaxaca-old-fashioned",
  ]
  let seeds = try Seeds.all().enumerated().compactMap { i, seed in
    ids.contains(seed.recipe.id)
      ? (seed.recipe.id, PlateSpec(recipe: seed.recipe, number: i + 1))
      : nil
  }
  // These two garnishes have no seeded recipe. Give them individual plates for visual inspection.
  let rosemary = PlateSpec(
    name: "Rosemary Highball", glass: .highball, color: PlateColor("#d8cfad"), ice: .cubes,
    garnish: [.rosemary])
  let anise = PlateSpec(
    name: "Star Anise Old Fashioned", glass: .fluted, color: PlateColor("#8c5a36"), ice: .block,
    garnish: [.anise])
  for (id, spec) in seeds + [("sample.rosemary", rosemary), ("sample.anise", anise)] {
    for style in PlateArtStyle.allCases {
      for (name, layout) in RenderTests.layouts {
        let image = try #require(
          sampleImage(
            PlateRequest(spec: spec, style: style, layout: layout, ground: .black, pixelWidth: 600))
        )
        try writePNG(
          image,
          to: URL(fileURLWithPath: dir).appendingPathComponent(
            "\(id).\(style.rawValue).\(name).dark.png"))
      }
    }
  }
}

@Test(arguments: PlateGarnish.allCases) func refinedGarnishesAreDeterministic(garnish: PlateGarnish)
{
  let spec = PlateSpec(
    name: "Garnish study", glass: .fluted, color: PlateColor("#a86d4d"), ice: .block,
    garnish: [garnish])
  for style in PlateArtStyle.allCases {
    let svg = PlateRenderer.svg(spec, style: style, ground: .black)
    #expect(svg == PlateRenderer.svg(spec, style: style, ground: .black))
    let classic = PlateRenderer.scene(
      spec, style: style, layout: .card, ground: .black,
      garnishLook: .classic)
    #expect(svg != SVGWriter.svg(classic))
    var bare = spec
    bare.garnish = []
    #expect(svg != PlateRenderer.svg(bare, style: style, ground: .black))
  }
}

/// An app icon's layers: an opaque ground, and the drink and the glass on transparent canvases
/// that leave the corners clear, light and dark.
@Test(arguments: PlateArtStyle.allCases, [PlateGround.paper, .black])
func iconLayersSplitThePlate(style: PlateArtStyle, ground: PlateGround) throws {
  let seed = try #require(try Seeds.all().first { $0.recipe.id == "iba.old-fashioned" })
  let layers = try #require(
    PlateRenderer.iconLayers(
      PlateSpec(recipe: seed.recipe), style: style, framing: PlateFraming(aspect: 1, padding: 0.17),
      ground: ground, pixelWidth: 96))
  for image in [layers.ground, layers.contents, layers.glass] {
    #expect(image.width == 96 && image.height == 96)
  }
  #expect(layers.ground.alphaInfo == .noneSkipFirst)
  #expect(cornerAlpha(layers.contents) == 0)
  #expect(cornerAlpha(layers.glass) == 0)
  #expect(inkedPixels(layers.contents) > 200)
  #expect(inkedPixels(layers.glass) > 200)
}

/// A shaker must admit ice behind the rim, then cover the opening with either lid.
@Test(arguments: [BarTools.riso, .engraved]) func printedToolsKeepTheirMovingPartsRegistered(
  tools: BarTools
) throws {
  func coversOpening(_ part: BarTool) throws -> Bool {
    let image = try #require(part.image)
    #expect(cornerAlpha(image) == 0)
    let center = CGPoint(x: 0, y: -29)
    try #require(part.frame.contains(center))
    let column = Int((center.x - part.frame.minX) * CGFloat(image.width) / part.frame.width)
    let row = Int((center.y - part.frame.minY) * CGFloat(image.height) / part.frame.height)
    return rgba(image)[4 * (row * image.width + column) + 3] > 0
  }
  #expect(try !coversOpening(tools.tin))
  #expect(try coversOpening(tools.mouth))
  #expect(try coversOpening(tools.lid))
  #expect(try coversOpening(tools.strainer))
  let jigger = try #require(tools.jigger.image)
  #expect(cornerAlpha(jigger) == 0)
  #expect(inkedPixels(jigger) > jigger.width * jigger.height / 4)
}

/// Grain can vary the colour of the metal, but it must never reveal the
/// ice behind it. Sample across the curved lip and down the path of the cubes.
@Test(arguments: [BarTools.riso, .engraved]) func shakerFrontBlocksIceBelowTheRim(tools: BarTools)
  throws
{
  let tin = tools.tin
  let image = try #require(tin.image)
  let pixels = rgba(image)
  func alpha(_ x: Double, _ y: Double) -> UInt8 {
    let col = Int((x - tin.frame.minX) * Double(image.width) / tin.frame.width)
    let row = Int((y - tin.frame.minY) * Double(image.height) / tin.frame.height)
    return pixels[4 * (row * image.width + col) + 3]
  }
  for x in [-34.0, -14, 0, 14, 34] {
    let edge = -29 + 0.145 * sqrt(42 * 42 - x * x)
    #expect(alpha(x, edge - 1.5) == 0)
    #expect(alpha(x, edge + 1.5) == 255)
  }
  let wall = (-21...32).flatMap { y in
    (-34...34).map { x in alpha(Double(x), Double(y)) }
  }
  #expect(wall.min() == 255)
}

/// Alpha of the top-left pixel.
private func cornerAlpha(_ image: CGImage) -> UInt8 { rgba(image)[3] }

/// How many pixels have any coverage.
private func inkedPixels(_ image: CGImage) -> Int {
  let px = rgba(image)
  return stride(from: 3, to: px.count, by: 4).filter { px[$0] > 0 }.count
}

private func rgba(_ image: CGImage) -> [UInt8] {
  var px = [UInt8](repeating: 0, count: image.width * image.height * 4)
  px.withUnsafeMutableBytes { buffer in
    let ctx = CGContext(
      data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
      bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    ctx?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
  }
  return px
}
