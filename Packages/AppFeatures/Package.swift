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
    .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", exact: "1.19.7"),
  ],
  targets: [
    .target(
      name: "AppFeatures", dependencies: ["RecipeKit"],
      // Painted bitmaps for the skeuomorphic exploration (#22), DesignSystem/Experimental only.
      resources: [.process("DesignSystem/Experimental/Resources")]
    ),
    .testTarget(
      name: "AppFeaturesTests",
      dependencies: [
        "AppFeatures",
        .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
      ],
      exclude: ["__Snapshots__"]
    ),
  ]
)
