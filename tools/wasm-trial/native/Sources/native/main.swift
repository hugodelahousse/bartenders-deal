import CocktailPlates
import CoreGraphics
import Foundation
import ImageIO
import RecipeKit
import UniformTypeIdentifiers

// native <out dir>: every seed recipe as JSON and as SVG in each style and layout, and PNGs of a
// few of them, from the renderer the app uses.
let out = URL(fileURLWithPath: CommandLine.arguments[1])
let layouts: [(String, PlateLayout, PlateGround)] = [
  ("card", .card, .black.untextured),
  (
    "list",
    .glass(
      PlateFraming(aspect: 0.75, padding: 0.08, topInset: 0.04, bottomInset: 0.3, bowlZoom: 2.6)),
    .black.untextured.clear
  ),
  ("square", .glass(PlateFraming(aspect: 1, padding: 0.08)), .black.untextured),
  ("paper", .card, .paper),
]
let shown: Set<String> = [
  "iba.cosmopolitan", "iba.old-fashioned", "iba.mojito", "iba.irish-coffee", "iba.mint-julep",
  "iba.negroni", "iba.french-75",
]
let recipes = try BundledSeed.allCases.flatMap { try SeedCatalog.bundled($0).recipes }
let encoder = JSONEncoder()
encoder.outputFormatting = .sortedKeys
for d in ["recipes", "svg", "png"] {
  try FileManager.default.createDirectory(
    at: out.appending(path: d), withIntermediateDirectories: true)
}
var specs: [String: PlateSpec] = [:]
for (i, r) in recipes.enumerated() {
  try encoder.encode(r).write(to: out.appending(path: "recipes/\(r.id).json"))
  let spec = PlateSpec(recipe: r, number: i + 1)
  specs[r.id] = spec
  for style in PlateArtStyle.allCases {
    for (name, layout, ground) in layouts {
      let base = "\(r.id).\(style.rawValue).\(name)"
      let svg = PlateRenderer.svg(spec, style: style, layout: layout, ground: ground)
      try Data(svg.utf8).write(to: out.appending(path: "svg/\(base).svg"))
      guard shown.contains(r.id) else { continue }
      let request = PlateRequest(
        spec: spec, style: style, layout: layout, ground: ground, pixelWidth: 900)
      let dest = CGImageDestinationCreateWithURL(
        out.appending(path: "png/\(base).png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
      CGImageDestinationAddImage(dest, PlateRenderer.image(request)!, nil)
      CGImageDestinationFinalize(dest)
    }
  }
}
try encoder.encode(specs).write(to: out.appending(path: "specs.json"))
try encoder.encode(recipes.map(\.id)).write(to: out.appending(path: "order.json"))
// How long the same work takes natively, for scale.
let cosmo = specs["iba.cosmopolitan"]!
let clock = ContinuousClock()
for style in PlateArtStyle.allCases {
  let t = clock.measure {
    for _ in 0..<200 {
      _ = PlateRenderer.svg(cosmo, style: style, layout: .card, ground: .black.untextured)
    }
  }
  print(style, "native svg", t / 200)
}
