import Foundation
import SwiftData
import Testing

@testable import RecipeKit

@MainActor
struct RecipeBookTests {
  private let negroni = "iba.negroni"
  private let mojito = "iba.mojito"
  private let userRecipe = "user.12345678-1234-1234-1234-123456789012"

  @Test func addRemoveMoveAndPersist() throws {
    let container = try RecipeStore.makeContainer(inMemory: true)
    let ids: Set = [negroni, mojito, userRecipe]
    let book = RecipeBook(knownRecipeIDs: ids, context: ModelContext(container))
    let date = Date(timeIntervalSince1970: 42)
    #expect(book.entries.isEmpty)
    book.add(negroni, at: date)
    book.add(negroni, at: .now)
    book.add(mojito)
    book.add(userRecipe)
    #expect(book.contains(negroni))
    #expect(book.entries.map(\.recipeID) == [negroni, mojito, userRecipe])
    book.move(userRecipe, to: 0)
    book.remove(mojito)
    #expect(!book.contains(mojito))
    #expect(book.entries.map(\.recipeID) == [userRecipe, negroni])
    #expect(book.entries.last?.addedAt == date)
    let reopened = RecipeBook(knownRecipeIDs: ids, context: ModelContext(container))
    #expect(reopened.entries == book.entries)
    #expect(try ModelContext(container).fetchCount(FetchDescriptor<BookEntryRecord>()) == 2)
  }

  /// Another device's changes arrive in the store; the next change keeps them.
  @Test func keepsEntriesThatArriveFromAnotherDevice() throws {
    let container = try RecipeStore.makeContainer(inMemory: true)
    let ids: Set = [negroni, mojito, userRecipe]
    let book = RecipeBook(knownRecipeIDs: ids, context: ModelContext(container))
    book.add(negroni)
    let other = ModelContext(container)
    other.insert(BookEntryRecord(recipeID: mojito, addedAt: .now, position: 5))
    // The same recipe saved on both devices: shown once.
    other.insert(BookEntryRecord(recipeID: negroni, addedAt: .now, position: 6))
    try other.save()
    book.add(userRecipe)
    #expect(book.entries.map(\.recipeID) == [negroni, mojito, userRecipe])
    book.remove(negroni)
    #expect(book.entries.map(\.recipeID) == [mojito, userRecipe])
    #expect(try other.fetchCount(FetchDescriptor<BookEntryRecord>()) == 2)
  }

  @Test func skipsUnknownIDs() {
    let book = RecipeBook(knownRecipeIDs: [negroni, mojito, userRecipe])
    for id in [negroni, mojito, userRecipe] { book.add(id) }
    book.updateKnownRecipeIDs([negroni, userRecipe])
    book.add("iba.unknown")
    #expect(!book.contains(mojito))
    #expect(book.entries.map(\.recipeID) == [negroni, userRecipe])
    book.move(negroni, to: 1)
    #expect(book.entries.map(\.recipeID) == [userRecipe, negroni])
    book.updateKnownRecipeIDs([negroni, mojito, userRecipe])
    #expect(book.entries.map(\.recipeID) == [userRecipe, mojito, negroni])
  }

  @Test func reimportKeepsTheBook() throws {
    let container = try RecipeStore.makeContainer(inMemory: true)
    let context = container.mainContext
    var seed = try SeedCatalog.bundled()
    try SeedImporter.importSeed(seed, into: context)
    func knownIDs() throws -> Set<RecipeID> {
      Set(try StoredRecipes.all(in: context).map(\.id))
    }
    let book = try RecipeBook(knownRecipeIDs: knownIDs(), context: context)
    book.add(negroni)
    book.add(mojito)
    let index = try #require(seed.recipes.firstIndex { $0.id == negroni })
    seed.recipes[index].revision += 1
    #expect(try SeedImporter.importSeed(seed, into: context).updated == 1)
    let reopened = try RecipeBook(knownRecipeIDs: knownIDs(), context: ModelContext(container))
    #expect(reopened.entries == book.entries)
    #expect(reopened.entries.map(\.recipeID) == [negroni, mojito])
  }
}
