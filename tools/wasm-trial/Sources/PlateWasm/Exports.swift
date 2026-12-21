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
/// 2 the drink alone, square, 3 the drink alone at 1.91:1 (a link preview),
/// 4 the card trimmed at the top (`webCard`).
/// `ground`: 0 paper, 1 the app's black, 2 clear. `id` keeps the
/// ids of several drawings on one page apart. Nil when the JSON isn't a recipe.
@_expose(wasm, "plate_svg") @_cdecl("plate_svg")
public func plateSVG(
  _ p: UnsafeRawPointer, _ n: Int32, _ number: Int32, _ style: Int32, _ layout: Int32,
  _ ground: Int32, _ id: Int32
) -> UnsafePointer<UInt8>? {
  guard let recipe = decode(UnsafeRawBufferPointer(start: p, count: Int(n))) else { return nil }
  webCard = layout == 4
  let svg = PlateRenderer.svg(
    PlateSpec(recipe: recipe, number: number > 0 ? Int(number) : nil),
    style: style == 0 ? .engraved : .riso, layout: trialLayout(layout), ground: trialGround(ground),
    id: id == 0 ? "cp" : "cp" + String(id))
  output = Array(svg.utf8)
  return output.withUnsafeBufferPointer { $0.baseAddress }
}

nonisolated(unsafe) private var words: [UInt32] = []

@_expose(wasm, "plate_scene_length") @_cdecl("plate_scene_length")
public func plateSceneLength() -> Int32 { Int32(words.count) }

/// The drawing as the rasteriser's display list (`SceneBytes`), `plate_scene_length()` words.
@_expose(wasm, "plate_scene") @_cdecl("plate_scene")
public func plateScene(
  _ p: UnsafeRawPointer, _ n: Int32, _ number: Int32, _ style: Int32, _ layout: Int32,
  _ ground: Int32
) -> UnsafePointer<UInt32>? {
  guard let recipe = decode(UnsafeRawBufferPointer(start: p, count: Int(n))) else { return nil }
  webCard = layout == 4
  words =
    SceneBytes(
      PlateRenderer.scene(
        PlateSpec(recipe: recipe, number: number > 0 ? Int(number) : nil),
        style: style == 0 ? .engraved : .riso, layout: trialLayout(layout),
        ground: trialGround(ground))
    ).words
  return words.withUnsafeBufferPointer { $0.baseAddress }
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
  case 0, 4: .card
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

#if PROFILE
/// Runs the drawing up to `stage`: 1 reads the JSON, 2 maps the recipe to a drink, 3 builds its
/// model, 4 its scene, 5 writes the SVG. js/profile.mjs times the differences.
@_expose(wasm, "plate_stage") @_cdecl("plate_stage")
public func plateStage(
  _ p: UnsafeRawPointer, _ n: Int32, _ style: Int32, _ layout: Int32, _ ground: Int32,
  _ stage: Int32
) -> Int32 {
  webCard = false
  guard let recipe = decode(UnsafeRawBufferPointer(start: p, count: Int(n))) else { return -1 }
  if stage == 1 { return Int32(recipe.steps.count) }
  let spec = PlateSpec(recipe: recipe, number: 1),
    art: PlateArtStyle = style == 0 ? .engraved : .riso
  if stage == 2 { return Int32(spec.garnish.count) }
  if stage == 3 { return Int32(DrinkModel(spec, style: art, garnishLook: .refined).prims.count) }
  let scene = PlateRenderer.scene(
    spec, style: art, layout: trialLayout(layout), ground: trialGround(ground))
  if stage == 4 { return Int32(scene.nodes.count) }
  return Int32(SVGWriter.svg(scene).utf8.count)
}
#endif
