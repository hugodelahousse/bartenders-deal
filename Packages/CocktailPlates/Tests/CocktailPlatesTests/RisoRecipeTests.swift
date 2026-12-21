import CoreGraphics
import Foundation
import RecipeKit
import Testing

@testable import CocktailPlates

@Suite struct RisoRecipeTests {
  private func custom(
    _ ingredients: [RecipeIngredient], steps: [String] = [], technique: Technique = .shake,
    glass: Glass = .rocks, ice: Ice = .crushed
  ) -> Recipe {
    Recipe(
      id: "user.42", name: "House drink", source: .user, summary: "",
      ingredients: ingredients, steps: steps, technique: technique, glass: glass, ice: ice,
      tags: RecipeTags(baseSpirits: [], flavors: [], strength: .medium))
  }

  private func render(_ recipe: Recipe) -> DrinkModel {
    DrinkModel(PlateSpec(recipe: recipe), style: .riso)
  }

  @Test func changingIdentityDoesNotChangeTheLiquid() throws {
    for seed in try Seeds.all() {
      var copy = seed.recipe
      let original = PlateSpec(recipe: copy)
      copy.source = .user
      copy.name = "A new drink"
      copy.id = "user.new"
      let saved = PlateSpec(recipe: copy)
      #expect(original.appearance == saved.appearance, "Changed liquid for \(seed.recipe.name)")
      let m = render(copy)
      #expect((0...1).contains(m.opacity))
      if let layer = m.layer {
        #expect(layer.y > m.glass.floorY && layer.y < m.fillY)
      }
    }
  }

  /// The front of the foam's surface stays inside the foam's side, so the two read as one layer.
  @Test(arguments: ["iba.espresso-martini", "iba.clover-club", "iba.pisco-sour", "iba.ramos-fizz"])
  func foamIsOneLayer(id: String) throws {
    let recipe = try #require(try Seeds.all().first { $0.recipe.id == id }).recipe
    let m = render(recipe), foam = try #require(m.foam)
    let v = PlateView(m, x: 0, y: 0, w: 1000, h: 1000)
    let side = CGMutablePath()
    side.addLines(
      between: liquidPoly(v, m.glass, foam.y0, foam.y1, turned: true)
        .map { CGPoint(x: $0.x, y: $0.y) })
    side.closeSubpath()
    for p in v.ring(m.glass.rAt(foam.y1) * 0.998, foam.y1, 0, .pi) {
      #expect(side.contains(CGPoint(x: p.x, y: p.y)), "\(id): the surface pokes out at \(p)")
    }
  }

  @Test func citrusVolumesAndGarnishes() {
    let whiskey = RecipeIngredient(name: "Bourbon", amount: .ml(60))
    var recipe = custom([
      whiskey, .init(name: "Lemon wedges", amount: .measured(.init(3, .wedge))),
      .init(name: "Simple syrup", amount: .ml(20)),
    ])
    let pressed = render(recipe)
    recipe.ingredients[0].amount = .measured(.init(2, .oz))
    recipe.ingredients[1] = .init(name: "Lemon juice", amount: .measured(.init(0.75, .oz)))
    let measured = render(recipe)
    #expect(pressed.gradient != nil)
    #expect(pressed.gradient == measured.gradient)
    #expect(pressed.opacity == measured.opacity)
    recipe.ingredients[1].isGarnish = true
    let rim = render(recipe)
    #expect(rim.opacity < pressed.opacity)
    #expect(rim.gradient == nil)
    #expect(pressed.colorAt(pressed.fillY).g > rim.color.g)
  }

  @Test func vermouthStrengthChangesWithItsMeasure() {
    var recipe = custom(
      [.init(name: "Rye", amount: .ml(60)), .init(name: "Sweet vermouth", amount: .ml(10))],
      technique: .stir, glass: .cocktail, ice: .none)
    let dry = render(recipe)
    recipe.ingredients[1].amount = .ml(30)
    let rich = render(recipe)
    #expect(rich.color.g < dry.color.g)
    #expect(rich.color.r > rich.color.g * 2)
    #expect(!rich.opaque)
    recipe.ingredients[1] = .init(name: "Averna", amount: .ml(30))
    #expect(render(recipe).color.r < rich.color.r)
  }

  @Test func garnishesAreNeverLiquidLayers() {
    var coffee = custom(
      [
        .init(name: "Vodka", amount: .ml(45)), .init(name: "Espresso", amount: .ml(30)),
        .init(name: "Coffee liqueur", amount: .ml(20)),
        .init(name: "Coffee beans", amount: .measured(.init(3, .piece)), isGarnish: true),
      ],
      steps: ["Float {3:beans} on the foam."], glass: .cocktail, ice: .none)
    let m = render(coffee)
    #expect(m.layer == nil)
    #expect(m.opaque && m.foam != nil)
    #expect(m.color == m.colorAt(m.fillY) && m.color.r < 85)
    coffee.steps = ["Float coffee beans on the foam."]
    #expect(render(coffee).layer == nil)
  }

  @Test(arguments: [
    "Stir {0:rye}, then float {1:wine} on top.", "Stir rye. Float red wine on top.",
  ])
  func aLaterStirChangesThePlacement(_ text: String) throws {
    var recipe = custom(
      [.init(name: "Rye", amount: .ml(60)), .init(name: "Red wine", amount: .ml(15))],
      steps: [text, "Don't stir."], technique: .build)
    let layered = render(recipe)
    let layer = try #require(layered.layer)
    #expect(layer.color == PlateColor("#6a1a18"))
    #expect(abs(layer.y - lerp(layered.glass.floorY, layered.fillY, 0.8)) < 0.0001)
    recipe.steps = [text, "Stir gently."]
    let soft = render(recipe)
    #expect(soft.layer == nil && soft.gradient != nil)
    recipe.steps = [text, "Stir to combine."]
    let mixed = render(recipe)
    #expect(mixed.layer == nil && mixed.gradient == nil)
  }

  @Test func servingGlassSelectsTheProfileForCustomRecipes() {
    var recipe = custom([.init(name: "Rum", amount: .ml(45))], glass: .hurricane)
    let hurricane = render(recipe).glass
    #expect(hurricane.stemmed)
    #expect(hurricane.rAt(0.47) > hurricane.rAt(0.84))
    #expect(hurricane.rimR > hurricane.rAt(0.84))
    let spec = PlateSpec(recipe: recipe)
    #expect(DrinkModel(spec, style: .engraved).glass.side == hurricane.side)
    recipe.glass = .highball
    let collins = render(recipe).glass
    #expect(!collins.stemmed)
    recipe.glass = .tiki
    #expect(render(recipe).glass.side == collins.side)
    recipe.glass = .wine
    let wine = render(recipe).glass
    for glass in [Glass.goblet, .copo, .clayCup] {
      recipe.glass = glass
      #expect(render(recipe).glass.side == wine.side)
    }
  }

  @Test func coffeeHandleFitsTheWholeAndZoomedGlass() {
    let recipe = custom(
      [.init(name: "Hot coffee", amount: .ml(100))], glass: .irishCoffee, ice: .none)
    let model = render(recipe)
    let glass = model.glass
    #expect(glass.stemmed && !glass.handle.isEmpty)
    #expect(glass.rightRadius > glass.maxR)
    #expect(DrinkModel(PlateSpec(recipe: recipe), style: .engraved).glass.handle == glass.handle)
    let v = PlateView(model, x: 30, y: 44, w: 240, h: 240)
    for aspect in [0.75, 1, 4.0 / 3.0] {
      for framing in [
        PlateFraming(aspect: aspect, padding: 0.08),
        PlateFraming(
          aspect: aspect, padding: 0.08, topInset: 0.04, bottomInset: 0.3, bowlZoom: 2.6),
        PlateFraming(
          aspect: aspect, padding: 0.08, topInset: 0.2, bottomInset: 0.31, bowlZoom: 2.6),
      ] {
        let frame = glassFrame(model, v, shadow: 2, framing: framing)
        #expect(
          glass.handle.allSatisfy { point in
            let p = v.p(V3(point.x, point.y, 0))
            return frame.insetBy(dx: 1, dy: 1).contains(CGPoint(x: p.x, y: p.y))
          })
      }
    }
  }

  @Test func julepUsesTheRocksGlassWithPackedIce() {
    var recipe = custom(
      [.init(name: "Bourbon", amount: .ml(60)), .init(name: "Mint", isGarnish: true)],
      technique: .muddle, glass: .julepCup, ice: .cracked)
    let cup = render(recipe)
    #expect(cup.isCutTumbler)
    #expect(cup.crushed != nil && cup.ice.isEmpty)
    recipe.glass = .rocks
    let rocks = render(recipe)
    #expect(cup.glass.inner == rocks.glass.inner)
    #expect(rocks.crushed == nil)
  }

  @Test func onlyMuddledHighballsShowMintThroughTheGlass() {
    var recipe = custom(
      [
        .init(name: "Rum", amount: .ml(45)), .init(name: "Soda water", amount: .ml(90)),
        .init(name: "Mint", isGarnish: true), .init(name: "Lime wedge", isGarnish: true),
      ],
      technique: .build, glass: .highball, ice: .cubes)
    #expect(!render(recipe).spec.hasMuddledMint)
    recipe.steps = ["Press the mint gently in the glass."]
    #expect(render(recipe).spec.hasMuddledMint)
  }

  @Test func iceAndCremaAreIndependentOfTheTitle() throws {
    let seeds = try Seeds.all()
    for seed in seeds where seed.recipe.glass == .julepCup {
      let model = render(seed.recipe)
      #expect(model.isCutTumbler && model.crushed != nil)
    }
    let espresso = try #require(seeds.first { $0.recipe.id == "iba.espresso-martini" })
    let coffee = render(espresso.recipe)
    #expect(coffee.layer == nil && coffee.opaque)
    #expect(coffee.foam != nil && coffee.spec.garnish.contains(.beans))
  }
}
