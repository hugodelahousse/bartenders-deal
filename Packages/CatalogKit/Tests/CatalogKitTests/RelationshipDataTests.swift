import Foundation
import Testing

@testable import CatalogKit

/// Validates the bundled vocabulary (`ingredients.json`) and relationships
/// (`relationships.json`): every id resolves, scores sit in their fit's band, the graph has no
/// cycles where they'd be wrong, and every catalog item and seed ingredient is covered.
@Suite("Ingredient data")
struct RelationshipDataTests {
  let vocabulary: IngredientVocabulary
  let relationships: Relationships
  let catalog: Catalog

  init() throws {
    vocabulary = try .bundled()
    relationships = try .bundled()
    catalog = try .bundled()
  }

  var keys: Set<IngredientKey> { Set(vocabulary.ingredients.map(\.id)) }

  /// Keys the seeds use that honestly have no relationship, and why. Keep it short: anything
  /// else a recipe uses must derive, be derived, or stand in for something.
  static let standalone: [IngredientKey: String] = [
    "creme-de-menthe": "nothing else tastes like it",
    "pimms": "a branded gin cup with no stand-in",
    "tomato-juice": "nothing stands in for it",
    "cola": "nothing stands in for it",
    "eggs": "no egg-white alternative is in the vocabulary yet",
    "black-pepper": "a seasoning with no stand-in",
    "sparkling-wine":
      "already groups champagne, prosecco and cava; soda or still wine isn't the drink",
    "absinthe": "no pastis in the vocabulary yet; bitters aren't absinthe",
    "suze": "Campari for Suze makes a Negroni, not a White Negroni",
    "creme-de-violette": "nothing else is violet",
    "mint": "basil for mint makes a different drink",
    "basil": "mint for basil makes a different drink",
    "coffee": "coffee liqueur isn't coffee",
    "cranberry-juice": "nothing stands in for it",
    "lager": "the beer is the drink",
    "orange-marmalade": "the marmalade is the drink",
    "sugar-cane-juice": "rum isn't cane juice",
    "white-peach-puree": "peach liqueur makes a different Bellini",
    "sloe-gin": "nothing else tastes of sloes",
    "sour-apple-liqueur": "the green apple is the drink",
    "limoncello": "the limoncello is the drink",
    "irish-cream": "cream and whiskey aren't the liqueur",
    "butter": "nothing stands in for it",
  ]

  // MARK: Vocabulary

  @Test func keysAreSlugs() {
    for info in vocabulary.ingredients {
      #expect(info.id.rawValue.wholeMatch(of: /[a-z0-9]+(-[a-z0-9]+)*/) != nil, "\(info.id)")
      #expect(!info.name.isEmpty, "\(info.id)")
    }
  }

  @Test func namesAreNormalized() {
    for info in vocabulary.ingredients {
      for name in info.names {
        #expect(IngredientVocabulary.normalize(name) == name, "\(info.id): \(name)")
      }
    }
    for (name, keys) in vocabulary.file.alternatives {
      #expect(IngredientVocabulary.normalize(name) == name, "\(name)")
      #expect(keys.count >= 2, "\(name)")
      for key in keys { #expect(self.keys.contains(key), "\(name): \(key)") }
    }
  }

  /// The legacy picker keys (pre-#121 `StarterIngredientCatalog`) are still keys: stored bars
  /// keep their meaning.
  @Test func keepsEveryLegacyKey() {
    let legacy: [IngredientKey] = [
      "gin", "old-tom-gin", "vodka", "white-rum", "dark-rum", "bourbon", "rye", "cognac",
      "orange-liqueur", "sugar", "honey", "lemon", "lime", "orange", "orange-juice", "eggs",
      "angostura", "sparkling-wine", "water", "mint", "coffee", "absinthe", "vanilla-sugar",
    ]
    for key in legacy { #expect(keys.contains(key), "\(key)") }
  }

  @Test func onlyWaterIsAStaple() {
    #expect(vocabulary.ingredients.filter(\.staple).map(\.id) == ["water"])
  }

  /// Every catalog item is stocked by some key, and keys only point at real items.
  @Test func coversTheWholeCatalog() {
    let itemIDs = Set(catalog.items.map(\.id))
    for info in vocabulary.ingredients {
      for item in info.items { #expect(itemIDs.contains(item), "\(info.id): \(item)") }
    }
    for item in catalog.items {
      #expect(!vocabulary.keys(forItem: item.id).isEmpty, "No key stocks \(item.id)")
    }
  }

  /// Listed keys you'd buy have a catalog item (art, ingredient page). Generic keys don't.
  @Test func listedKeysHaveItems() {
    for info in vocabulary.ingredients where info.listed {
      #expect(!info.items.isEmpty, "\(info.id)")
    }
  }

  /// Every ingredient in the bundled seeds (garnishes included) is a known wording.
  @Test(arguments: SeedData.seeds)
  func knowsEverySeedIngredient(_ seed: String) throws {
    for recipe in try SeedData.recipes(seed) {
      for line in recipe.ingredients {
        #expect(vocabulary.knows(line.name), "\(recipe.id): \(line.name)")
      }
    }
  }

  // MARK: Relationships

  @Test func graphBuilds() throws {
    _ = try IngredientGraph(vocabulary: vocabulary, relationships: relationships)
  }

  @Test func everyIDResolves() {
    for d in relationships.derivations {
      for key in d.from + [d.yields] { #expect(keys.contains(key), "derivation: \(key)") }
    }
    for k in relationships.kinds {
      #expect(keys.contains(k.kind) && keys.contains(k.parent), "kind: \(k.kind) of \(k.parent)")
    }
    for s in relationships.substitutions {
      #expect(keys.contains(s.replacement) && keys.contains(s.target), "sub: \(s)")
    }
  }

  @Test func scoresSitInTheirBand() {
    for s in relationships.substitutions {
      let score = s.effectiveScore
      #expect(score >= Fit.minimumScore && score <= 1, "\(s.replacement) for \(s.target)")
      #expect(
        Fit(score: score) == s.fit, "\(s.replacement) for \(s.target): \(score) isn't \(s.fit)")
    }
    for d in relationships.derivations {
      #expect(Fit(score: d.effectiveScore) == d.fit, "\(d.yields)")
    }
    for fit in Fit.allCases {
      #expect(Fit(score: fit.defaultScore) == fit)
      #expect(fit.band.contains(fit.defaultScore))
    }
  }

  @Test func noSelfOrDuplicateEdges() {
    var pairs = Set<[IngredientKey]>()
    for s in relationships.substitutions.flatMap(\.directed) {
      #expect(s.replacement != s.target, "\(s.target) substitutes for itself")
      #expect(
        pairs.insert([s.replacement, s.target]).inserted,
        "\(s.replacement) for \(s.target) is listed twice (check symmetric edges)")
    }
    var kinds = Set<[IngredientKey]>()
    for k in relationships.kinds {
      #expect(k.kind != k.parent)
      #expect(kinds.insert([k.kind, k.parent]).inserted, "\(k.kind) of \(k.parent) twice")
      #expect(
        !pairs.contains([k.kind, k.parent]) && !pairs.contains([k.parent, k.kind]),
        "\(k.kind)/\(k.parent) is both a kind and a substitution")
    }
    var derivations = Set<[IngredientKey]>()
    for d in relationships.derivations {
      #expect(!d.from.contains(d.yields), "\(d.yields) derives from itself")
      #expect(Set(d.from).count == d.from.count, "\(d.yields): repeated input")
      #expect(derivations.insert(d.from.sorted() + [d.yields]).inserted, "\(d.yields) twice")
    }
  }

  // MARK: Honest substitutes
  // A substitute has to leave you with the same drink, a bit different. These block the swaps a
  // home bartender would call "that's a different drink".

  static let alcoholic: Set<IngredientShelf> = [.spirits, .liqueurs, .vermouthAndWine, .bitters]

  /// Non-alcoholic stand-ins for something alcoholic, and why each still makes the drink. Only
  /// small-dose modifiers belong here, never the base or the wine, and only as a last resort.
  static let softForHard: [[IngredientKey]: String] = [
    ["raspberry-syrup", "raspberry-liqueur"]:
      "a splash for fruit and sweetness; the base carries the booze",
    ["passion-fruit-syrup", "passion-fruit-liqueur"]:
      "a splash for fruit; the vodka carries the booze",
  ]

  var edges: [Substitution] { relationships.substitutions.flatMap(\.directed) }

  @Test func softDrinksDontStandInForAlcohol() {
    for s in edges
    where Self.alcoholic.contains(vocabulary.shelf(of: s.target))
      && !Self.alcoholic.contains(vocabulary.shelf(of: s.replacement))
    {
      let pair = [s.replacement, s.target]
      #expect(
        Self.softForHard[pair] != nil,
        "\(s.replacement) for \(s.target) drops the alcohol: allowlist it with a reason or drop it")
      #expect(s.fit == .lastResort, "\(s.replacement) for \(s.target) can only be a last resort")
    }
    for pair in Self.softForHard.keys {
      #expect(
        edges.contains { [$0.replacement, $0.target] == pair }, "stale allowlist entry: \(pair)")
    }
  }

  @Test func alcoholDoesntStandInForJuiceMixersOrDairy() {
    let body: Set<IngredientShelf> = [.juiceAndFresh, .mixers, .dairyAndEgg]
    for s in edges where Self.alcoholic.contains(vocabulary.shelf(of: s.replacement)) {
      #expect(
        !body.contains(vocabulary.shelf(of: s.target)),
        "\(s.replacement) for \(s.target): a spirit, wine or liqueur in place of a juice or mixer")
    }
  }

  @Test func wineAndMixersDontSwap() {
    // Soda for champagne loses the alcohol, the acidity and the wine; lager for ginger beer is a
    // shandy. Neither is the drink you asked for.
    for s in edges {
      let shelves = Set([vocabulary.shelf(of: s.replacement), vocabulary.shelf(of: s.target)])
      #expect(shelves != [.mixers, .vermouthAndWine], "\(s.replacement) for \(s.target)")
    }
  }

  @Test func sparklingWineHasNoStandInButWine() {
    for s in edges where s.target == "sparkling-wine" {
      #expect(vocabulary.shelf(of: s.replacement) == .vermouthAndWine, "\(s.replacement)")
    }
  }

  @Test func derivationsHaveNoCycles() {
    let cyclic = Relationships(
      derivations: [.init(from: ["lemon"], yields: "lime"), .init(from: ["lime"], yields: "lemon")])
    #expect(throws: IngredientGraph.BuildError.self) {
      try IngredientGraph(vocabulary: vocabulary, relationships: cyclic)
    }
  }

  @Test func kindsHaveNoCycles() {
    var parents: [IngredientKey: [IngredientKey]] = [:]
    for k in relationships.kinds { parents[k.kind, default: []].append(k.parent) }
    for start in parents.keys {
      var seen: Set<IngredientKey> = []
      var stack = parents[start] ?? []
      while let next = stack.popLast() {
        #expect(next != start, "\(start) is a kind of itself")
        if seen.insert(next).inserted { stack += parents[next] ?? [] }
      }
    }
  }

  /// A key the picker doesn't offer must be obtainable another way: derived from a listed key,
  /// or a generic satisfied by its kinds. Its purchase key is listed.
  @Test func unlistedKeysAreReachable() {
    let graph = IngredientGraph.bundled
    for info in vocabulary.ingredients where !info.listed {
      let purchase = graph.purchaseKey(for: info.id)
      #expect(vocabulary.isListed(purchase) && purchase != info.id, "\(info.id) → \(purchase)")
    }
  }

  /// Notes and how-tos fit on one line of a row: captions stay quiet.
  @Test func textIsShort() {
    for s in relationships.substitutions {
      #expect((s.note?.count ?? 0) <= 48, "\(s.replacement) for \(s.target): \(s.note ?? "")")
    }
    for d in relationships.derivations {
      #expect(!(d.how ?? "").isEmpty, "\(d.yields) needs a how-to")
      #expect((d.how?.count ?? 0) <= 44 && (d.note?.count ?? 0) <= 48, "\(d.yields)")
    }
  }

  /// Every key a seed recipe uses takes part in some relationship, unless it's listed in
  /// `standalone` with a reason (and then it really has none).
  @Test func coversEveryCommonIngredient() throws {
    var related = Set<IngredientKey>()
    for d in relationships.derivations { related.formUnion(d.from + [d.yields]) }
    for k in relationships.kinds { related.formUnion([k.kind, k.parent]) }
    for s in relationships.substitutions { related.formUnion([s.replacement, s.target]) }
    var used = Set<IngredientKey>()
    for recipe in try SeedData.library() {
      for line in recipe.ingredients { used.formUnion(vocabulary.keys(forIngredient: line.name)) }
    }
    for key in used.subtracting(vocabulary.ingredients.filter(\.staple).map(\.id)).sorted() {
      if Self.standalone[key] != nil {
        #expect(!related.contains(key), "\(key) has relationships now: drop it from standalone")
      } else {
        #expect(related.contains(key), "\(key) has no relationship")
      }
    }
  }

  @Test func roundTrips() throws {
    let data = try JSONEncoder().encode(relationships)
    let decoded = try Relationships.decode(data)
    #expect(decoded.substitutions == relationships.substitutions)
    #expect(decoded.derivations == relationships.derivations)
    #expect(decoded.kinds == relationships.kinds)
    let vocabularyData = try JSONEncoder().encode(vocabulary.file)
    #expect(try IngredientVocabulary.decode(vocabularyData).ingredients == vocabulary.ingredients)
  }

  @Test func rejectsUnsupportedSchemas() throws {
    let relationships = Data(
      #"{"schemaVersion": 99, "revision": 1, "derivations": [], "kinds": [], "substitutions": []}"#
        .utf8)
    #expect(throws: Relationships.LoadError.unsupportedSchema(99)) {
      try Relationships.decode(relationships)
    }
    let vocabulary = Data(#"{"schemaVersion": 99, "alternatives": {}, "ingredients": []}"#.utf8)
    #expect(throws: IngredientVocabulary.LoadError.unsupportedSchema(99)) {
      try IngredientVocabulary.decode(vocabulary)
    }
  }
}
