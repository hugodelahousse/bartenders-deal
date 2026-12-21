// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "AppFeatures",
  platforms: [.iOS(.v26)],
  products: [
    .library(name: "AppFeatures", targets: ["AppFeatures"])
  ],
  dependencies: [
    .package(path: "../RecipeKit"),
    .package(path: "../MakeItKit"),
    .package(path: "../ShareInboxKit"),
    .package(path: "../CatalogKit"),
    .package(path: "../CocktailPlates"),
    .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", exact: "1.19.7"),
  ],
  targets: [
    .target(
      name: "AppFeatures",
      dependencies: ["RecipeKit", "MakeItKit", "ShareInboxKit", "CatalogKit", "CocktailPlates"],
      // Cocktails.xcassets: one illustration per recipe ID (tools/art/generate.py).
      resources: [.process("Resources/Cocktails.xcassets")]),
    .testTarget(
      name: "AppFeaturesTests",
      dependencies: [
        "AppFeatures",
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: ["__Snapshots__", "Menu", "URLImport"]
    ),
  ]
)
