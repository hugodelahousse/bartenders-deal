import Foundation
import OSLog
import RecipeKit

/// User recipes, remixes and notes. Every change is saved to the store, then `recipes` and
/// `notes` are re-read so views observing the library update.
extension RecipeLibrary {
  /// The recipe `id` was remixed from, if it's still in the library.
  public func parent(of recipe: Recipe) -> Recipe? {
    recipe.remixedFrom.flatMap(self.recipe(id:))
  }

  /// Recipes remixed from `id`, by name.
  public func remixes(of id: RecipeID) -> [Recipe] {
    recipes.filter { $0.remixedFrom == id }
  }

  /// Recipes the user wrote or remixed, by name.
  public var userRecipes: [Recipe] { recipes.filter(\.isUserRecipe) }

  /// Saves a new or edited user recipe and returns the stored copy (revision bumped).
  @discardableResult
  public func save(_ recipe: Recipe, now: Date = .now) throws -> Recipe {
    let saved = try UserRecipes.save(recipe, in: container.mainContext, now: now)
    reload()
    return saved
  }

  /// Deletes a user recipe and its notes.
  public func delete(_ id: RecipeID) throws {
    try UserRecipes.delete(id, in: container.mainContext)
    reload()
  }

  public func notes(for id: RecipeID) -> [RecipeNote] { notes[id] ?? [] }

  @discardableResult
  public func addNote(_ text: String, to id: RecipeID, now: Date = .now) throws -> RecipeNote {
    defer { reloadNotes() }
    return try RecipeNotes.add(text, to: id, in: container.mainContext, now: now)
  }

  public func updateNote(_ id: UUID, text: String, now: Date = .now) throws {
    defer { reloadNotes() }
    try RecipeNotes.update(id, text: text, in: container.mainContext, now: now)
  }

  public func deleteNote(_ id: UUID) throws {
    defer { reloadNotes() }
    try RecipeNotes.delete(id, in: container.mainContext)
  }

  func reloadNotes() {
    do {
      notes = try RecipeNotes.all(in: container.mainContext)
    } catch {
      Logger(subsystem: "BartendersDeal", category: "RecipeLibrary")
        .error("Notes fetch failed: \(error)")
      notes = [:]
    }
  }
}
