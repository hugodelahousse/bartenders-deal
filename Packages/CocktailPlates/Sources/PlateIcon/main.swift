// Draws a recipe's glass as the layers of an Icon Composer app icon:
// `plate-icon <dir> <engraved|riso> <recipe id> <light|dark>` writes ground-<appearance>.png,
// contents-<appearance>.png and glass-<appearance>.png into <dir>. `scripts/app-icons` runs it
// for the alternate icons in `App/`.
import CocktailPlates
import CoreGraphics
import Foundation
import ImageIO
import RecipeKit
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count == 5, let style = PlateArtStyle(rawValue: arguments[2]),
  ["light", "dark"].contains(arguments[4])
else {
  FileHandle.standardError.write(
    Data("usage: plate-icon <dir> <engraved|riso> <recipe id> <light|dark>\n".utf8))
  exit(2)
}
let recipes = BundledSeed.allCases.flatMap { (try? SeedCatalog.bundled($0).recipes) ?? [] }
guard let recipe = recipes.first(where: { $0.id == arguments[3] }) else {
  FileHandle.standardError.write(Data("no seed recipe \(arguments[3])\n".utf8))
  exit(1)
}
let appearance = arguments[4]
// Light prints on the style's paper; dark on black, where the inks lighten instead.
let ground = appearance == "dark" ? PlateGround.black : .paper
// The whole glass, with room for the icon's rounded corners.
guard
  let layers = PlateRenderer.iconLayers(
    PlateSpec(recipe: recipe), style: style, framing: PlateFraming(aspect: 1, padding: 0.12),
    ground: ground, pixelWidth: 1024)
else { exit(1) }

func write(_ image: CGImage, _ name: String) {
  let url = URL(fileURLWithPath: arguments[1]).appending(path: "\(name)-\(appearance).png")
  guard
    let destination = CGImageDestinationCreateWithURL(
      url as CFURL, UTType.png.identifier as CFString, 1, nil)
  else { exit(1) }
  CGImageDestinationAddImage(destination, image, nil)
  if !CGImageDestinationFinalize(destination) { exit(1) }
}
write(layers.ground, "ground")
write(layers.contents, "contents")
write(layers.glass, "glass")
