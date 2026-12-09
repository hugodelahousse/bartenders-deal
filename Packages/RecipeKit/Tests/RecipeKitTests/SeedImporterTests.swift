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

    @Test func firstImportInsertsEverything() throws {
        let result = try SeedImporter.importBundledSeed(into: context)
        #expect(result.inserted == 102)
        #expect(result.updated == 0)
        #expect(try count() == 102)
    }

    @Test func reimportIsIdempotent() throws {
        try SeedImporter.importBundledSeed(into: context)
        let again = try SeedImporter.importBundledSeed(into: context)
        #expect(again == SeedImporter.Result(inserted: 0, updated: 0, unchanged: 102, orphaned: []))
        #expect(try count() == 102)
    }

    @Test func storedRecipeMatchesSeed() throws {
        let seed = try SeedCatalog.bundled()
        try SeedImporter.importSeed(seed, into: context)
        let records = try context.fetch(FetchDescriptor<RecipeRecord>(sortBy: [SortDescriptor(\.name)]))
        let stored = try Dictionary(uniqueKeysWithValues: records.map { ($0.id, try $0.recipe()) })
        for recipe in seed.recipes {
            #expect(stored[recipe.id] == recipe)
        }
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
        let record = try #require(try context.fetch(FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.id == id })).first)
        #expect(try record.recipe().summary == "Edited")
        #expect(record.revision == 2)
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
        context.insert(try RecipeRecord(remix))
        try context.save()

        let result = try SeedImporter.importSeed(seed, into: context)
        #expect(result.orphaned.isEmpty)
        #expect(try count() == 103)

        let parent = "iba.negroni"
        let remixes = try context.fetch(FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.remixedFrom == parent }))
        #expect(remixes.map(\.name) == ["Mezcal Negroni"])
    }

    @Test func queryableColumns() throws {
        try SeedImporter.importBundledSeed(into: context)
        let gin = RecipeRecord.facetToken(BaseSpirit.gin.rawValue)
        let ginDrinks = try context.fetch(FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.baseSpiritsFacet.contains(gin) }))
        #expect(ginDrinks.contains { $0.name == "Negroni" })
        #expect(!ginDrinks.contains { $0.name == "Daiquiri" })

        let newEra = IBACategory.newEra.rawValue
        #expect(try context.fetchCount(FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.ibaCategory == newEra })) == 34)

        let campari = RecipeRecord.facetToken("campari")
        let withCampari = try context.fetch(FetchDescriptor<RecipeRecord>(predicate: #Predicate { $0.ingredientsFacet.contains(campari) }))
        #expect(Set(withCampari.map(\.name)).isSuperset(of: ["Negroni", "Americano", "Boulevardier", "Jungle Bird"]))
    }
}
