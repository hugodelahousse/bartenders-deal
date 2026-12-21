// swift-tools-version: 6.2
import PackageDescription

// The plate renderer as a WebAssembly module, for the website. The drawing is the app's own:
// `Sources/RecipeKit` and `Sources/PlateWasm` link to the files in `Packages/RecipeKit` and
// `Packages/CocktailPlates`, so there is one copy of every glass. Built by `scripts/plate-wasm`
// with a WebAssembly toolchain, never by the app. See README.md.
let size: [SwiftSetting] = [.unsafeFlags(["-Osize", "-wmo"])]
let package = Package(
  name: "PlateWasm",
  targets: [
    .target(name: "Foundation", swiftSettings: size),
    .target(name: "CoreGraphics", dependencies: ["Foundation"], swiftSettings: size),
    .target(name: "RecipeKit", dependencies: ["Foundation"], swiftSettings: size),
    .executableTarget(
      name: "PlateWasm", dependencies: ["Foundation", "CoreGraphics", "RecipeKit"],
      swiftSettings: size + [.unsafeFlags(["-Xclang-linker", "-mexec-model=reactor"])],
      linkerSettings: [
        .unsafeFlags([
          "-Xclang-linker", "-mexec-model=reactor", "-Xlinker", "--gc-sections", "-Xlinker", "-s",
          "-Xlinker", "-lswiftUnicodeDataTables",
        ])
      ]),
  ]
)
