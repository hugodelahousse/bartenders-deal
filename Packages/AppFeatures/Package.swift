// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "AppFeatures",
  platforms: [.iOS(.v26)],
  products: [
    .library(name: "AppFeatures", targets: ["AppFeatures"])
  ],
  dependencies: [
    // HOOK(RecipeKit, #3): once Packages/RecipeKit lands, uncomment this and add "RecipeKit"
    // to the AppFeatures target's dependencies. Route builders then seed from RecipeKit.
    // .package(path: "../RecipeKit"),
    .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", exact: "1.19.7"),
  ],
  targets: [
    .target(name: "AppFeatures"),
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
