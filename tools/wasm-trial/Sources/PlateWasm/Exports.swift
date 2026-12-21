#if FULL
import Foundation
#elseif BARE
import WASILibc
#else
import FoundationEssentials
#endif

// The module's interface: bytes in and out through linear memory.
//   p = plate_alloc(n); write UTF-8 JSON at p; r = plate_svg(p, n, …); read plate_length() bytes at r.
nonisolated(unsafe) private var output: [UInt8] = []

@_expose(wasm, "plate_alloc") @_cdecl("plate_alloc")
public func plateAlloc(_ n: Int32) -> UnsafeMutableRawPointer {
  .allocate(byteCount: max(1, Int(n)), alignment: 8)
}

@_expose(wasm, "plate_free") @_cdecl("plate_free")
public func plateFree(_ p: UnsafeMutableRawPointer) { p.deallocate() }

@_expose(wasm, "plate_length") @_cdecl("plate_length")
public func plateLength() -> Int32 { Int32(output.count) }

/// Draws a RecipeKit recipe (JSON). `number` is the card's catalogue number, 0 for none.
/// `style`: 0 engraved, 1 riso. `layout`: 0 the card, 1 the drink as the app's lists frame it,
/// 2 the drink alone, square, 3 the drink alone at 1.91:1 (a link preview).
/// `ground`: 0 paper, 1 the app's black, 2 clear. Nil when the JSON isn't a recipe.
@_expose(wasm, "plate_svg") @_cdecl("plate_svg")
public func plateSVG(
  _ p: UnsafeRawPointer, _ n: Int32, _ number: Int32, _ style: Int32, _ layout: Int32,
  _ ground: Int32
) -> UnsafePointer<UInt8>? {
  guard let recipe = decode(UnsafeRawBufferPointer(start: p, count: Int(n))) else { return nil }
  let svg = PlateRenderer.svg(
    PlateSpec(recipe: recipe, number: number > 0 ? Int(number) : nil),
    style: style == 0 ? .engraved : .riso, layout: trialLayout(layout), ground: trialGround(ground))
  output = Array(svg.utf8)
  return output.withUnsafeBufferPointer { $0.baseAddress }
}

private func decode(_ bytes: UnsafeRawBufferPointer) -> Recipe? {
  #if BARE
  JSON(bytes.assumingMemoryBound(to: UInt8.self)).flatMap { Recipe($0) }
  #else
  try? JSONDecoder().decode(Recipe.self, from: Data(bytes))
  #endif
}

func trialLayout(_ i: Int32) -> PlateLayout {
  switch i {
  case 0: .card
  case 1:  // PlateArt.glassLayout(slot: .glass)
    .glass(
      PlateFraming(aspect: 0.75, padding: 0.08, topInset: 0.04, bottomInset: 0.3, bowlZoom: 2.6))
  case 2: .glass(PlateFraming(aspect: 1, padding: 0.08))
  default: .glass(PlateFraming(aspect: 1200 / 630, padding: 0.08))
  }
}

func trialGround(_ i: Int32) -> PlateGround {
  switch i {
  case 0: .paper
  case 1: .black.untextured  // PlateArt.ground
  default: .black.untextured.clear
  }
}
