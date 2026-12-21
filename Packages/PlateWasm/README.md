# PlateWasm

The app's plate renderer as a WebAssembly module, for the website.

    scripts/plate-wasm             # builds web/plate/plate.wasm (first time: --install)

There is one copy of the drawing. The folders under `Sources/` link to the app's files in
`Packages/RecipeKit` and `Packages/CocktailPlates`, and `Sources/Foundation` and
`Sources/CoreGraphics` stand in for the few things those files use from Apple's frameworks. What's
only here: the module's functions (`Exports.swift`), a JSON reader, text widths, and
`SceneBytes.swift`, the drawing as numbers for a rasteriser.

`web/plate/plate.wasm` is committed, so the app, the website and `scripts/check` don't need the
toolchain. `WebAssemblyTests` (in CocktailPlates) draws every seed drink with both and fails when
they differ: after changing the drawing, run `scripts/plate-wasm` and commit the file with it.

It's compiled as Embedded Swift, which keeps it under 1 MB instead of 40. In the shared files
(`Model/`, `Styles/`, `Recipe/`, `PlateRenderer.swift`, `PlateScene.swift`, `SVGWriter.swift`, and
RecipeKit's `Model/`) that rules out:

- key paths: `{ $0.name }`, not `\.name`
- hand-written `Codable`, which goes in `#if !hasFeature(Embedded)` (a plain `: Codable` is fine)
- `NSRegularExpression` and `String(format:)`: use `Pattern` (`TextMatching.swift`)
- `var out: [(A, B)]` returned as `[(a: A, b: B)]`: name the parts in both
- CoreGraphics beyond `CGRect` and `CGPoint`: images live in `PlateRenderer+Image.swift`

The toolchain is swift.org's, unpacked into `~/.swift-wasm`. Xcode and the default toolchain don't
know about it, and `rm -rf ~/.swift-wasm` removes it.
