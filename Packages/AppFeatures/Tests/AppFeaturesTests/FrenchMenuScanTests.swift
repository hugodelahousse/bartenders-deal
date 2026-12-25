import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// A French bar menu (#247) reads like an English one: drinks, their flavors, and a draft.
struct FrenchMenuScanTests {
  /// Two drinks, each a heading over its flavors, as Vision reports them (bottom-left origin).
  let lines = [
    ScanText("Le Jardin  12", CGRect(x: 0.1, y: 0.80, width: 0.3, height: 0.03)),
    ScanText(
      "Gin, citron vert, sirop de basilic,", CGRect(x: 0.1, y: 0.76, width: 0.5, height: 0.03)),
    ScanText("concombre et blanc d'oeuf", CGRect(x: 0.1, y: 0.72, width: 0.45, height: 0.03)),
    ScanText("Vieux Carré Maison  14", CGRect(x: 0.1, y: 0.60, width: 0.4, height: 0.03)),
    ScanText(
      "Rhum ambré, vermouth rouge, Bénédictine", CGRect(x: 0.1, y: 0.56, width: 0.55, height: 0.03)),
  ]

  @Test func readsTheDrinks() throws {
    let drinks = MenuReader.drinks(in: lines)
    #expect(drinks.map(\.name) == ["Le Jardin", "Vieux Carré Maison"])
    let jardin = try #require(drinks.first)
    #expect(
      jardin.ingredients == ["gin", "citron vert", "sirop de basilic", "concombre", "blanc d'oeuf"])
  }

  @Test func draftsInEnglishNames() throws {
    let jardin = try #require(MenuReader.drinks(in: lines).first)
    let recipe = MenuRecipe.recipe(for: jardin, volumeUnit: .ml)
    let names = recipe.ingredients.map { $0.name.lowercased() }
    #expect(names.contains("lime juice"))
    #expect(names.contains("basil syrup"))
    #expect(names.contains("pasteurized egg white"))
    #expect(recipe.technique == .shake)
    #expect(recipe.glass == .cocktail)  // the egg white

    let carre = try #require(MenuReader.drinks(in: lines).last)
    let stirred = MenuRecipe.recipe(for: carre, volumeUnit: .ml)
    #expect(
      stirred.ingredients.map { $0.name.lowercased() }.prefix(2) == ["dark rum", "sweet vermouth"])
    #expect(stirred.technique == .stir)
  }

  @Test func frenchFlavors() {
    #expect(MenuRecipe.english("citron vert") == "lime")
    #expect(MenuRecipe.english("sirop de gingembre") == "ginger syrup")
    #expect(MenuRecipe.english("jus d'ananas") == "pineapple juice")
    #expect(MenuRecipe.english("lime") == nil)
  }
}
