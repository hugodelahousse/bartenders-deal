import Foundation
import SwiftData

/// The single local store every build before #108 used (`default.store`), frozen exactly as it
/// was so it can still be opened: `RecipeRecord` (seed and user recipes) and `RecipeNoteRecord`.
/// Don't change these classes; the store's model hashes must match them.
enum LegacySchemaV1: VersionedSchema {
  static let versionIdentifier = Schema.Version(1, 0, 0)
  static var models: [any PersistentModel.Type] { [RecipeRecord.self, RecipeNoteRecord.self] }

  @Model
  final class RecipeRecord {
    @Attribute(.unique) var id: String
    var name: String
    var source: String
    var ibaCategory: String?
    var remixedFrom: String?
    var revision: Int
    var strength: String
    var baseSpiritsFacet: String
    var ingredientsFacet: String
    var payload: Data
    var createdAt: Date
    var updatedAt: Date

    init(id: String) {
      self.id = id
      name = ""
      source = ""
      revision = 0
      strength = ""
      baseSpiritsFacet = ""
      ingredientsFacet = ""
      payload = Data()
      createdAt = .now
      updatedAt = .now
    }
  }

  @Model
  final class RecipeNoteRecord {
    @Attribute(.unique) var id: UUID
    var recipeID: String
    var text: String
    var createdAt: Date
    var updatedAt: Date

    init(id: UUID) {
      self.id = id
      recipeID = ""
      text = ""
      createdAt = .now
      updatedAt = .now
    }
  }
}

/// Copies the user's data from the pre-#108 local store into the (synced) user store: their own
/// recipes (byte for byte, revisions and dates kept), every note, and My book from `UserDefaults`.
/// Seeded recipes are not copied: the seed store imports them itself.
///
/// Safe by construction:
/// - The old store is never opened in place. A copy is opened in a temporary directory, so a
///   failed or partial run can't change it, and a downgrade still finds everything.
/// - Idempotent: rows are matched by ID (recipes, notes) or recipe ID (book), so running it twice,
///   or after a crash halfway, never duplicates anything.
public enum LegacyStoreMigration {
  public struct Result: Equatable, Sendable {
    public var recipes = 0
    public var notes = 0
    public var bookEntries = 0
    /// Whether there was an old store at all.
    public var foundLegacyStore = false
  }

  public static func migrate(
    legacyStore url: URL, bookDefaults: UserDefaults?, into context: ModelContext
  ) throws -> Result {
    var result = Result()
    if FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
      result.foundLegacyStore = true
      try copyRecipesAndNotes(from: url, into: context, result: &result)
    }
    if let bookDefaults { try copyBook(from: bookDefaults, into: context, result: &result) }
    if context.hasChanges { try context.save() }
    return result
  }

  private static func copyRecipesAndNotes(
    from url: URL, into context: ModelContext, result: inout Result
  ) throws {
    let fileManager = FileManager.default
    let scratch = fileManager.temporaryDirectory.appending(
      path: "LegacyStoreMigration-\(UUID().uuidString)")
    try fileManager.createDirectory(at: scratch, withIntermediateDirectories: true)
    defer { try? fileManager.removeItem(at: scratch) }
    let copy = scratch.appending(path: url.lastPathComponent)
    for suffix in ["", "-wal", "-shm"] {
      let source = URL(fileURLWithPath: url.path(percentEncoded: false) + suffix)
      guard fileManager.fileExists(atPath: source.path(percentEncoded: false)) else { continue }
      try fileManager.copyItem(
        at: source, to: URL(fileURLWithPath: copy.path(percentEncoded: false) + suffix))
    }

    let schema = Schema(versionedSchema: LegacySchemaV1.self)
    let container = try ModelContainer(
      for: schema, configurations: ModelConfiguration(schema: schema, url: copy))
    let legacy = ModelContext(container)

    let userPrefix = UserRecipes.idPrefix
    let userSource = RecipeSource.user.rawValue
    let recipes = try legacy.fetch(
      FetchDescriptor<LegacySchemaV1.RecipeRecord>(
        predicate: #Predicate { $0.source == userSource || $0.id.starts(with: userPrefix) }))
    let existingRecipes = Set(try context.fetch(FetchDescriptor<UserRecipeRecord>()).map(\.id))
    for old in recipes where !existingRecipes.contains(old.id) {
      context.insert(
        UserRecipeRecord(
          id: old.id, name: old.name, source: old.source, ibaCategory: old.ibaCategory,
          remixedFrom: old.remixedFrom, revision: old.revision, strength: old.strength,
          baseSpiritsFacet: old.baseSpiritsFacet, ingredientsFacet: old.ingredientsFacet,
          payload: old.payload, createdAt: old.createdAt, updatedAt: old.updatedAt))
      result.recipes += 1
    }

    let notes = try legacy.fetch(FetchDescriptor<LegacySchemaV1.RecipeNoteRecord>())
    let existingNotes = Set(try context.fetch(FetchDescriptor<RecipeNoteRecord>()).map(\.id))
    for old in notes where !existingNotes.contains(old.id) {
      context.insert(
        RecipeNoteRecord(
          id: old.id, recipeID: old.recipeID, text: old.text, createdAt: old.createdAt,
          updatedAt: old.updatedAt))
      result.notes += 1
    }
  }

  private static func copyBook(
    from defaults: UserDefaults, into context: ModelContext, result: inout Result
  ) throws {
    guard let data = defaults.data(forKey: RecipeBook.legacyStorageKey) else { return }
    let entries = try JSONDecoder().decode([RecipeBook.Entry].self, from: data)
    let existing = try context.fetch(BookEntries.ordered)
    var known = Set(existing.map(\.recipeID))
    var position = (existing.last?.position ?? -1) + 1
    for entry in entries where known.insert(entry.recipeID).inserted {
      context.insert(
        BookEntryRecord(recipeID: entry.recipeID, addedAt: entry.addedAt, position: position))
      position += 1
      result.bookEntries += 1
    }
  }
}
