// swift-tools-version: 6.2
import Foundation
import PackageDescription

// The Mac side of the trial: the app's own renderer, for the images and SVG to compare against.
let packages = ProcessInfo.processInfo.environment["PLATE_PACKAGES"] ?? "../../../Packages"
let package = Package(
  name: "native",
  platforms: [.macOS(.v26)],
  dependencies: [
    .package(path: "\(packages)/CocktailPlates"),
    .package(path: "\(packages)/RecipeKit"),
  ],
  targets: [.executableTarget(name: "native", dependencies: ["CocktailPlates", "RecipeKit"])]
)
