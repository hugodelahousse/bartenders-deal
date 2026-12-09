import RecipeKit
import SwiftUI
import Testing

@testable import AppFeatures

@MainActor
@Suite struct ProceduralDrinkTests {
  /// Every seeded recipe gets a procedural drawing that renders, and they're mostly distinct.
  @Test func allRecipesRender() throws {
    let recipes = Fixtures.library.recipes
    #expect(recipes.count == 102)
    for recipe in recipes {
      let art = PlaceholderArt(recipe: recipe)
      let drink = try #require(art.drink, "\(recipe.id)")
      #expect(drink.glass == recipe.glass)
      let renderer = ImageRenderer(
        content: ProceduralDrinkView(drink: drink).frame(width: 120, height: 120))
      renderer.scale = 1
      let image = try #require(renderer.uiImage, "\(recipe.id) didn't render")
      #expect(image.size == CGSize(width: 120, height: 120))
    }
    let distinct = Set(recipes.map { ProceduralDrink(recipe: $0).withoutSeed })
    #expect(distinct.count >= 80, "only \(distinct.count) distinct drinks")
  }

  @Test func ingredientsDriveTheDrawing() {
    let negroni = ProceduralDrink(recipe: Fixtures.recipe("iba.negroni"))
    #expect(negroni.liquid.red > negroni.liquid.green * 2)
    #expect(ProceduralDrink(recipe: Fixtures.recipe("iba.pisco-sour")).foam != nil)
    #expect(ProceduralDrink(recipe: Fixtures.recipe("iba.french-75")).sparkling)
    #expect(ProceduralDrink(recipe: Fixtures.recipe("iba.dry-martini")).garnishes.contains(.olive))
    #expect(ProceduralDrink(recipe: Fixtures.recipe("iba.sherry-cobbler")).ice == .crushed)
  }

  @Test func recipeArtworkUsesProceduralDrink() {
    guard case .placeholder(let art) = Artwork.recipe(Fixtures.recipe("iba.zombie")) else {
      Issue.record("expected placeholder art")
      return
    }
    #expect(art.drink != nil)
  }
}

extension ProceduralDrink {
  fileprivate var withoutSeed: ProceduralDrink {
    var copy = self
    copy.seed = 0
    return copy
  }
}
