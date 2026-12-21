// swift-tools-version: 6.2
import PackageDescription

// Procedural cocktail plates (engraved spec card, riso overprint), drawn natively with
// CoreGraphics + CoreText from a recipe, and the catalog's bottles and produce in the same
// print style. A Swift port of the cocktail-plates JS renderer; the
// original JS lives in the tests as the reference the port is checked against.
let package = Package(
  name: "CocktailPlates",
  platforms: [
    .iOS(.v26),
    .macOS(.v26),  // so `swift test` runs on the host Mac
  ],
  products: [
    .library(name: "CocktailPlates", targets: ["CocktailPlates"]),
    // Draws the alternate app icons (`scripts/app-icons`).
    .executable(name: "plate-icon", targets: ["PlateIcon"]),
    // Draws the website's drinks (`scripts/site-assets`).
    .executable(name: "plate-art", targets: ["PlateArt"]),
    // Composes the captioned App Store screenshots (`scripts/store-shots`).
    .executable(name: "store-frame", targets: ["StoreFrame"]),
  ],
  dependencies: [
    .package(path: "../RecipeKit"),
    .package(path: "../CatalogKit"),
  ],
  targets: [
    .target(
      name: "CocktailPlates",
      dependencies: ["RecipeKit", "CatalogKit"],
      // The three plate typefaces (woff2, latin + latin-ext) and their OFL licences.
      resources: [.copy("Resources/Fonts")]
    ),
    .executableTarget(name: "PlateIcon", dependencies: ["CocktailPlates", "RecipeKit"]),
    .executableTarget(name: "PlateArt", dependencies: ["CocktailPlates", "RecipeKit"]),
    .executableTarget(name: "StoreFrame", dependencies: ["CocktailPlates"]),
    .testTarget(
      name: "CocktailPlatesTests",
      dependencies: ["CocktailPlates", "RecipeKit", "CatalogKit"],
      // Reference/cocktail-plates.js: the original renderer, run in JavaScriptCore by the parity
      // tests.
      resources: [.copy("Reference")]
    ),
  ]
)
