// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "AppFeatures",
  platforms: [.iOS(.v26)],
  products: [
    .library(name: "AppFeatures", targets: ["AppFeatures"])
  ],
  dependencies: [
    .package(path: "../RecipeKit")
  ],
  targets: [
    .target(name: "AppFeatures", dependencies: ["RecipeKit"])
    // Tests live in Tests/AppFeaturesTests but build as a hosted test bundle in project.yml
    // (target AppFeaturesTests): Liquid Glass only renders in snapshots inside a host app.
  ]
)
