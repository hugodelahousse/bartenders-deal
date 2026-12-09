import RecipeKit
import SwiftUI
import Testing

@testable import AppFeatures

@MainActor
@Suite struct ProceduralDrinkTests {
  /// Every seeded recipe gets a procedural drawing that renders, and they're mostly distinct.
  @Test func allRecipesRender() throws {
    let recipes = Fixtures.library.recipes
    #expect(recipes.count > 102)  // IBA + common classics
    #expect(recipes.contains { $0.source == .classic })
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

  /// Painted art wins; its fallback (used when there is no image) is the procedural drink.
  @Test func recipeArtworkFallsBackToProceduralDrink() {
    var recipe = Fixtures.recipe("iba.zombie")
    recipe.id = "user.unpainted-recipe"
    recipe.source = .user
    recipe.image = nil
    guard case .illustration(let name, let fallback) = Artwork.recipe(recipe) else {
      Issue.record("expected an illustration slot")
      return
    }
    #expect(name == recipe.id)
    #expect(!CocktailIllustration.hasArt(for: recipe.id))
    #expect(CocktailIllustration.hasArt(for: "iba.zombie"))
    #expect(CocktailIllustration.hasArt(for: "iba.negroni"))
    #expect(fallback.drink != nil)
  }
}

extension ProceduralDrink {
  fileprivate var withoutSeed: ProceduralDrink {
    var copy = self
    copy.seed = 0
    return copy
  }
}
