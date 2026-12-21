import CoreGraphics
import Foundation
import RecipeKit
import Testing

@testable import CocktailPlates

@Suite struct RisoTests {
  private let red = PlateColor("#a63324")

  @Test(arguments: [PlateGlass.heavy, .fluted, .kiriko])
  func tumblerProfileIsShared(_ glass: PlateGlass) {
    let spec = PlateSpec(name: "Rocks", glass: glass, fill: 0.62, color: red)
    let print = DrinkModel(spec, style: .riso)
    let g = print.glass
    #expect(g.inner == GlassGeometry.cutTumbler.inner)
    #expect(g.rimR > g.rAt(g.floorY + 0.04))
    #expect(abs(print.fillY - lerp(g.floorY, g.rimY, 0.62)) < 1e-9)
    #expect(DrinkModel(spec, style: .engraved).glass.inner == g.inner)
  }

  @Test(arguments: PlateGlass.allCases)
  func liquidAndBubblesStayCentered(_ glass: PlateGlass) throws {
    let spec = PlateSpec(name: "Sparkling", glass: glass, color: red, sparkling: true)
    let model = DrinkModel(spec, style: .riso)
    let view = PlateView(model, x: 30, y: 44, w: 240, h: 240)
    let scene = risoScene(
      model, id: "drink", layout: .glass(.init(aspect: 1)), ground: .black.clear)
    let glassStart = try #require(scene.glassStart)
    let liquid = scene.nodes[..<glassStart]
    let offsets = liquid.compactMap { node -> P2? in
      switch node {
      case .group(_, let style), .path(_, let style): style.offset
      default: nil
      }
    }
    let shift = P2(0, -1)
    #expect(!offsets.isEmpty)
    #expect(offsets.allSatisfy { $0 == shift })
    let bubbles = liquid.compactMap { node -> P2? in
      guard case .circle(let center, _, _) = node else { return nil }
      return center
    }
    #expect(!bubbles.isEmpty)
    #expect(bubbles == model.bubbles.map { view.p($0.c) + shift })
  }

  @Test func highballsHavePlainWalls() {
    let spec = PlateSpec(name: "Collins", glass: .highball, color: red)
    let m = DrinkModel(spec, style: .riso)
    #expect(!m.isCutTumbler)
    #expect(m.glass.def.flutes == nil)
    #expect(m.glass.rimR < GlassGeometry.of(.highball).rimR)
    #expect(m.glass.rimY > GlassGeometry.of(.highball).rimY)
    #expect(DrinkModel(spec, style: .engraved).glass.def.flutes == nil)
  }

  @Test(arguments: PlateGlass.allCases)
  func originalGlassProfilesStayAvailable(_ kind: PlateGlass) {
    let spec = PlateSpec(name: "House drink", glass: kind, color: red)
    let original = GlassGeometry.of(kind)
    #expect(DrinkModel(spec, style: .engraved, garnishLook: .classic).glass.side == original.side)
    #expect(DrinkModel(spec, style: .riso, garnishLook: .classic).glass.side == original.side)
    let glass = DrinkModel(spec, style: .riso).glass
    switch kind {
    case .martini, .coupe, .flute:
      #expect(glass.side == original.side)
    case .nick, .goblet:
      #expect(glass.rimR < original.rimR && glass.rimY > original.rimY)
      #expect(glass.def.gilded == original.def.gilded)
    default: break
    }
  }

  @Test func mintAndLimeRunThroughTheIceInAHighball() {
    var spec = PlateSpec(
      name: "Mojito", glass: .highball, color: red, ice: .cubes, garnish: [.wheelLime, .mint])
    let m = DrinkModel(spec, style: .riso)
    let middle = (m.fillY + m.glass.floorY) / 2
    #expect(m.prims.contains { $0.c.y < middle && primClass(m, $0) == .sub })
    #expect(m.prims.contains { $0.c.y > m.glass.rimY })
    #expect(m.fillY < m.glass.rimY)

    spec.garnish = [.wheelLime]
    let lime = DrinkModel(spec, style: .riso)
    #expect(lime.fillY < m.fillY)
    #expect(lime.prims.count == 1)
    #expect(lime.prims.allSatisfy { primClass(lime, $0) == .inside })
  }

  @Test(arguments: [PlateGlass.martini, .nick, .coupe, .highball, .goblet])
  func cherryIsDippedOnAPick(_ glass: PlateGlass) throws {
    let spec = PlateSpec(name: "Cherry", glass: glass, color: red, garnish: [.cherry])
    let m = DrinkModel(spec, style: .riso)
    let fruit = try #require(m.prims.last)
    #expect(primClass(m, fruit) == .sub)
    #expect(fruit.c.y > m.glass.floorY)
    #expect(m.prims.contains { $0.c.y > m.glass.rimY && $0.c.x < -m.glass.rimR })
  }

  @Test func garnishSettlesBetweenCrushedIceChips() throws {
    for garnish in [PlateGarnish.peel, .cherry] {
      let spec = PlateSpec(
        name: "Tiki", glass: .highball, color: red, ice: .crushed, garnish: [garnish])
      let m = DrinkModel(spec, style: .riso)
      let top = try #require(m.iceTop)
      #expect(m.prims.contains { $0.c.y >= m.fillY && $0.c.y < top })
    }
  }

  @Test func preparationKeepsTheServingCameraAndSeparatesTheOrangeFromTheIce() throws {
    let recipe = try #require(Seeds.all().first { $0.recipe.id == "iba.negroni" }?.recipe)
    let request = PlateRequest(
      spec: PlateSpec(recipe: recipe), style: .riso,
      layout: .glass(.init(aspect: 0.75, padding: 0.08)),
      ground: .black.untextured.clear, pixelWidth: 384)
    let prep = try #require(DrinkPreparation(request))
    let serving = try #require(PlateRenderer.image(request))
    let ice = try #require(prep.ice)
    let orange = try #require(prep.garnish)
    for layer in [prep.glass, prep.liquid, ice, orange] {
      #expect(layer.width == serving.width && layer.height == serving.height)
      let bytes = try #require(layer.dataProvider?.data)
      #expect((bytes as Data).contains { $0 != 0 })
    }
    #expect(prep.rim.x == 0.5)
    #expect(prep.rim.y < prep.surfaceY && prep.surfaceY < prep.floorY)
    #expect(prep.rimWidth > 0 && prep.rimWidth < 1)
  }

  @Test func risoPigmentsRespectTheIngredientAndPreparation() throws {
    let seeds = try Seeds.all()
    func color(_ id: String) throws -> PlateColor {
      let recipe = try #require(seeds.first { $0.recipe.id == id }?.recipe)
      let spec = PlateSpec(recipe: recipe)
      #expect(DrinkModel(spec, style: .engraved).color == spec.appearance?.color)
      let request = PlateRequest(
        spec: spec, style: .riso, layout: .glass(.init(aspect: 0.75)),
        ground: .black.untextured.clear, pixelWidth: 192)
      return try #require(DrinkPreparation(request)).color
    }
    let basil = try color("iba.gin-basil-smash")
    #expect(basil.g > basil.r && basil.g > basil.b)
    let violet = try color("iba.aviation")
    #expect(violet.b > violet.r && violet.b > violet.g)
    let cassis = try color("iba.kir")
    #expect(cassis.r > cassis.g && cassis.b > cassis.g)
    let white = RecipeIngredient(name: "Jamaican overproof white rum", amount: .ml(30))
    #expect(PreparationLiquid([white]).color.hex == "#f1eee4")
    let dash = RecipeIngredient(name: "Worcestershire sauce", amount: .ml(1))
    #expect(PreparationLiquid([dash]).color.hex == "#522310")
  }

  @Test func orangeJuiceHidesSubmergedIceButGarnishesDoNot() throws {
    let seeds = try Seeds.all()
    let drinks = seeds.filter { seed in
      seed.recipe.ingredients.contains {
        !$0.isGarnish && $0.name.lowercased().contains("orange juice")
      }
    }
    #expect(!drinks.isEmpty)
    for seed in drinks {
      let spec = PlateSpec(recipe: seed.recipe)
      let print = DrinkModel(spec, style: .riso)
      #expect(print.opaque, "Expected opaque orange juice in \(spec.name)")
      #expect(DrinkModel(spec, style: .engraved).opaque)
      #expect(try JSONDecoder().decode(PlateSpec.self, from: JSONEncoder().encode(spec)) == spec)
    }
    let negroni = try #require(seeds.first { $0.recipe.id == "iba.negroni" })
    let clear = DrinkModel(PlateSpec(recipe: negroni.recipe), style: .riso)
    #expect(!clear.opaque)
  }

  @Test func lightlyStirredJuiceBlendsButAnUnstirredFloatOnlyHidesTheTop() throws {
    var recipe = try #require(Seeds.all().first { $0.recipe.id == "common.madras" }?.recipe)
    let madras = DrinkModel(PlateSpec(recipe: recipe), style: .riso)
    #expect(madras.layer == nil)
    #expect(madras.colorAt(madras.fillY) != madras.colorAt(madras.glass.floorY))
    recipe.steps = ["Pour the {2:orange juice} on top."]
    let unmixed = DrinkModel(PlateSpec(recipe: recipe), style: .riso)
    let boundary = try #require(unmixed.opaqueFloatY)
    #expect(!unmixed.opaque)
    let v = PlateView(unmixed, x: 0, y: 0, w: 240, h: 240)
    func cube(at y: Double) -> [PlateNode] {
      iceCube(
        unmixed, v, center: V3(0, y, 0), size: V3(repeating: 0.04), rotation: .zero,
        key: red, paper: PlateColor("#ffffff"), dark: true)
    }
    #expect(cube(at: (unmixed.fillY + boundary) / 2).isEmpty)
    #expect(!cube(at: boundary - 0.1).isEmpty)
  }

  @Test func wallbangerAndWhiskeySourKeepTheirDistinctInks() throws {
    let seeds = try Seeds.all()
    let wallbanger = try #require(seeds.first { $0.recipe.id == "common.harvey-wallbanger" })
    let spec = PlateSpec(recipe: wallbanger.recipe)
    let orange = DrinkModel(spec, style: .riso)
    #expect(orange.layer == nil)
    #expect(orange.colorAt(orange.fillY) == orange.colorAt(orange.glass.floorY))
    #expect(DrinkModel(spec, style: .engraved).layer == nil)
    let sour = try #require(seeds.first { $0.recipe.id == "iba.whiskey-sour" })
    let gold = DrinkModel(PlateSpec(recipe: sour.recipe), style: .riso)
    let top = gold.colorAt(gold.fillY), base = gold.colorAt(gold.glass.floorY)
    #expect(gold.foam != nil)
    #expect(top.g > base.g && top.b > base.b)
    #expect(base.r > base.g && base.g > base.b)
  }

  @Test func bareBlackGroundKeepsTheInkGrain() {
    let spec = PlateSpec(name: "Print", glass: .heavy, color: red)
    let scene = PlateRenderer.scene(spec, style: .riso, layout: .card, ground: .black)
    #expect(scene.overlayStart == scene.nodes.count)
    #expect(
      scene.defs.contains {
        if case .filter(_, .drinkGrain) = $0 { return true }
        return false
      })
  }

  @Test func crushedIceFillsTheGlass() throws {
    let spec = PlateSpec(name: "Bramble", glass: .heavy, color: red, ice: .crushed)
    let m = DrinkModel(spec, style: .riso)
    let top = try #require(m.iceTop)
    #expect(m.fillY > m.glass.rimY - 0.02)
    #expect(top > m.glass.rimY)
    #expect(m.top > top)
    #expect(m.ice.isEmpty)
    let v = PlateView(m, x: 0, y: 0, w: 240, h: 240)
    let packed = packedIce(m, v, key: red, paper: PlateColor("#ffffff"), dark: true)
    #expect(!packed.isEmpty)
  }

  @Test func iceFacetsFaceTheCameraAndRemainOnTheBox() {
    let center = V3(0, 0.4, 0)
    let size = V3(0.33, 0.35, 0.31)
    let facets = iceFacets(center: center, size: size, rotation: V3(0.14, 0.37, -0.11), bevel: 0.02)
    #expect(facets.filter { !$0.edge }.count == 3)
    #expect(facets.contains { $0.edge && $0.pts.count == 3 })
    #expect(facets.contains { $0.edge && $0.pts.count == 4 })
    for face in facets {
      #expect(dot(face.n, viewDir) > 0)
      #expect(abs(hypot3(face.n) - 1) < 1e-9)
      #expect(
        face.pts.allSatisfy {
          dot($0 - center, face.n) > 0 && hypot3($0 - center) < hypot3(size) / 2
        })
    }
  }

  @Test func onlyClearLiquidsShowSubmergedCubes() {
    for opacity in [0.0, 1.0] {
      let spec = PlateSpec(name: "On ice", glass: .heavy, color: red, opacity: opacity, ice: .cubes)
      let m = DrinkModel(spec, style: .riso)
      let v = PlateView(m, x: 0, y: 0, w: 240, h: 240)
      let ice = iceCube(
        m, v, center: V3(0, m.fillY - 0.14, 0), size: V3(repeating: 0.1),
        rotation: V3(0.18, 0.21, 0.07), key: red, paper: PlateColor("#ffffff"), dark: true)
      #expect(ice.isEmpty == spec.opaque)
    }
  }

  @Test func softerGrainKeepsInkCoverage() {
    let box = CGRect(x: 0, y: 0, width: 140, height: 180)
    func stats(_ filter: PlateFilter) -> (mean: Double, deviation: Double) {
      let samples = filter.cpuMask(box: box, width: 144, height: 192).map { Double($0) / 255 }
      let mean = samples.reduce(0, +) / Double(samples.count)
      let variance = samples.reduce(0.0) { $0 + ($1 - mean) * ($1 - mean) } / Double(samples.count)
      return (mean, variance.squareRoot())
    }
    let original = stats(.grain), softer = stats(.drinkGrain)
    #expect(abs(original.mean - softer.mean) < 0.01)
    #expect(softer.deviation < original.deviation * 0.6)
    #expect(softer.deviation > 0)
    // Both masks use the same seed. Their contrast must survive a cache hit.
    let a = PlateFilter.grain.mask(box: box, width: 144, height: 192)
    let b = PlateFilter.drinkGrain.mask(box: box, width: 144, height: 192)
    #expect(a !== b)
  }
}
