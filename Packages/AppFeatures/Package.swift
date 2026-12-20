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
    .package(path: "../CatalogKit"),
    .package(path: "../CocktailPlates"),
    .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", exact: "1.19.7"),
  ],
  targets: [
    .target(
      name: "AppFeatures",
      dependencies: ["RecipeKit", "MakeItKit", "CatalogKit", "CocktailPlates"],
      resources: [.copy("Resources/Catalog")]),
    .testTarget(
      name: "AppFeaturesTests",
      dependencies: [
        "AppFeatures",
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: ["__Snapshots__", "Menu"]
    ),
  ]
)
