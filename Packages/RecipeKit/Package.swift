// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "RecipeKit",
  platforms: [
    .iOS(.v26),
    .macOS(.v26),  // so `swift test` runs on the host Mac
  ],
  products: [
    .library(name: "RecipeKit", targets: ["RecipeKit"])
  ],
  targets: [
    .target(
      name: "RecipeKit",
      resources: [.process("Resources")]
    ),
    .testTarget(
      name: "RecipeKitTests",
      dependencies: ["RecipeKit"],
      // A store written by the app before #108, for the migration test.
      resources: [.copy("Fixtures")]
    ),
  ]
)
