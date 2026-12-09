import Foundation
import SwiftData
import Testing

@testable import RecipeKit

@Suite("User recipes, remixes and notes")
@MainActor
struct UserRecipesTests {
  let container: ModelContainer
  let context: ModelContext
  let date = Date(timeIntervalSince1970: 1_700_000_000)

  init() throws {
    container = try RecipeStore.makeContainer(inMemory: true)
    context = ModelContext(container)
    try SeedImporter.importBundledSeed(into: context)
  }

  func stored(_ id: RecipeID) throws -> Recipe? {
    try context.fetch(FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.id == id }))
      .first?.recipe()
  }

  func negroni() throws -> Recipe { try #require(try stored("iba.negroni")) }

  func sample(name: String = "Lime Fizz") -> Recipe {
    var recipe = Recipe.newUserRecipe()
    recipe.name = name
    recipe.ingredients = [
      RecipeIngredient(name: "Gin", amount: .ml(45)),
      RecipeIngredient(name: "Lime juice", amount: .ml(20)),
      RecipeIngredient(name: "Lime wheel", isGarnish: true),
    ]
    recipe.steps = ["Shake with ice.", "Strain into a chilled coupe."]
    return recipe
  }

  // MARK: Create, edit, delete

  @Test func newRecipeHasAUserID() {
    let recipe = Recipe.newUserRecipe()
    #expect(recipe.id.hasPrefix("user."))
    #expect(UUID(uuidString: String(recipe.id.dropFirst("user.".count))) != nil)
    #expect(recipe.source == .user)
  }

  @Test func createEditDeleteRoundTrip() throws {
    let created = try UserRecipes.save(sample(), in: context, now: date)
    #expect(created.revision == 1)
    #expect(try stored(created.id) == created)

    var edited = created
    edited.name = "  Lime Fizz No. 2 "
    edited.steps.append("Top with soda.")
    let saved = try UserRecipes.save(edited, in: context, now: date)
    #expect(saved.revision == 2)
    #expect(saved.name == "Lime Fizz No. 2")
    #expect(try stored(created.id)?.steps.count == 3)

    try RecipeNotes.add("More lime", to: created.id, in: context)
    try UserRecipes.delete(created.id, in: context)
    #expect(try stored(created.id) == nil)
    #expect(try RecipeNotes.notes(for: created.id, in: context).isEmpty)
  }

  @Test func seededRecipesAreReadOnly() throws {
    var negroni = try negroni()
    negroni.summary = "Edited"
    #expect(throws: RecipeEditError.notAUserRecipe("iba.negroni")) {
      try UserRecipes.save(negroni, in: context)
    }
    negroni.source = .user
    #expect(throws: RecipeEditError.notAUserRecipe("iba.negroni")) {
      try UserRecipes.save(negroni, in: context)
    }
    #expect(throws: RecipeEditError.notAUserRecipe("iba.negroni")) {
      try UserRecipes.delete("iba.negroni", in: context)
    }
    #expect(try stored("iba.negroni")?.summary != "Edited")
  }

  @Test func nameIsRequired() throws {
    #expect(throws: RecipeEditError.emptyName) {
      try UserRecipes.save(sample(name: "  "), in: context)
    }
  }

  // MARK: Remix

  @Test func remixCopiesAndLinks() throws {
    let negroni = try negroni()
    let remix = negroni.remix(name: "Mezcal Negroni")
    #expect(remix.id.hasPrefix("user."))
    #expect(remix.source == .user)
    #expect(remix.remixedFrom == "iba.negroni")
    #expect(remix.ingredients == negroni.ingredients)
    // Tags point at ingredient positions the user may reorder, so a remix gets plain text.
    #expect(negroni.steps.contains { $0.contains("{") })
    #expect(remix.steps == negroni.plainTextSteps)
    #expect(remix.steps[1] == "Pour in the gin, Campari and vermouth.")
    #expect(remix.glass == negroni.glass)
    #expect(remix.tags == negroni.tags)
    #expect(remix.ibaCategory == nil)
    #expect(remix.sourceURL == nil)

    try UserRecipes.save(remix, in: context)
    #expect(
      try UserRecipes.remixes(of: "iba.negroni", in: context).map(\.name) == ["Mezcal Negroni"])
    #expect(try UserRecipes.remixes(of: "iba.daiquiri", in: context).isEmpty)
  }

  @Test func remixOfARemix() throws {
    let first = try UserRecipes.save(try negroni().remix(name: "A"), in: context)
    let second = try UserRecipes.save(first.remix(name: "B"), in: context)
    #expect(second.remixedFrom == first.id)
    #expect(try UserRecipes.remixes(of: first.id, in: context).map(\.id) == [second.id])
  }

  @Test func plainTextStepsPassThroughTheMarkupHelper() throws {
    let recipe = try UserRecipes.save(sample(), in: context)
    #expect(recipe.plainTextSteps == recipe.steps)
    for step in recipe.steps {
      #expect(recipe.stepSegments(step) == [.text(step)])
    }
  }

  // MARK: Notes

  @Test func notesCRUD() throws {
    let first = try RecipeNotes.add(
      " a bit more lime \n", to: "iba.negroni", in: context, now: date)
    #expect(first.text == "a bit more lime")
    #expect(!first.isEdited)
    let second = try RecipeNotes.add(
      "Use Cocchi instead of Carpano", to: "iba.negroni", in: context,
      now: date.addingTimeInterval(60))
    try RecipeNotes.add("Other drink", to: "iba.daiquiri", in: context)

    #expect(
      try RecipeNotes.notes(for: "iba.negroni", in: context).map(\.id) == [second.id, first.id])

    let updated = try RecipeNotes.update(
      first.id, text: "A lot more lime", in: context, now: date.addingTimeInterval(120))
    #expect(updated.text == "A lot more lime")
    #expect(updated.isEdited)
    #expect(updated.createdAt == date)

    try RecipeNotes.delete(second.id, in: context)
    #expect(
      try RecipeNotes.notes(for: "iba.negroni", in: context).map(\.text) == ["A lot more lime"])
    #expect(try RecipeNotes.all(in: context).keys.sorted() == ["iba.daiquiri", "iba.negroni"])
  }

  @Test func emptyNotesAreRejected() throws {
    #expect(throws: RecipeEditError.emptyNote) {
      try RecipeNotes.add("   ", to: "iba.negroni", in: context)
    }
    let note = try RecipeNotes.add("Keep", to: "iba.negroni", in: context)
    #expect(throws: RecipeEditError.emptyNote) {
      try RecipeNotes.update(note.id, text: "", in: context)
    }
    #expect(try RecipeNotes.notes(for: "iba.negroni", in: context).map(\.text) == ["Keep"])
  }

  // MARK: Seed re-import

  @Test func userDataSurvivesSeedReimport() throws {
    let remix = try UserRecipes.save(try negroni().remix(name: "Mezcal Negroni"), in: context)
    let mine = try UserRecipes.save(sample(), in: context)
    try RecipeNotes.add("Stir longer", to: "iba.negroni", in: context)
    try RecipeNotes.add("Perfect", to: remix.id, in: context)

    // A later app version bumps the Negroni's revision: the seed row updates, user data stays.
    var seed = try SeedCatalog.bundled()
    let index = try #require(seed.recipes.firstIndex { $0.id == "iba.negroni" })
    seed.recipes[index].revision += 1
    seed.recipes[index].summary = "Updated summary"
    let result = try SeedImporter.importSeed(seed, into: context)
    #expect(result.updated == 1)
    #expect(result.orphaned.isEmpty)

    #expect(try stored("iba.negroni")?.summary == "Updated summary")
    #expect(try stored(remix.id) == remix)
    #expect(try stored(mine.id) == mine)
    #expect(try RecipeNotes.notes(for: "iba.negroni", in: context).map(\.text) == ["Stir longer"])
    #expect(try RecipeNotes.notes(for: remix.id, in: context).map(\.text) == ["Perfect"])
    #expect(try UserRecipes.remixes(of: "iba.negroni", in: context).map(\.id) == [remix.id])
  }

  @Test func userDataSurvivesReopeningTheStore() throws {
    let url = FileManager.default.temporaryDirectory
      .appending(path: "user-recipes-\(UUID().uuidString).store")
    defer { try? FileManager.default.removeItem(at: url) }
    let id: RecipeID
    do {
      let container = try RecipeStore.makeContainer(url: url)
      let context = ModelContext(container)
      try SeedImporter.importBundledSeed(into: context)
      id = try UserRecipes.save(sample(), in: context).id
      try RecipeNotes.add("Note", to: id, in: context)
    }
    let reopened = ModelContext(try RecipeStore.makeContainer(url: url))
    try SeedImporter.importBundledSeed(into: reopened)
    let record = try reopened.fetch(
      FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.id == id })
    ).first
    #expect(try record?.recipe().name == "Lime Fizz")
    #expect(try RecipeNotes.notes(for: id, in: reopened).map(\.text) == ["Note"])
  }
}
