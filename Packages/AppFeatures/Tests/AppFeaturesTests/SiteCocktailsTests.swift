import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// The website's cocktail pages (#216) show the built-in recipes exactly as the app words them.
/// `web/share-worker/src/cocktails.json` is this suite's output: `scripts/site-cocktails` writes it,
/// and a plain test run fails when a seed, a measure or a taste changed and it wasn't rewritten.
@MainActor @Suite("Site cocktails")
struct SiteCocktailsTests {
  struct Cocktail: Encodable {
    struct Pour: Encodable {
      let name: String
      /// "45 ml", "2 dashes", "Top up". Missing when the recipe gives none.
      var amount: String?
      /// The same pour in ounces, when it reads differently.
      var oz: String?
      var note: String?
    }
    struct Related: Encodable {
      let slug: String
      /// How it differs, in the app's words: "lighter".
      var than: String?
    }

    let slug: String
    let id: String
    let name: String
    let aliases: [String]?
    let summary: String
    /// The International Bartenders Association's page for its official cocktails.
    let iba: String?
    let method: String
    let glass: String
    let ice: String
    let minutes: Int
    let spirits: [String]
    /// 0 to 3 on each of the six axes; zeros left out.
    let taste: [String: Int]
    /// The one or two words the app sums the taste up in.
    let words: [String]
    let ingredients: [Pour]
    let garnish: [Pour]
    let steps: [String]
    let related: [Related]
    /// Its defining bottles and their families, for the site's taste search.
    let bottles: [String]
    /// Its place among the app's "Popular drinks".
    let popular: Int?
    /// The same recipe in French, as the app shows it in French. Only for a recipe translated at
    /// its current revision (`recipes.fr.json`); the site's French pages show only these.
    var fr: Translated?
  }

  /// A recipe's text in another language: what the site's pages in that language show.
  struct Translated: Encodable {
    /// Its name in that language, only when people there call it something else.
    let name: String?
    let summary: String
    /// Names people use for it in that language.
    let aliases: [String]?
    let method: String
    let glass: String
    let ice: String
    let words: [String]
    /// Amounts in that language's unit and numbers: "4,5 cl" in French.
    let ingredients: [Cocktail.Pour]
    let garnish: [Cocktail.Pour]
    /// With each ingredient's measure, as the app's steps read: "Verser 3 cl de gin…".
    let steps: [String]
    let related: [Cocktail.Related]
  }

  static var root: URL {
    // …/Packages/AppFeatures/Tests/AppFeaturesTests/SiteCocktailsTests.swift, up to the repo.
    var url = URL(fileURLWithPath: #filePath)
    for _ in 1...5 { url.deleteLastPathComponent() }
    return url
  }

  static func slug(_ id: RecipeID) -> String { String(id.split(separator: ".").last ?? "") }

  static func pour(
    _ ingredient: RecipeIngredient, ml: RecipeQuantities, oz: RecipeQuantities,
    translations: RecipeTranslations = .english
  ) -> Cocktail.Pour {
    let metric = ml[ingredient], ounces = oz[ingredient]
    let english = translations.language == "en"
    let about = { (guide: String) in
      english
        ? "about \(guide)"
        : String(localized: "About \(guide)", bundle: .recipeWords).lowercasedFirst
    }
    let optional =
      english ? "optional" : String(localized: "Optional", bundle: .recipeWords).lowercasedFirst
    // A long mixer has a volume in ml and is a top-up in ounces: say how much either way.
    let inOunces = ounces.topUpGuide.map(about) ?? ounces.text
    let notes = [ingredient.shownNote(translations), ingredient.isOptional ? optional : nil]
      .compactMap { $0 }
    return Cocktail.Pour(
      name: ingredient.shownName(translations), amount: metric.text.isEmpty ? nil : metric.text,
      oz: inOunces == metric.text || inOunces.isEmpty ? nil : inOunces,
      note: notes.isEmpty ? nil : notes.joined(separator: ", "))
  }

  /// A drink like another, and how it differs.
  struct Similar {
    let id: RecipeID
    let difference: (axis: TasteAxis, direction: TasteDirection)?
  }

  static func cocktails() throws -> [Cocktail] {
    let french = RecipeTranslations.load(language: "fr")
    let recipes = try BundledSeed.allCases.flatMap { try SeedCatalog.bundled($0).recipes }
    let tastes = DrinkTaste.tastes(of: recipes)
    let kinship = DrinkKinship(recipes: recipes)
    return recipes.sorted { slug($0.id) < slug($1.id) }.map { recipe in
      let ml = RecipeQuantities(recipe, volumeUnit: .ml)
      let oz = RecipeQuantities(recipe, volumeUnit: .oz)
      // As the app answers "like a Negroni".
      let related = TasteQuery(anchor: recipe.id)
        .rank(tastes, kinship: kinship.kinships(to: recipe.id), limit: 6)
        .map { id in
          Similar(
            id: id, difference: tastes[recipe.id].flatMap { tastes[id]?.difference(from: $0) })
        }
      var taste: [String: Int] = [:]
      for profile in RecipeTaste.Profile.allCases {
        if let level = recipe.taste?[profile], level > 0 { taste[profile.rawValue] = level }
      }
      return Cocktail(
        slug: slug(recipe.id), id: recipe.id, name: recipe.name,
        aliases: recipe.aliases, summary: recipe.summary,
        iba: recipe.source == .iba ? recipe.sourceURL?.absoluteString : nil,
        method: RecipeFormatting.participle(recipe.technique),
        // "Wine" says enough beside a drawing, not under the heading "Glass".
        glass: recipe.glass == .wine ? "Wine glass" : RecipeFormatting.name(recipe.glass),
        ice: RecipeDetailText.ice(recipe.ice),
        minutes: Effort.minutes(recipe), spirits: recipe.tags.baseSpirits.map(\.rawValue),
        taste: taste, words: tastes[recipe.id]?.headline().map(\.title) ?? [],
        ingredients: recipe.mixIngredients.map { pour($0, ml: ml, oz: oz) },
        garnish: recipe.garnishes.map { pour($0, ml: ml, oz: oz) },
        steps: recipe.plainTextSteps,
        related: related.map {
          .init(slug: slug($0.id), than: $0.difference.map { $0.axis.comparison($0.direction) })
        },
        bottles: kinship.bottles(of: recipe.id),
        popular: Explore.starterIDs.firstIndex(of: recipe.id),
        fr: translated(recipe, into: french, tastes: tastes, related: related))
    }
  }

  /// `recipe` as the app shows it in `translations`' language, or `nil` when it isn't translated
  /// (at its current revision, summary and every step).
  static func translated(
    _ recipe: Recipe, into translations: RecipeTranslations, tastes: [RecipeID: Taste],
    related: [Similar]
  ) -> Translated? {
    guard let entry = translations.entry(for: recipe), entry.summary != nil,
      entry.steps?.count == recipe.steps.count
    else { return nil }
    return RecipeTranslations.$rendering.withValue(translations) {
      let ml = RecipeQuantities(recipe, volumeUnit: .ml)
      let oz = RecipeQuantities(recipe, volumeUnit: .oz)
      let pour = { pour($0, ml: ml, oz: oz, translations: translations) }
      return Translated(
        name: entry.name, summary: recipe.shownSummary(translations), aliases: entry.aliases,
        method: RecipeFormatting.participle(recipe.technique),
        glass: recipe.glass == .wine
          ? RecipeDetailText.glass(.wine) : RecipeFormatting.name(recipe.glass),
        ice: RecipeDetailText.ice(recipe.ice),
        words: tastes[recipe.id]?.headline().map(\.displayName) ?? [],
        ingredients: recipe.mixIngredients.map(pour), garnish: recipe.garnishes.map(pour),
        steps: StepText.parts(recipe, quantities: ml).map(StepText.plain),
        related: related.map {
          .init(
            slug: slug($0.id), than: $0.difference.map { $0.axis.displayComparison($0.direction) })
        })
    }
  }

  @Test(
    .enabled(if: SiteCocktailsTests.hasAppStrings, "needs the app's strings, which simless loads"))
  func theSiteHasTheAppsRecipes() throws {
    try check(Self.cocktails(), in: "web/share-worker/src/cocktails.json")
  }

  /// What the app's search answers. The site's (`public/search.js`) is a port of it, and its tests
  /// expect the same.
  @Test func theSiteKnowsTheAppsSearchResults() throws {
    let recipes = try BundledSeed.allCases.flatMap { try SeedCatalog.bundled($0).recipes }
      .sorted { Self.slug($0.id) < Self.slug($1.id) }
    let cases = Self.searches.map { text in
      let model = BrowseModel(recipes: recipes)
      model.tastes = DrinkTaste.tastes(of: recipes)
      model.query.text = text
      return SearchCase(
        text: text, taste: model.tasteQuery != nil,
        hits: model.results.map {
          .init(slug: Self.slug($0.id), name: model.shownName($0), note: model.tasteNotes[$0.id])
        })
    }
    try check(cases, in: "web/share-worker/test/search-cases.json")
  }

  struct SearchCase: Encodable {
    struct Hit: Encodable {
      let slug: String
      let name: String
      let note: String?
    }
    let text: String
    let taste: Bool
    let hits: [Hit]
  }

  static let searches = [
    // Names, other names and ingredients
    "negroni", "NEGRONI ", "pina colada", "Piña", "bees knees", "bee’s knees", "gin and tonic",
    "the last word", "aperol spritz", "rum and coke", "cosmo", "martini", "corpse", "g&t", "and",
    "&",
    "gin", "campari", "vodka", "vodka mule", "lime mint", "campari gin", "egg white", "cachaca",
    "sweet vermouth", "whiskey sour", "mai", "orange twist", "no. 2", "xyzzy", "le",
    // Tastes
    "bitter", "bitter and boozy", "fruity, less sweet", "sour and herbal", "tropical", "citrusy",
    "strong", "spirit-forward", "lighter", "something light and bitter", "less boozy fruity",
    // Like a drink
    "like a negroni", "Something like a Negroni, but lighter", "like a Negroni but less bitter",
    "like an aperol spritz but sweeter", "like a negroni sbagliato",
    "like dry martini but less boozy",
    "like a daiquiri, less sour", "like a piña colada but drier",
    "like a manhattan but more herbal",
    "like a bee's knees but stronger", "like a mojito fruitier and weaker", "like gin", "like",
    "like a margarita but tarter", "like an old fashioned but less sweet, more bitter",
    // Typos
    "margerita", "dacquiri", "negorni", "mai thai", "wiskey sour", "aperol spirtz", "marger",
    "kosmopolitan", "camapri", "unicorn", "gni", "margerita unicorn",
    // A taste with a spirit, an ingredient or a method
    "bitter and stirred with gin", "sour, no egg, with gin", "boozy with coffee",
    "sweet with triple sec", "strong and shaken, without rum", "like a gin fizz but sweeter",
    "like a negroni but with mezcal",
  ]

  /// The French pages' text is the app's French, whatever the Mac's language.
  @Test(
    .enabled(if: SiteCocktailsTests.hasAppStrings, "needs the app's strings, which simless loads"))
  func translatedRecipesHaveTheirFrench() throws {
    let negroni = try #require(Self.cocktails().first { $0.id == "iba.negroni" })
    let fr = try #require(negroni.fr)
    #expect(fr.method == "Au verre")
    #expect(fr.ingredients.first?.amount == "3 cl")
    #expect(fr.ingredients.first?.name == "Gin")
    #expect(fr.steps[1].contains("3 cl de\u{00A0}gin"))
    #expect(negroni.method == "Built")
    #expect(negroni.ingredients.first?.amount == "30 ml")
    // Every built-in drink has its French (RecipeTranslationsTests keeps it so).
    #expect(try Self.cocktails().filter { $0.fr == nil }.map(\.id) == [])
  }

  /// The French pages are the app's French: tests run without the app (the simulator's, which
  /// have no host) can't produce them, so they leave the export to `scripts/site-cocktails`.
  nonisolated static let hasAppStrings = Bundle.main.path(forResource: "fr", ofType: "lproj") != nil

  private func check(_ value: some Encodable, in path: String) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    let data = try encoder.encode(value) + Data("\n".utf8)
    let file = Self.root.appending(path: path)
    let request = Self.root.appending(path: "artifacts/site-cocktails/write")
    if FileManager.default.fileExists(atPath: request.path) {
      try data.write(to: file)
    }
    #expect(
      (try? Data(contentsOf: file)) == data,
      "\(path) is stale: run scripts/site-cocktails and commit it")
  }
}

extension String {
  /// "Environ 4 oz" → "environ 4 oz", to follow an amount.
  fileprivate var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
