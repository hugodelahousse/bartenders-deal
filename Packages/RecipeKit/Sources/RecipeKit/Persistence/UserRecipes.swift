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
      context.insert(try UserRecipeRecord(recipe, now: now))
    }
    try context.save()
    return recipe
  }

  /// Deletes a user recipe and its notes. Remixes of it keep their `remixedFrom` (the parent just
  /// no longer resolves).
  public static func delete(_ id: RecipeID, in context: ModelContext) throws {
    guard isUserRecipe(id) else { throw RecipeEditError.notAUserRecipe(id) }
    guard try record(id, in: context) != nil else { throw RecipeEditError.recipeNotFound(id) }
    // Every copy of the row, should sync ever have produced two.
    try context.delete(model: UserRecipeRecord.self, where: #Predicate { $0.id == id })
    try context.delete(model: BookEntryRecord.self, where: #Predicate { $0.recipeID == id })
    try RecipeNotes.deleteAll(for: id, in: context)
    try context.save()
  }

  /// Stored recipes remixed from `id`, by name.
  public static func remixes(of id: RecipeID, in context: ModelContext) throws -> [Recipe] {
    let descriptor = FetchDescriptor<UserRecipeRecord>(
      predicate: #Predicate { $0.remixedFrom == id }, sortBy: [SortDescriptor(\.name)])
    return try newest(try context.fetch(descriptor)).map { try $0.recipe() }
  }

  /// The stored row for `id` (the newest, should sync ever have produced two).
  private static func record(_ id: RecipeID, in context: ModelContext) throws -> UserRecipeRecord? {
    newest(
      try context.fetch(FetchDescriptor<UserRecipeRecord>(predicate: #Predicate { $0.id == id }))
    ).first
  }

  /// One row per recipe ID, the highest revision (then the last saved), in input order.
  static func newest(_ records: [UserRecipeRecord]) -> [UserRecipeRecord] {
    var kept: [RecipeID: UserRecipeRecord] = [:]
    var order: [RecipeID] = []
    for record in records {
      if let current = kept[record.id] {
        if (record.revision, record.updatedAt) > (current.revision, current.updatedAt) {
          kept[record.id] = record
        }
      } else {
        kept[record.id] = record
        order.append(record.id)
      }
    }
    return order.compactMap { kept[$0] }
  }
}

/// Every recipe in the container: seeded ones (seed store) and the user's (user store).
public enum StoredRecipes {
  /// All readable recipes, by name (`localizedStandardCompare`). Rows that can't be decoded are passed to `skipped`.
  public static func all(
    in context: ModelContext, skipped: (RecipeID, any Error) -> Void = { _, _ in }
  ) throws -> [Recipe] {
    var recipes: [Recipe] = []
    var ids = Set<RecipeID>()
    func add(_ id: RecipeID, _ decode: () throws -> Recipe) {
      do {
        let recipe = try decode()
        if ids.insert(recipe.id).inserted { recipes.append(recipe) }
      } catch {
        skipped(id, error)
      }
    }
    for record in UserRecipes.newest(try context.fetch(FetchDescriptor<UserRecipeRecord>())) {
      add(record.id, record.recipe)
    }
    for record in try context.fetch(FetchDescriptor<RecipeRecord>()) {
      add(record.id, record.recipe)
    }
    // The order SwiftData's name sort gave before the stores were split.
    return recipes.sorted {
      switch $0.shownName().localizedStandardCompare($1.shownName()) {
      case .orderedAscending: true
      case .orderedDescending: false
      case .orderedSame: $0.id < $1.id
      }
    }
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

  /// An unsaved user copy of this recipe that points back at it. The copy has no aliases, IBA category,
  /// source link or image of its own, and its steps are plain text: ingredient tags
  /// (`{index:label}`) point at ingredient positions, which the user is free to reorder.
  public func remix(id: RecipeID = UserRecipes.newID(), name: String? = nil) -> Recipe {
    var copy = self
    copy.id = id
    copy.name = name ?? "\(self.name) Remix"
    copy.aliases = nil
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
