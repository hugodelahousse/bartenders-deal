import Foundation
import SwiftData
import Testing

@testable import RecipeKit

@Suite("Seed import into SwiftData")
@MainActor
struct SeedImporterTests {
  let container: ModelContainer
  let context: ModelContext

  init() throws {
    container = try RecipeStore.makeContainer(inMemory: true)
    context = ModelContext(container)
  }

  func count() throws -> Int { try context.fetchCount(FetchDescriptor<RecipeRecord>()) }

  /// Recipes across every bundled seed (IBA + common cocktails).
  var seedCount: Int {
    get throws {
      try BundledSeed.allCases.map { try SeedCatalog.bundled($0).recipes.count }.reduce(0, +)
    }
  }

  @Test func firstImportInsertsEverySeed() throws {
    let result = try SeedImporter.importBundledSeed(into: context)
    #expect(try seedCount > 102)
    #expect(result.inserted == (try seedCount))
    #expect(result.updated == 0)
    #expect(try count() == (try seedCount))
    let classic = RecipeSource.classic.rawValue
    #expect(
      try context.fetchCount(
        FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.source == classic }))
        == (try seedCount) - 102)
  }

  @Test func reimportIsIdempotent() throws {
    try SeedImporter.importBundledSeed(into: context)
    let again = try SeedImporter.importBundledSeed(into: context)
    #expect(
      again
        == SeedImporter.Result(inserted: 0, updated: 0, unchanged: try seedCount, orphaned: []))
    #expect(try count() == (try seedCount))
  }

  @Test(arguments: BundledSeed.allCases)
  func storedRecipeMatchesSeed(_ bundled: BundledSeed) throws {
    let seed = try SeedCatalog.bundled(bundled)
    try SeedImporter.importSeed(seed, into: context)
    let records = try context.fetch(FetchDescriptor<RecipeRecord>(sortBy: [SortDescriptor(\.name)]))
    let stored = try Dictionary(uniqueKeysWithValues: records.map { ($0.id, try $0.recipe()) })
    for recipe in seed.recipes {
      #expect(stored[recipe.id] == recipe)
    }
  }

  @Test func classicRevisionBumpUpdatesOnlyThatRecipe() throws {
    try SeedImporter.importBundledSeed(into: context)
    var common = try SeedCatalog.bundled(.common)
    let index = try #require(common.recipes.firstIndex { $0.id == "common.gin-and-tonic" })
    common.recipes[index].summary = "Edited"
    common.recipes[index].revision += 1

    let result = try SeedImporter.importSeed(common, into: context)
    #expect(result.updated == 1)
    #expect(result.unchanged == common.recipes.count - 1)
    #expect(result.orphaned.isEmpty)
    let id = "common.gin-and-tonic"
    let record = try #require(
      try context.fetch(FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.id == id })).first)
    #expect(try record.recipe().summary == "Edited")
  }

  /// Each seed only reports its own source's recipes as orphaned: importing the common seed
  /// doesn't flag the IBA drinks, and retiring a classic leaves it stored.
  @Test func orphansAreScopedToTheirSeed() throws {
    try SeedImporter.importBundledSeed(into: context)
    var common = try SeedCatalog.bundled(.common)
    common.recipes.removeAll { $0.id == "common.michelada" }
    let result = try SeedImporter.importSeed(common, into: context)
    #expect(result.orphaned == ["common.michelada"])
    #expect(try count() == (try seedCount))
  }

  @Test func newerRevisionUpdatesOlderDoesNot() throws {
    var seed = try SeedCatalog.bundled()
    try SeedImporter.importSeed(seed, into: context)

    let index = try #require(seed.recipes.firstIndex { $0.id == "iba.daiquiri" })
    seed.recipes[index].summary = "Edited"
    let sameRevision = try SeedImporter.importSeed(seed, into: context)
    #expect(sameRevision.updated == 0)

    seed.recipes[index].revision += 1
    let bumped = try SeedImporter.importSeed(seed, into: context)
    #expect(bumped.updated == 1)
    #expect(bumped.unchanged == 101)

    let id = "iba.daiquiri"
    let record = try #require(
      try context.fetch(FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.id == id })).first)
    #expect(try record.recipe().summary == "Edited")
    #expect(record.revision == seed.recipes[index].revision)
  }

  @Test func unchangedSeedIsSkippedUntilTheStoreLosesIt() throws {
    let defaults = try #require(UserDefaults(suiteName: "SeedImporterTests.\(UUID())"))
    let first = try SeedImporter.importBundledSeedIfChanged(into: context, defaults: defaults)
    #expect(first?.inserted == (try seedCount))
    // Same seed files, same stored rows: skipped.
    #expect(try SeedImporter.importBundledSeedIfChanged(into: context, defaults: defaults) == nil)

    // A store that lost seed rows (deleted or recreated) imports again.
    let negroni: RecipeID = "iba.negroni"
    try context.delete(model: RecipeRecord.self, where: #Predicate { $0.id == negroni })
    try context.save()
    let again = try SeedImporter.importBundledSeedIfChanged(into: context, defaults: defaults)
    #expect(again?.inserted == 1)
    #expect(try count() == (try seedCount))

    // So does a different seed (or import version).
    defaults.set("other:\(try count())", forKey: SeedImporter.importedSeedKey)
    #expect(try SeedImporter.importBundledSeedIfChanged(into: context, defaults: defaults) != nil)
  }

  @Test func retiredSeedRecipesAreReportedNotDeleted() throws {
    var seed = try SeedCatalog.bundled()
    try SeedImporter.importSeed(seed, into: context)
    seed.recipes.removeAll { $0.id == "iba.kir" }
    let result = try SeedImporter.importSeed(seed, into: context)
    #expect(result.orphaned == ["iba.kir"])
    #expect(try count() == 102)
  }

  @Test func userRecipesAreUntouched() throws {
    let seed = try SeedCatalog.bundled()
    try SeedImporter.importSeed(seed, into: context)

    var remix = try #require(seed.recipes.first { $0.id == "iba.negroni" })
    remix.id = "user.\(UUID().uuidString.lowercased())"
    remix.name = "Mezcal Negroni"
    remix.source = .user
    remix.ibaCategory = nil
    remix.remixedFrom = "iba.negroni"
    remix.ingredients[0].name = "Mezcal"
    context.insert(try UserRecipeRecord(remix))
    try context.save()

    let result = try SeedImporter.importSeed(seed, into: context)
    #expect(result.orphaned.isEmpty)
    #expect(try count() == 102)

    let parent = "iba.negroni"
    let remixes = try context.fetch(
      FetchDescriptor<UserRecipeRecord>(predicate: #Predicate { $0.remixedFrom == parent }))
    #expect(remixes.map(\.name) == ["Mezcal Negroni"])
  }

  @Test func queryableColumns() throws {
    try SeedImporter.importBundledSeed(into: context)
    let gin = RecipeRecord.facetToken(BaseSpirit.gin.rawValue)
    let ginDrinks = try context.fetch(
      FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.baseSpiritsFacet.contains(gin) }))
    #expect(ginDrinks.contains { $0.name == "Negroni" })
    #expect(!ginDrinks.contains { $0.name == "Daiquiri" })

    let newEra = IBACategory.newEra.rawValue
    #expect(
      try context.fetchCount(
        FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.ibaCategory == newEra })) == 34)

    let campari = RecipeRecord.facetToken("campari")
    let withCampari = try context.fetch(
      FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.ingredientsFacet.contains(campari) })
    )
    #expect(
      Set(withCampari.map(\.name)).isSuperset(of: [
        "Negroni", "Americano", "Boulevardier", "Jungle Bird",
      ]))
  }
}
