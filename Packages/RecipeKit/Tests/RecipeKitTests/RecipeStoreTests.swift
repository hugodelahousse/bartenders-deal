import CoreData
import Foundation
import SwiftData
import Testing

@testable import RecipeKit

/// The two-store layout (#108): seeds local, user data in a store that syncs with CloudKit.
@Suite("Recipe store: seed and synced user stores")
@MainActor
struct RecipeStoreTests {
  let directory = FileManager.default.temporaryDirectory
    .appending(path: "RecipeStoreTests-\(UUID().uuidString)")

  /// Recipes across every bundled seed (IBA, common cocktails, …).
  var seedCount: Int {
    get throws {
      try BundledSeed.allCases.map { try SeedCatalog.bundled($0).recipes.count }.reduce(0, +)
    }
  }

  /// CloudKit refuses a store whose model has unique constraints, required attributes without a
  /// default, required or inverse-less relationships, or `deny` delete rules. This is the model
  /// Core Data hands to CloudKit for the user store.
  @Test func userStoreModelIsCloudKitCompatible() throws {
    let model = try #require(
      NSManagedObjectModel.makeManagedObjectModel(for: RecipeStore.userModels))
    #expect(
      Set(model.entities.compactMap(\.name)) == [
        "UserRecipeRecord", "RecipeNoteRecord", "BookEntryRecord", "BarRecord",
      ])
    var problems: [String] = []
    for entity in model.entities {
      let name = entity.name ?? "?"
      if !entity.uniquenessConstraints.isEmpty { problems.append("\(name): unique constraint") }
      for attribute in entity.attributesByName.values
      where !attribute.isOptional && attribute.defaultValue == nil {
        problems.append("\(name).\(attribute.name): required without a default")
      }
      for relationship in entity.relationshipsByName.values {
        if !relationship.isOptional { problems.append("\(name).\(relationship.name): required") }
        if relationship.inverseRelationship == nil {
          problems.append("\(name).\(relationship.name): no inverse")
        }
        if relationship.deleteRule == .denyDeleteRule {
          problems.append("\(name).\(relationship.name): deny rule")
        }
      }
    }
    #expect(problems == [])
  }

  @Test func seedNeverLandsInTheUserStore() throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    do {
      let context = ModelContext(try RecipeStore.makeContainer(directory: directory))
      try SeedImporter.importBundledSeed(into: context)
      var mine = Recipe.newUserRecipe()
      mine.name = "Mine"
      try UserRecipes.save(mine, in: context)
      try RecipeNotes.add("Note", to: "iba.negroni", in: context)
      #expect(try StoredRecipes.all(in: context).count == (try seedCount) + 1)
    }
    // Open each file on its own: the user store holds only the user's data.
    let user = try ModelContainer(
      for: Schema(RecipeStore.userModels),
      configurations: ModelConfiguration(
        schema: Schema(RecipeStore.userModels),
        url: RecipeStore.userStoreURL(in: directory)))
    let recipes = try ModelContext(user).fetch(FetchDescriptor<UserRecipeRecord>())
    #expect(recipes.map(\.name) == ["Mine"])
    #expect(try ModelContext(user).fetchCount(FetchDescriptor<RecipeNoteRecord>()) == 1)
    let seed = try ModelContainer(
      for: Schema(RecipeStore.seedModels),
      configurations: ModelConfiguration(
        schema: Schema(RecipeStore.seedModels),
        url: RecipeStore.seedStoreURL(in: directory)))
    let seeded = try ModelContext(seed).fetch(FetchDescriptor<RecipeRecord>())
    // Every bundled seed (IBA and common cocktails) is in the local seed store, nothing else.
    #expect(seeded.count == (try seedCount))
    #expect(seeded.allSatisfy { !UserRecipes.isUserRecipe($0.id) })
    #expect(
      Set(seeded.map(\.source))
        == Set(
          BundledSeed.allCases.flatMap { seed in
            ((try? SeedCatalog.bundled(seed).recipes) ?? []).map(\.source.rawValue)
          }))
  }

  // MARK: Migration from the pre-#108 store

  /// A copy of `Fixtures/LegacyStoreV1`: a `default.store` written by the app before #108 (IBA
  /// seed, a remix at revision 2, an original recipe, an imported one, three notes, one edited) and
  /// the book it kept in `UserDefaults`.
  func legacyFixture() throws -> (store: URL, book: Data) {
    let fixture = try #require(
      Bundle.module.url(forResource: "LegacyStoreV1", withExtension: nil, subdirectory: "Fixtures"))
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let store = RecipeStore.legacyStoreURL(in: directory)
    try FileManager.default.copyItem(at: fixture.appending(path: "default.store"), to: store)
    let book = try Data(contentsOf: fixture.appending(path: "recipeBook.entries.json"))
    return (store, book)
  }

  @Test func migrationKeepsRecipesNotesAndBook() throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let (legacyURL, bookJSON) = try legacyFixture()
    let legacyBytes = try Data(contentsOf: legacyURL)
    let suite = "RecipeStoreTests.\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(bookJSON, forKey: RecipeBook.legacyStorageKey)

    let container = try RecipeStore.makeContainer(directory: directory)
    let context = ModelContext(container)
    try SeedImporter.importBundledSeed(into: context)
    let result = try LegacyStoreMigration.migrate(
      legacyStore: legacyURL, bookDefaults: defaults, into: context)
    #expect(
      result
        == .init(recipes: 3, notes: 3, bookEntries: 3, foundLegacyStore: true))

    // Recipes: the user's three, nothing seeded, revisions and payloads intact.
    let mine = try StoredRecipes.all(in: context).filter(\.isUserRecipe)
    #expect(mine.map(\.name) == ["Garden Collins", "Mezcal Negroni", "Steven's Sour"])
    let remix = try #require(mine.first { $0.name == "Mezcal Negroni" })
    #expect(remix.revision == 2)
    #expect(remix.remixedFrom == "iba.negroni")
    #expect(remix.ingredients.first?.name == "Mezcal")
    let imported = try #require(mine.first { $0.name == "Steven's Sour" })
    #expect(imported.importedFrom?.sharedBy == "Steven")
    let rows = try context.fetch(FetchDescriptor<UserRecipeRecord>())
    #expect(rows.allSatisfy { UserRecipes.isUserRecipe($0.id) })
    #expect(try context.fetchCount(FetchDescriptor<RecipeRecord>()) == (try seedCount))
    #expect(try UserRecipes.remixes(of: "iba.negroni", in: context).map(\.id) == [remix.id])

    // Notes: on seeded and user recipes, edits kept.
    let negroniNotes = try RecipeNotes.notes(for: "iba.negroni", in: context)
    #expect(negroniNotes.map(\.text) == ["Stir 30 seconds", "A bit more orange"])
    #expect(negroniNotes.first?.isEdited == true)
    #expect(
      try RecipeNotes.notes(for: remix.id, in: context).map(\.text) == [
        "Smokier with Del Maguey"
      ])

    // Book: same order and dates.
    let old = try JSONDecoder().decode([RecipeBook.Entry].self, from: bookJSON)
    let book = RecipeBook(
      knownRecipeIDs: Set(try StoredRecipes.all(in: context).map(\.id)), context: context)
    #expect(book.entries == old)

    // Editing still works on migrated rows.
    var edited = remix
    edited.name = "Smoky Negroni"
    #expect(try UserRecipes.save(edited, in: context).revision == 3)

    // Running again (a crash before the app recorded it ran) adds nothing.
    let again = try LegacyStoreMigration.migrate(
      legacyStore: legacyURL, bookDefaults: defaults, into: context)
    #expect(again == .init(recipes: 0, notes: 0, bookEntries: 0, foundLegacyStore: true))
    #expect(try context.fetchCount(FetchDescriptor<UserRecipeRecord>()) == 3)
    #expect(try context.fetchCount(FetchDescriptor<RecipeNoteRecord>()) == 3)
    #expect(try context.fetchCount(FetchDescriptor<BookEntryRecord>()) == 3)

    // The old store and the old book are left as they were (a downgrade still finds them).
    #expect(try Data(contentsOf: legacyURL) == legacyBytes)
    #expect(defaults.data(forKey: RecipeBook.legacyStorageKey) == bookJSON)
  }

  @Test func migrationWithNothingToMigrate() throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let context = ModelContext(try RecipeStore.makeContainer(directory: directory))
    let result = try LegacyStoreMigration.migrate(
      legacyStore: RecipeStore.legacyStoreURL(in: directory), bookDefaults: nil, into: context)
    #expect(result == .init())
    #expect(try context.fetchCount(FetchDescriptor<UserRecipeRecord>()) == 0)
  }

  // MARK: Bars

  @Test func barsUpsertWithoutDeletingOthers() throws {
    let container = try RecipeStore.makeContainer(inMemory: true)
    let context = ModelContext(container)
    let home = BarRecords.StoredBar(id: UUID(), name: "Home", emoji: "🏠", ingredients: ["gin"])
    let work = BarRecords.StoredBar(id: UUID(), name: "Work", emoji: nil, ingredients: [])
    try BarRecords.save([home, work], in: context)
    // A bar from another device this one hasn't read yet.
    let remote = BarRecords.StoredBar(id: UUID(), name: "Steven's", emoji: nil, ingredients: [])
    try BarRecords.save([home, work, remote], in: ModelContext(container))
    var renamed = home
    renamed.name = "Flat"
    renamed.ingredients = ["rum", "gin"]
    try BarRecords.save([renamed, work], in: context)
    #expect(try BarRecords.all(in: context).map(\.name) == ["Flat", "Work", "Steven's"])
    #expect(try BarRecords.all(in: context).first?.ingredients == ["gin", "rum"])
    try BarRecords.delete(work.id, in: context)
    #expect(try BarRecords.all(in: context).map(\.name) == ["Flat", "Steven's"])
  }
}
