// swift-tools-version: 6.2
import PackageDescription

// Shared by the app (through AppFeatures) and the MakeItWidget extension: the Live Activity's
// attributes, the make-it session state, the App Intents its buttons run, and its views.
// Kept free of RecipeKit/SwiftData and asset catalogs so the extension stays small.
let package = Package(
  name: "MakeItKit",
  platforms: [.iOS(.v26)],
  products: [
    .library(name: "MakeItKit", targets: ["MakeItKit"])
  ],
  targets: [
    .target(name: "MakeItKit")
  ]
)
