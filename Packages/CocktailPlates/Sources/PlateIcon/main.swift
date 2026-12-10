// Draws a recipe's glass as a square app-icon plate: `plate-icon <out.png> <style> <recipe id>
// [paper|black]`. `scripts/app-icons` runs it for the alternate icons in `App/`.
import CocktailPlates
import CoreGraphics
import Foundation
import ImageIO
import RecipeKit
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count >= 4, let style = PlateArtStyle(rawValue: arguments[2]) else {
  FileHandle.standardError.write(
    Data("usage: plate-icon <out.png> <engraved|riso> <recipe id> [paper|black]\n".utf8))
  exit(2)
}
let recipes = BundledSeed.allCases.flatMap { (try? SeedCatalog.bundled($0).recipes) ?? [] }
guard let recipe = recipes.first(where: { $0.id == arguments[3] }) else {
  FileHandle.standardError.write(Data("no seed recipe \(arguments[3])\n".utf8))
  exit(1)
}
let ground = arguments.count > 4 && arguments[4] == "black" ? PlateGround.black : .paper
// The whole glass, with room for the icon's rounded corners.
let request = PlateRequest(
  spec: PlateSpec(recipe: recipe), style: style,
  layout: .glass(PlateFraming(aspect: 1, padding: 0.12)), ground: ground, pixelWidth: 1024)
guard let image = PlateRenderer.image(request),
  let destination = CGImageDestinationCreateWithURL(
    URL(fileURLWithPath: arguments[1]) as CFURL, UTType.png.identifier as CFString, 1, nil)
else { exit(1) }
CGImageDestinationAddImage(destination, image, nil)
exit(CGImageDestinationFinalize(destination) ? 0 : 1)
