import Foundation
import SwiftData

/// SwiftData row for a seeded `Recipe` (IBA, and any later bundled seed). Seed rows live in the
/// local seed store (`RecipeStore.seedConfigurationName`), never in the iCloud-synced user store:
/// every device imports the bundled seed itself. The user's own recipes are `UserRecipeRecord`s.
///
/// The full recipe is kept as an encoded `Recipe` (`payload`). The columns next
/// to it are copies of the fields we sort, filter and search on, kept in sync by
/// `update(from:)`. This keeps the persisted schema small and stable: adding a
/// field to `Recipe` doesn't need a SwiftData migration unless we also want to
/// query on it.
@Model
public final class RecipeRecord {
  @Attribute(.unique) public private(set) var id: String
  public private(set) var name: String
  /// `RecipeSource.rawValue`
  public private(set) var source: String
  /// `IBACategory.rawValue`
  public private(set) var ibaCategory: String?
  public private(set) var remixedFrom: String?
  public private(set) var revision: Int
  /// `Strength.rawValue`
  public private(set) var strength: String
  /// `BaseSpirit.rawValue`s joined as `|gin|vodka|`. Query with
  /// `RecipeRecord.facetToken(_:)`. Stored as a string, not `[String]`, because
  /// SwiftData can't evaluate `contains` predicates on array attributes.
  public private(set) var baseSpiritsFacet: String
  /// Lower-cased ingredient names joined the same way (`|gin|campari|sweet vermouth|`),
  /// for "what can I make with…" search.
  public private(set) var ingredientsFacet: String
  public private(set) var payload: Data
  public private(set) var createdAt: Date
  public private(set) var updatedAt: Date

  public init(_ recipe: Recipe, now: Date = .now) throws {
    id = recipe.id
    name = recipe.name
    source = recipe.source.rawValue
    revision = recipe.revision
    strength = recipe.tags.strength.rawValue
    baseSpiritsFacet = ""
    ingredientsFacet = ""
    payload = Data()
    createdAt = now
    updatedAt = now
    try update(from: recipe, now: now)
  }

  /// Replaces this row's contents with `recipe`. The ID never changes.
  public func update(from recipe: Recipe, now: Date = .now) throws {
    precondition(recipe.id == id, "A record's recipe ID never changes")
    let columns = try RecipeColumns(recipe)
    name = columns.name
    source = columns.source
    ibaCategory = columns.ibaCategory
    remixedFrom = columns.remixedFrom
    revision = columns.revision
    strength = columns.strength
    baseSpiritsFacet = columns.baseSpiritsFacet
    ingredientsFacet = columns.ingredientsFacet
    payload = columns.payload
    updatedAt = now
  }

  /// The stored recipe.
  public func recipe() throws -> Recipe {
    try JSONDecoder().decode(Recipe.self, from: payload)
  }

  /// The token to look for in a facet column, e.g. `facetToken("gin") == "|gin|"`.
  public static func facetToken(_ value: String) -> String { "|\(value)|" }
}

/// SwiftData row for a recipe the user wrote, remixed or imported (`user.<uuid>`). Lives in the
/// user store, which syncs through the user's iCloud (CloudKit private database). CloudKit rules
/// apply: no unique constraints (IDs are UUIDs, and readers keep the newest row if a sync ever
/// produces two), and every attribute is optional or has a default.
///
/// Same columns as `RecipeRecord`, so search and filters work the same on both.
@Model
public final class UserRecipeRecord {
  public private(set) var id: String = ""
  public private(set) var name: String = ""
  public private(set) var source: String = RecipeSource.user.rawValue
  public private(set) var ibaCategory: String?
  public private(set) var remixedFrom: String?
  public private(set) var revision: Int = 0
  public private(set) var strength: String = ""
  public private(set) var baseSpiritsFacet: String = ""
  public private(set) var ingredientsFacet: String = ""
  public private(set) var payload: Data = Data()
  public private(set) var createdAt: Date = Date.distantPast
  public private(set) var updatedAt: Date = Date.distantPast

  public init(_ recipe: Recipe, now: Date = .now) throws {
    id = recipe.id
    createdAt = now
    try update(from: recipe, now: now)
  }

  /// A row copied column for column from an older store (`LegacyStoreMigration`): the payload
  /// bytes are kept as they are, even if this build can't decode them.
  init(
    id: String, name: String, source: String, ibaCategory: String?, remixedFrom: String?,
    revision: Int, strength: String, baseSpiritsFacet: String, ingredientsFacet: String,
    payload: Data, createdAt: Date, updatedAt: Date
  ) {
    self.id = id
    self.name = name
    self.source = source
    self.ibaCategory = ibaCategory
    self.remixedFrom = remixedFrom
    self.revision = revision
    self.strength = strength
    self.baseSpiritsFacet = baseSpiritsFacet
    self.ingredientsFacet = ingredientsFacet
    self.payload = payload
    self.createdAt = createdAt
    self.updatedAt = updatedAt
  }

  /// Replaces this row's contents with `recipe`. The ID never changes.
  public func update(from recipe: Recipe, now: Date = .now) throws {
    precondition(recipe.id == id, "A record's recipe ID never changes")
    let columns = try RecipeColumns(recipe)
    name = columns.name
    source = columns.source
    ibaCategory = columns.ibaCategory
    remixedFrom = columns.remixedFrom
    revision = columns.revision
    strength = columns.strength
    baseSpiritsFacet = columns.baseSpiritsFacet
    ingredientsFacet = columns.ingredientsFacet
    payload = columns.payload
    updatedAt = now
  }

  /// The stored recipe.
  public func recipe() throws -> Recipe {
    try JSONDecoder().decode(Recipe.self, from: payload)
  }
}

/// The stored columns of a recipe row, shared by `RecipeRecord` and `UserRecipeRecord`.
struct RecipeColumns {
  var name: String
  var source: String
  var ibaCategory: String?
  var remixedFrom: String?
  var revision: Int
  var strength: String
  var baseSpiritsFacet: String
  var ingredientsFacet: String
  var payload: Data

  init(_ recipe: Recipe) throws {
    name = recipe.name
    source = recipe.source.rawValue
    ibaCategory = recipe.ibaCategory?.rawValue
    remixedFrom = recipe.remixedFrom
    revision = recipe.revision
    strength = recipe.tags.strength.rawValue
    baseSpiritsFacet = Self.facet(recipe.tags.baseSpirits.map(\.rawValue))
    ingredientsFacet = Self.facet(recipe.mixIngredients.map { $0.name.lowercased() })
    payload = try Self.encoder.encode(recipe)
  }

  private static func facet(_ values: [String]) -> String {
    values.isEmpty ? "" : "|" + values.joined(separator: "|") + "|"
  }

  private static var encoder: JSONEncoder {
    let e = JSONEncoder()
    e.outputFormatting = .sortedKeys
    return e
  }
}
