// swift-tools-version: 6.2
import PackageDescription

// The Mac side of the trial: the app's own renderer, for the images and SVG to compare against.
let package = Package(
  name: "native",
  platforms: [.macOS(.v26)],
  dependencies: [
    .package(path: "../../../Packages/CocktailPlates"),
    .package(path: "../../../Packages/RecipeKit"),
  ],
  targets: [.executableTarget(name: "native", dependencies: ["CocktailPlates", "RecipeKit"])]
)
