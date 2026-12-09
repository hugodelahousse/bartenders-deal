import Foundation
import SwiftData

/// Recipes the user writes or remixes: `user.<uuid>` IDs, `source == .user`. Seeded recipes are
/// read-only; changing one means remixing it into a user copy that keeps `remixedFrom`.
public enum UserRecipes {
  public static let idPrefix = "user."

  public static func newID() -> RecipeID { idPrefix + UUID().uuidString.lowercased() }

  public static func isUserRecipe(_ id: RecipeID) -> Bool { id.hasPrefix(idPrefix) }

  /// Inserts `recipe`, or replaces the stored one with the same ID and bumps its revision.
  /// Returns what was stored.
  @discardableResult
  public static func save(_ recipe: Recipe, in context: ModelContext, now: Date = .now) throws
    -> Recipe
  {
    guard recipe.source == .user, isUserRecipe(recipe.id) else {
      throw RecipeEditError.notAUserRecipe(recipe.id)
    }
    var recipe = recipe
    recipe.name = recipe.name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !recipe.name.isEmpty else { throw RecipeEditError.emptyName }
    if let record = try record(recipe.id, in: context) {
      recipe.revision = max(recipe.revision, record.revision) + 1
      try record.update(from: recipe, now: now)
    } else {
      recipe.revision = max(recipe.revision, 1)
      context.insert(try RecipeRecord(recipe, now: now))
    }
    try context.save()
    return recipe
  }

  /// Deletes a user recipe and its notes. Remixes of it keep their `remixedFrom` (the parent just
  /// no longer resolves).
  public static func delete(_ id: RecipeID, in context: ModelContext) throws {
    guard isUserRecipe(id) else { throw RecipeEditError.notAUserRecipe(id) }
    guard let record = try record(id, in: context) else {
      throw RecipeEditError.recipeNotFound(id)
    }
    context.delete(record)
    try RecipeNotes.deleteAll(for: id, in: context)
    try context.save()
  }

  /// Stored recipes remixed from `id`, by name.
  public static func remixes(of id: RecipeID, in context: ModelContext) throws -> [Recipe] {
    let descriptor = FetchDescriptor<RecipeRecord>(
      predicate: #Predicate { $0.remixedFrom == id }, sortBy: [SortDescriptor(\.name)])
    return try context.fetch(descriptor).map { try $0.recipe() }
  }

  private static func record(_ id: RecipeID, in context: ModelContext) throws -> RecipeRecord? {
    try context.fetch(FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.id == id })).first
  }
}

extension Recipe {
  /// A new, unsaved user recipe.
  public static func newUserRecipe(id: RecipeID = UserRecipes.newID()) -> Recipe {
    Recipe(
      id: id, name: "", source: .user, summary: "", ingredients: [], steps: [], technique: .shake,
      glass: .cocktail, ice: .none,
      tags: RecipeTags(baseSpirits: [], flavors: [], strength: .medium)
    )
  }

  /// An unsaved user copy of this recipe that points back at it. The copy has no IBA category,
  /// source link or image of its own, and its steps are plain text: ingredient tags
  /// (`{index:label}`) point at ingredient positions, which the user is free to reorder.
  public func remix(id: RecipeID = UserRecipes.newID(), name: String? = nil) -> Recipe {
    var copy = self
    copy.id = id
    copy.name = name ?? "\(self.name) Remix"
    copy.source = .user
    copy.ibaCategory = nil
    copy.remixedFrom = self.id
    copy.steps = plainTextSteps
    copy.revision = 1
    copy.image = nil
    copy.sourceURL = nil
    copy.importedFrom = nil
    return copy
  }

  public var isUserRecipe: Bool { source == .user }
}
