import Foundation
import Testing

@testable import RecipeKit

@Suite("IBA seed catalog")
struct SeedCatalogTests {
  let catalog: SeedCatalog

  init() throws {
    catalog = try SeedCatalog.bundled()
  }

  @Test func parsesEveryRecipe() {
    #expect(catalog.schemaVersion == SeedCatalog.supportedSchemaVersion)
    #expect(catalog.attribution.url.host() == "iba-world.com")
    #expect(catalog.attribution.retrieved.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil)
  }

  /// The IBA list as published on iba-world.com, read 2026-12-08: 34 drinks per category.
  @Test func containsTheFullIBAList() {
    #expect(catalog.recipes.count == 102)
    for category in IBACategory.allCases {
      #expect(catalog.recipes.filter { $0.ibaCategory == category }.count == 34, "\(category)")
    }
    #expect(catalog.recipes.allSatisfy { $0.source == .iba })
  }

  @Test func noDuplicates() {
    let ids = catalog.recipes.map(\.id)
    #expect(Set(ids).count == ids.count)
    let names = catalog.recipes.map { $0.name.lowercased() }
    #expect(Set(names).count == names.count)
  }

  @Test func idsAreStableSlugs() {
    for recipe in catalog.recipes {
      #expect(recipe.id.wholeMatch(of: /iba\.[a-z0-9]+(-[a-z0-9]+)*/) != nil, "\(recipe.id)")
      #expect(recipe.revision >= 1)
      #expect(recipe.remixedFrom == nil)
      #expect(recipe.sourceURL?.host() == "iba-world.com", "\(recipe.id)")
    }
  }

  @Test func everyRecipeIsComplete() {
    for r in catalog.recipes {
      #expect(!r.name.isEmpty)
      #expect(!r.summary.isEmpty, "\(r.id)")
      #expect(!r.steps.isEmpty, "\(r.id)")
      #expect(r.steps.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty }, "\(r.id)")
      #expect(r.mixIngredients.count >= 2, "\(r.id)")
      #expect(!r.tags.flavors.isEmpty, "\(r.id)")
      #expect(!r.tags.baseSpirits.isEmpty, "\(r.id)")
    }
  }

  @Test func unitsAndAmountsAreValid() {
    for r in catalog.recipes {
      for i in r.ingredients {
        #expect(!i.name.isEmpty, "\(r.id)")
        switch i.amount {
        case .measured(let m):
          #expect(m.value > 0, "\(r.id) \(i.name)")
          if let upTo = m.upTo { #expect(upTo > m.value, "\(r.id) \(i.name)") }
          // IBA specs are metric; volumes are written in ml or bar measures, never oz.
          #expect(m.unit != .oz, "\(r.id) \(i.name)")
          if m.unit == .ml { #expect(m.value <= 200, "\(r.id) \(i.name)") }
        case .approximate(let approx, let unit):
          if approx == .few { #expect(unit != nil, "\(r.id) \(i.name): 'few' needs a unit") }
        case nil:
          // Only garnishes may omit an amount.
          #expect(i.isGarnish, "\(r.id) \(i.name) has no amount")
        }
      }
    }
  }

  @Test func everyMixIngredientHasAValidStepTag() {
    for recipe in catalog.recipes {
      var tagged: Set<Int> = []
      for step in recipe.steps {
        let segments = recipe.stepSegments(step)
        let reconstructed = segments.map { segment in
          switch segment {
          case .text(let text): return text
          case .ingredient(let index, let text):
            #expect(recipe.ingredients.indices.contains(index), "\(recipe.id): \(step)")
            tagged.insert(index)
            return "{\(index):\(text)}"
          }
        }.joined()
        #expect(reconstructed == step, "\(recipe.id): malformed markup in \(step)")
      }
      for (index, ingredient) in recipe.ingredients.enumerated()
      where !ingredient.isGarnish && !ingredient.isOptional {
        #expect(tagged.contains(index), "\(recipe.id): \(ingredient.name)")
      }
    }
  }

  @Test func roundTripsThroughJSON() throws {
    let data = try JSONEncoder().encode(catalog)
    let again = try SeedCatalog.decode(data)
    #expect(again.recipes == catalog.recipes)
  }

  @Test func spotCheckNegroni() throws {
    let negroni = try #require(catalog.recipes.first { $0.id == "iba.negroni" })
    #expect(negroni.ibaCategory == .unforgettables)
    #expect(negroni.mixIngredients.map(\.name) == ["Gin", "Campari", "Sweet vermouth"])
    #expect(negroni.mixIngredients.allSatisfy { $0.amount == .ml(30) })
    #expect(negroni.glass == .rocks)
    #expect(negroni.ice == .cubes)
    #expect(negroni.garnishes.map(\.name) == ["Orange slice"])
  }

  @Test func rejectsNewerSchema() {
    let json =
      #"{"schemaVersion": 99, "seedVersion": 1, "attribution": {"name": "x", "url": "https://x.y", "retrieved": "2026-01-01", "notes": ""}, "recipes": []}"#
    #expect(throws: SeedError.unsupportedSchemaVersion(99)) {
      try SeedCatalog.decode(Data(json.utf8))
    }
  }
}
