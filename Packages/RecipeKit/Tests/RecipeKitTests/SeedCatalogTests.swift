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

  /// Taste is curated, not computed: every seed recipe says how it tastes.
  @Test(arguments: BundledSeed.allCases)
  func everyRecipeHasACuratedTaste(_ seed: BundledSeed) throws {
    let catalog = try Self.load(seed)
    let missing = catalog.recipes.filter { $0.taste?.isEmpty ?? true }
    #expect(missing.isEmpty, "No taste: \(missing.map(\.id))")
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

  /// A step that names one of the recipe's own ingredients ("Garnish with lime slice") must tag
  /// it, so the method can show it like every other ingredient. Only the full name counts
  /// (plural too); steps where the name means something else are listed with the reason.
  @Test(arguments: BundledSeed.allCases)
  func ingredientMentionsAreTagged(_ seed: BundledSeed) throws {
    let notIngredients: [String: Set<Int>] = [
      "iba.champagne-cocktail": [0],  // "Champagne glass"
      "iba.french-75": [1],  // "Champagne flute"
      "iba.irish-coffee": [0, 1],  // "Irish coffee glass"; "(or sugar syrup)"
      "iba.john-collins": [3],  // variation: "Old Tom gin"
      "iba.spritz": [3],  // variation: what can stand in for Aperol
      "iba.bellini": [3],  // variations
      "iba.pina-colada": [2],  // variation: fresh pineapple
      "common.hot-toddy": [0],  // hot water to warm the glass
    ]
    for recipe in try Self.load(seed).recipes {
      for (stepIndex, step) in recipe.steps.enumerated()
      where notIngredients[recipe.id]?.contains(stepIndex) != true {
        // Untagged text only: tags are replaced by a marker no name contains.
        let untagged = recipe.stepSegments(step).map { segment in
          if case .text(let text) = segment { text.lowercased() } else { "§" }
        }.joined()
        for ingredient in recipe.ingredients {
          let name = NSRegularExpression.escapedPattern(for: ingredient.name.lowercased())
          let mention = try Regex("\\b\(name)(?:s|es)?\\b")
          #expect(
            !untagged.contains(mention),
            "\(recipe.id) step \(stepIndex + 1) names \(ingredient.name) without a tag: \(step)")
        }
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

  /// An alias leads to one drink: it's never another drink's name or alias, nor a repeat of its own.
  @Test func aliasesDontCollide() throws {
    let recipes = try BundledSeed.allCases.flatMap { try Self.load($0).recipes }
    var owners: [String: RecipeID] = [:]
    for recipe in recipes { owners[Self.comparableName(recipe.name)] = recipe.id }
    for recipe in recipes {
      guard let aliases = recipe.aliases else { continue }
      #expect(!aliases.isEmpty, "\(recipe.id): leave the key out instead")
      for alias in aliases {
        #expect(alias == alias.trimmingCharacters(in: .whitespaces) && !alias.isEmpty)
        let key = Self.comparableName(alias)
        // Same letters as its own name ("Pornstar Martini"): a spelling search can't fold.
        if owners[key] == recipe.id, key == Self.comparableName(recipe.name) { continue }
        #expect(owners[key] == nil, "\(alias) (\(recipe.id)) is also \(owners[key] ?? "")")
        owners[key] = recipe.id
      }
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
    #expect((70...100).contains(catalog.recipes.count))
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
