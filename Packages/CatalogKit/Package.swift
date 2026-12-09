// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "CatalogKit",
  platforms: [
    .iOS(.v26),
    .macOS(.v26),  // so `swift test` runs on the host Mac
  ],
  products: [
    .library(name: "CatalogKit", targets: ["CatalogKit"])
  ],
  targets: [
    .target(
      name: "CatalogKit",
      resources: [.process("Resources")]
    ),
    .testTarget(
      name: "CatalogKitTests",
      dependencies: ["CatalogKit"]
    ),
  ]
)
