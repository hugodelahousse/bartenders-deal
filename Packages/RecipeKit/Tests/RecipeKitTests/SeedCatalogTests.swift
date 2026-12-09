import Foundation
import Testing

@testable import RecipeKit

/// Checks every bundled seed file must pass: IBA and common cocktails alike.
@Suite("Bundled seeds")
struct SeedCatalogTests {
  static func load(_ seed: BundledSeed) throws -> SeedCatalog { try SeedCatalog.bundled(seed) }

  @Test(arguments: BundledSeed.allCases)
  func parses(_ seed: BundledSeed) throws {
    let catalog = try Self.load(seed)
    #expect(catalog.schemaVersion == SeedCatalog.supportedSchemaVersion)
    #expect(catalog.attribution.retrieved.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil)
    #expect(!catalog.recipes.isEmpty)
  }

  @Test(arguments: BundledSeed.allCases)
  func noDuplicates(_ seed: BundledSeed) throws {
    let catalog = try Self.load(seed)
    let ids = catalog.recipes.map(\.id)
    #expect(Set(ids).count == ids.count)
    let names = catalog.recipes.map { Self.comparableName($0.name) }
    #expect(Set(names).count == names.count)
  }

  @Test(arguments: BundledSeed.allCases)
  func idsAreStableSlugsWithOneSource(_ seed: BundledSeed) throws {
    let catalog = try Self.load(seed)
    let (prefix, source): (String, RecipeSource) =
      switch seed {
      case .iba: ("iba", .iba)
      case .common: ("common", .classic)
      }
    for recipe in catalog.recipes {
      let slug = recipe.id.dropFirst(prefix.count + 1)
      #expect(recipe.id.hasPrefix("\(prefix)."), "\(recipe.id)")
      #expect(slug.wholeMatch(of: /[a-z0-9]+(-[a-z0-9]+)*/) != nil, "\(recipe.id)")
      #expect(recipe.source == source, "\(recipe.id)")
      #expect(recipe.revision >= 1)
      #expect(recipe.remixedFrom == nil)
    }
  }

  @Test(arguments: BundledSeed.allCases)
  func everyRecipeIsComplete(_ seed: BundledSeed) throws {
    for r in try Self.load(seed).recipes {
      #expect(!r.name.isEmpty)
      #expect(!r.summary.isEmpty, "\(r.id)")
      #expect(!r.steps.isEmpty, "\(r.id)")
      #expect(r.steps.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty }, "\(r.id)")
      #expect(r.mixIngredients.count >= 2, "\(r.id)")
      #expect(!r.tags.flavors.isEmpty, "\(r.id)")
      // Beer isn't a base spirit, so the Michelada is the one drink without one.
      #expect(!r.tags.baseSpirits.isEmpty || r.id == "common.michelada", "\(r.id)")
    }
  }

  @Test(arguments: BundledSeed.allCases)
  func unitsAndAmountsAreValid(_ seed: BundledSeed) throws {
    for r in try Self.load(seed).recipes {
      for i in r.ingredients {
        #expect(!i.name.isEmpty, "\(r.id)")
        switch i.amount {
        case .measured(let m):
          #expect(m.value > 0, "\(r.id) \(i.name)")
          if let upTo = m.upTo { #expect(upTo > m.value, "\(r.id) \(i.name)") }
          // Specs are metric; volumes are written in ml or bar measures, never oz.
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

  @Test(arguments: BundledSeed.allCases)
  func everyMixIngredientHasAValidStepTag(_ seed: BundledSeed) throws {
    for recipe in try Self.load(seed).recipes {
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

  @Test(arguments: BundledSeed.allCases)
  func roundTripsThroughJSON(_ seed: BundledSeed) throws {
    let catalog = try Self.load(seed)
    let data = try JSONEncoder().encode(catalog)
    let again = try SeedCatalog.decode(data)
    #expect(again.recipes == catalog.recipes)
  }

  // MARK: Across seeds

  @Test func idsAreUniqueAcrossSeeds() throws {
    let ids = try BundledSeed.allCases.flatMap { try Self.load($0).recipes.map(\.id) }
    #expect(Set(ids).count == ids.count)
  }

  /// A classic must not be an IBA drink under another spelling ("Naked & Famous" is the IBA
  /// "Naked and Famous").
  @Test func classicsDontDuplicateIBADrinks() throws {
    let iba = Set(try Self.load(.iba).recipes.map { Self.comparableName($0.name) })
    for recipe in try Self.load(.common).recipes {
      #expect(!iba.contains(Self.comparableName(recipe.name)), "\(recipe.id) is already IBA")
    }
  }

  /// Lowercased, diacritics folded, "&" read as "and", punctuation and spaces dropped.
  static func comparableName(_ name: String) -> String {
    name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
      .replacing("&", with: "and")
      .filter { $0.isLetter || $0.isNumber }
  }

  @Test func comparableNames() {
    #expect(Self.comparableName("Naked & Famous") == Self.comparableName("Naked and Famous"))
    #expect(Self.comparableName("Dark 'N' Stormy") == Self.comparableName("Dark N Stormy"))
    #expect(Self.comparableName("Piña Colada") == "pinacolada")
  }

  @Test func rejectsNewerSchema() {
    let json =
      #"{"schemaVersion": 99, "seedVersion": 1, "attribution": {"name": "x", "url": "https://x.y", "retrieved": "2026-01-01", "notes": ""}, "recipes": []}"#
    #expect(throws: SeedError.unsupportedSchemaVersion(99)) {
      try SeedCatalog.decode(Data(json.utf8))
    }
  }
}

@Suite("IBA seed")
struct IBASeedTests {
  let catalog: SeedCatalog

  init() throws {
    catalog = try SeedCatalog.bundled(.iba)
  }

  @Test func attribution() {
    #expect(catalog.attribution.url.host() == "iba-world.com")
  }

  /// The IBA list as published on iba-world.com, read 2026-12-08: 34 drinks per category.
  @Test func containsTheFullIBAList() {
    #expect(catalog.recipes.count == 102)
    for category in IBACategory.allCases {
      #expect(catalog.recipes.filter { $0.ibaCategory == category }.count == 34, "\(category)")
    }
  }

  @Test func everyRecipeLinksToItsIBAPage() {
    for recipe in catalog.recipes {
      #expect(recipe.sourceURL?.host() == "iba-world.com", "\(recipe.id)")
    }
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
}

@Suite("Common cocktails seed")
struct CommonSeedTests {
  let catalog: SeedCatalog

  init() throws {
    catalog = try SeedCatalog.bundled(.common)
  }

  /// A curated list (#104): everyday drinks that aren't on the IBA list.
  @Test func isACuratedList() {
    #expect((40...60).contains(catalog.recipes.count))
  }

  @Test func classicsHaveNoIBAMetadata() {
    for recipe in catalog.recipes {
      #expect(recipe.ibaCategory == nil, "\(recipe.id)")
      #expect(recipe.sourceURL == nil, "\(recipe.id)")
    }
  }

  @Test func spotCheckGinAndTonic() throws {
    let gt = try #require(catalog.recipes.first { $0.id == "common.gin-and-tonic" })
    #expect(gt.name == "Gin & Tonic")
    #expect(gt.source == .classic)
    #expect(gt.mixIngredients.map(\.name) == ["Gin", "Tonic water"])
    #expect(gt.technique == .build)
    #expect(gt.glass == .highball)
    #expect(gt.ice == .cubes)
    #expect(gt.tags.baseSpirits == [.gin])
  }
}
