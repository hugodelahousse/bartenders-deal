import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// The library's editing API (user recipes, remixes, notes) and what the rest of the app sees.
@MainActor
struct RecipeLibraryEditingTests {
  /// A fresh store per test, so edits never leak into `Fixtures.library`.
  let library = RecipeLibrary.inMemory()

  @Test func savedRecipesShowUpAndDeleteCleanly() throws {
    var recipe = Recipe.newUserRecipe()
    recipe.name = "Lime Fizz"
    recipe.ingredients = [RecipeIngredient(name: "Gin", amount: .ml(45))]
    let seeded = library.recipes.count
    let saved = try library.save(recipe)
    #expect(library.recipes.count == seeded + 1)
    #expect(library.userRecipes.map(\.id) == [saved.id])
    #expect(library.recipe(id: saved.id)?.name == "Lime Fizz")

    try library.addNote("More gin", to: saved.id)
    try library.delete(saved.id)
    #expect(library.recipes.count == seeded)
    #expect(library.notes(for: saved.id).isEmpty)
  }

  @Test func remixLinksBothWays() throws {
    let negroni = Fixtures.recipe("iba.negroni")
    let remix = try library.save(negroni.remix(name: "Mezcal Negroni"))
    #expect(library.parent(of: remix) == negroni)
    #expect(library.remixes(of: negroni.id).map(\.name) == ["Mezcal Negroni"])
    #expect(library.parent(of: negroni) == nil)
  }

  @Test func notesUpdateTheLibrary() throws {
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    let note = try library.addNote("A bit more lime", to: "iba.daiquiri", now: date)
    try library.addNote("Try demerara", to: "iba.daiquiri", now: date.addingTimeInterval(1))
    #expect(library.notes(for: "iba.daiquiri").map(\.text) == ["Try demerara", "A bit more lime"])
    try library.updateNote(note.id, text: "A lot more lime")
    #expect(library.notes(for: "iba.daiquiri").last?.text == "A lot more lime")
    try library.deleteNote(note.id)
    #expect(library.notes(for: "iba.daiquiri").map(\.text) == ["Try demerara"])
  }

  @Test func myBarIncludesUserRecipes() throws {
    let bar: Set<IngredientKey> = ["gin", "lime", "sugar"]
    let model = MyBarModel(recipes: library.recipes, bar: bar)
    #expect(!model.results.canMake.contains { $0.recipe.name == "Gin Rickey-ish" })

    var recipe = Recipe.newUserRecipe()
    recipe.name = "Gin Rickey-ish"
    recipe.ingredients = [
      RecipeIngredient(name: "Gin", amount: .ml(50)),
      RecipeIngredient(name: "Fresh lime juice", amount: .ml(15)),
      RecipeIngredient(name: "Sugar syrup", amount: .ml(10)),
    ]
    try library.save(recipe)
    model.update(recipes: library.recipes)
    #expect(model.results.canMake.contains { $0.recipe.name == "Gin Rickey-ish" })

    // One ingredient short: listed under "missing one".
    recipe = Recipe.newUserRecipe()
    recipe.name = "Yuzu Sour"
    recipe.ingredients = [
      RecipeIngredient(name: "Gin", amount: .ml(50)),
      RecipeIngredient(name: "Yuzu juice", amount: .ml(20)),
    ]
    try library.save(recipe)
    model.update(recipes: library.recipes)
    #expect(model.results.missingOne.contains { $0.recipe.name == "Yuzu Sour" })
  }
}
