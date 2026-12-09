import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

@MainActor
struct BarMatcherTests {
  let matcher = BarMatcher()

  struct Case: CustomTestStringConvertible, Sendable {
    let recipe: RecipeID
    let bar: Set<IngredientKey>
    /// Names of the required ingredients the bar lacks; empty means "can make".
    let missing: [String]
    var testDescription: String { "\(recipe) with \(bar.map(\.rawValue).sorted())" }
  }

  nonisolated static let cases: [Case] = [
    // The issue's "done when".
    Case(recipe: "iba.negroni", bar: ["gin", "campari", "sweet-vermouth"], missing: []),
    Case(
      recipe: "iba.americano", bar: ["gin", "campari", "sweet-vermouth"], missing: ["Soda water"]),
    Case(recipe: "iba.negroni", bar: ["gin", "sweet-vermouth"], missing: ["Campari"]),
    Case(recipe: "iba.negroni", bar: [], missing: ["Gin", "Campari", "Sweet vermouth"]),
    // "Bourbon or rye whiskey": either one is enough.
    Case(recipe: "iba.boulevardier", bar: ["rye", "campari", "sweet-vermouth"], missing: []),
    Case(recipe: "iba.boulevardier", bar: ["bourbon", "campari", "sweet-vermouth"], missing: []),
    Case(
      recipe: "iba.boulevardier", bar: ["campari", "sweet-vermouth"],
      missing: ["Bourbon or rye whiskey"]),
    // Fresh lime juice and lime are one key; white cane sugar is sugar; garnishes don't block.
    Case(
      recipe: "iba.mojito", bar: ["white-rum", "lime", "mint", "sugar", "soda-water"], missing: []),
    Case(recipe: "iba.daiquiri", bar: ["white-rum", "lime", "sugar"], missing: []),
    Case(recipe: "iba.daiquiri", bar: ["white-rum", "sugar"], missing: ["Limes"]),
    // Water is always at hand.
    Case(recipe: "iba.old-fashioned", bar: ["rye", "angostura", "sugar"], missing: []),
  ]

  @Test(arguments: cases)
  func match(_ c: Case) {
    let match = matcher.match(Fixtures.recipe(c.recipe), bar: c.bar)
    #expect(match.missing.map(\.name) == c.missing)
    #expect(match.canMake == c.missing.isEmpty)
  }

  @Test func missingGarnishesAreHintsNotBlockers() {
    let match = matcher.match(
      Fixtures.recipe("iba.negroni"), bar: ["gin", "campari", "sweet-vermouth"])
    #expect(match.canMake)
    #expect(match.missingExtras.map(\.line) == ["Orange slice"])
    let withOrange = matcher.match(
      Fixtures.recipe("iba.negroni"), bar: ["gin", "campari", "sweet-vermouth", "orange"])
    #expect(withOrange.missingExtras.isEmpty)
  }

  @Test func garnishSharingARequiredKeyIsReportedOnce() {
    // Mojito: fresh lime juice (required) and lime slice (garnish) are both limes.
    let match = matcher.match(Fixtures.recipe("iba.mojito"), bar: [])
    #expect(match.missing.filter { $0.name == "Limes" }.count == 1)
    #expect(!match.missingExtras.contains { $0.keys == ["lime"] })
  }

  @Test func resultsGroupByMissingCount() {
    let results = matcher.results(
      for: Fixtures.library.recipes, bar: ["gin", "campari", "sweet-vermouth"])
    #expect(results.canMake.map(\.recipe.name).contains("Negroni"))
    let americano = results.missingOne.first { $0.recipe.id == "iba.americano" }
    #expect(americano?.missing.map(\.name) == ["Soda water"])
    #expect(results.missingTwo.allSatisfy { $0.missing.count == 2 })
    #expect(results.unlocks.contains { $0.requirement.name == "Soda water" })
  }

  @Test func emptyBarMakesNothing() {
    let results = matcher.results(for: Fixtures.library.recipes, bar: [])
    #expect(results.canMake.isEmpty)
    #expect(results.missingOne.isEmpty)
  }

  @Test func matchingAllOfTheLibraryIsFast() {
    let clock = ContinuousClock()
    let elapsed = clock.measure {
      _ = matcher.results(for: Fixtures.stressRecipes(), bar: .wellStocked)
    }
    #expect(elapsed < .milliseconds(500))
  }
}

struct StarterIngredientCatalogTests {
  let catalog = StarterIngredientCatalog.shared

  @Test(arguments: [
    ("London dry gin", "gin"), ("Dry gin", "gin"), ("Gin", "gin"),
    ("Fresh lime juice", "lime"), ("lime juice", "lime"), ("Lime wedge", "lime"),
    ("Cointreau", "orange-liqueur"), ("Triple sec", "orange-liqueur"),
    ("Crème de cacao", "creme-de-cacao"), ("CREME DE CACAO", "creme-de-cacao"),
    ("Sugar syrup", "sugar"), ("Simple syrup", "sugar"), ("Egg white", "eggs"),
  ])
  func aliasesCollapseVariants(_ name: String, _ key: String) {
    #expect(catalog.keys(forIngredient: name) == [IngredientKey(key)])
  }

  @Test func alternativesListEveryOption() {
    #expect(catalog.keys(forIngredient: "Bourbon or rye whiskey") == ["bourbon", "rye"])
  }

  @Test func unknownNamesBecomeTheirOwnKey() {
    #expect(catalog.keys(forIngredient: "Yuzu juice") == ["yuzu juice"])
    #expect(catalog.displayName(of: "yuzu juice") == "Yuzu juice")
    #expect(catalog.group(of: "yuzu juice") == .other)
  }

  @Test @MainActor func everySeedIngredientIsInTheTable() {
    let names = Set(Fixtures.library.recipes.flatMap { $0.ingredients.map(\.name) })
    let unknown = names.filter { !catalog.knows($0) }.sorted()
    #expect(unknown.isEmpty, "Add to StarterIngredientCatalog: \(unknown)")
  }

  @Test func waterIsAStaple() {
    #expect(catalog.isStaple("water"))
    #expect(!catalog.isStaple("gin"))
  }
}

@MainActor
struct MyBarModelTests {
  @Test func togglingRecomputesAndSaves() {
    var saved: [Set<IngredientKey>] = []
    let model = MyBarModel(recipes: Fixtures.library.recipes) { saved.append($0) }
    for key: IngredientKey in ["gin", "campari", "sweet-vermouth"] { model.toggle(key) }
    #expect(model.results.canMake.map(\.recipe.name).contains("Negroni"))
    #expect(saved.last == ["gin", "campari", "sweet-vermouth"])
    model.toggle("gin")
    #expect(!model.results.canMake.map(\.recipe.name).contains("Negroni"))
  }

  @Test func addingTheMissingIngredientMovesTheDrink() throws {
    let model = MyBarModel(recipes: Fixtures.library.recipes, bar: ["campari", "sweet-vermouth"])
    let americano = try #require(model.results.missingOne.first { $0.id == "iba.americano" })
    model.add(americano.missing[0])
    #expect(model.results.canMake.contains { $0.id == "iba.americano" })
  }

  @Test func shelvesCoverEveryKeyOnce() {
    let model = MyBarModel(recipes: Fixtures.library.recipes)
    let keys = model.shelves.flatMap(\.keys)
    #expect(Set(keys).count == keys.count)
    #expect(!keys.contains("water"))
    #expect(model.shelves.first?.group == .spirits)
  }

  @Test func searchNarrowsShelves() {
    let model = MyBarModel(recipes: Fixtures.library.recipes)
    model.search = "creme"
    let names = model.visibleShelves.flatMap(\.keys).map(model.name)
    #expect(names.contains("Crème de cassis"))
    #expect(!names.contains("Gin"))
    model.search = "unicorn"
    #expect(model.visibleShelves.isEmpty)
  }

  @Test func storageRoundTrips() throws {
    let defaults = try #require(UserDefaults(suiteName: "MyBarModelTests"))
    defaults.removePersistentDomain(forName: "MyBarModelTests")
    #expect(BarStorage.load(from: defaults).isEmpty)
    BarStorage.save(["gin", "lime"], to: defaults)
    #expect(BarStorage.load(from: defaults) == ["gin", "lime"])
  }
}
