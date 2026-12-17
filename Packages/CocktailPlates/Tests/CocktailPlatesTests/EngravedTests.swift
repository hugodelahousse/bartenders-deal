import RecipeKit
import Testing

@testable import CocktailPlates

@Suite struct EngravedTests {
  @Test func cardOnlyLabelsTheDrinkAndIngredients() {
    let spec = PlateSpec(
      number: "007", name: "A very long name for a house cocktail", glass: .nick,
      color: PlateColor("#e99c22"), method: "Stirred",
      notes: "Barrel-aged gin · Italian sweet vermouth · Orange bitters")
    let scene = PlateRenderer.scene(spec, style: .engraved, layout: .card)
    func labels(_ nodes: [PlateNode]) -> [String] {
      nodes.flatMap { node -> [String] in
        switch node {
        case .group(let children, _): return labels(children)
        case .text(let text, _, let style):
          let width = PlateFonts.width(
            text, face: style.face ?? .mono, size: style.fontSize ?? 16,
            spacing: style.letterSpacing ?? 0)
          #expect(width <= 249)
          return [text]
        default: return []
        }
      }
    }
    #expect(labels(scene.nodes) == [spec.name, spec.notes.uppercased()])
  }

  @Test func bothStylesDepictTheSameServing() throws {
    for seed in try Seeds.all() {
      let spec = PlateSpec(recipe: seed.recipe)
      let engraved = DrinkModel(spec, style: .engraved)
      let riso = DrinkModel(spec, style: .riso)
      #expect(engraved.glass.side == riso.glass.side)
      #expect(engraved.fillY == riso.fillY)
      #expect(engraved.color == riso.color && engraved.opacity == riso.opacity)
      #expect(engraved.gradient == riso.gradient && engraved.spec.layer == riso.spec.layer)
      #expect(engraved.ice.map(\.c) == riso.ice.map(\.c))
      #expect(engraved.crushed?.h == riso.crushed?.h)
      #expect(engraved.prims.map(\.c) == riso.prims.map(\.c), "\(spec.name)")
    }
  }

  @Test func muddlingFreshMintWithLimeAddsHazeInCustomDrinks() throws {
    let seed = try #require(Seeds.all().first { $0.recipe.id == "iba.mojito" })
    var recipe = seed.recipe
    recipe.name = "House highball"
    recipe.id = "user.house"
    recipe.source = .user
    recipe.steps = []
    let muddled = DrinkModel(PlateSpec(recipe: recipe), style: .engraved)
    recipe.technique = .build
    let built = DrinkModel(PlateSpec(recipe: recipe), style: .engraved)
    #expect(muddled.opacity > built.opacity && !muddled.opaque)
    #expect(muddled.colorAt(muddled.glass.floorY).g < muddled.colorAt(muddled.fillY).g)
    #expect(muddled.spec.ice == .cubes && !muddled.ice.isEmpty)
    #expect(!muddled.bubbles.isEmpty)
    #expect(built.gradient == nil)
  }
}
