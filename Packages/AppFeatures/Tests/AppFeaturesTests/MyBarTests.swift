import CatalogKit
import Foundation
import RecipeKit
import SwiftData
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

  @Test(arguments: [Set<IngredientKey>(), ["gin", "campari", "sweet-vermouth"]])
  func resultsPartitionTheLibrary(_ bar: Set<IngredientKey>) {
    let recipes = Fixtures.myLibrary.recipes
    let results = matcher.results(for: recipes, bar: bar)
    let buckets = [
      results.canMake, results.missingOne, results.missingTwo, results.missingThreeOrMore,
    ]
    let all = buckets.flatMap { $0 }
    #expect(all.count == recipes.count)
    #expect(Set(all.map(\.id)) == Set(recipes.map(\.id)))
    for (index, bucket) in buckets.enumerated() {
      #expect(bucket.allSatisfy { min($0.missing.count, 3) == index })
    }
    #expect(results.missingThreeOrMore.contains { $0.missing.count > 3 })
  }

  @Test func matchingAllOfTheLibraryIsFast() {
    let clock = ContinuousClock()
    let elapsed = clock.measure {
      _ = matcher.results(for: Fixtures.stressRecipes(), bar: .wellStocked)
    }
    #expect(elapsed < .milliseconds(500))
  }
}

struct BundledIngredientCatalogTests {
  let catalog = BundledIngredientCatalog.shared

  @Test(arguments: [
    ("London dry gin", "gin"), ("Dry gin", "gin"), ("Gin", "gin"),
    ("Fresh lime juice", "lime-juice"), ("lime juice", "lime-juice"), ("Lime wedge", "lime"),
    ("Cointreau", "orange-liqueur"), ("Triple sec", "orange-liqueur"),
    ("Crème de cacao", "creme-de-cacao"), ("CREME DE CACAO", "creme-de-cacao"),
    ("Sugar syrup", "simple-syrup"), ("Simple syrup", "simple-syrup"), ("Egg white", "eggs"),
  ])
  func aliasesCollapseVariants(_ name: String, _ key: String) {
    #expect(catalog.keys(forIngredient: name) == [IngredientKey(key)])
  }

  /// Keys you make rather than buy point at what you'd buy; the picker offers those.
  @Test @MainActor func purchaseKeysAreWhatYouBuy() {
    #expect(catalog.purchaseKey(for: "lime-juice") == "lime")
    #expect(catalog.purchaseKey(for: "honey-syrup") == "honey")
    #expect(catalog.purchaseKey(for: "simple-syrup") == "simple-syrup")
    let keys = catalog.keys(in: [Fixtures.recipe("iba.daiquiri")])
    #expect(keys.contains("lime") && !keys.contains("lime-juice"))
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
    #expect(unknown.isEmpty, "Add to BundledIngredientCatalog: \(unknown)")
  }

  @Test func waterIsAStaple() {
    #expect(catalog.isStaple("water"))
    #expect(!catalog.isStaple("gin"))
  }
}

@MainActor
struct MyBarModelTests {
  @Test func ingredientArtworkUsesCatalogAliasesAndTheBundledPainting() async throws {
    let artwork = IngredientArtworkIndex.bundled
    let gin = try #require(artwork.items["gin"])
    #expect(gin.id == "cat.gin.london-dry")
    #expect(artwork.items["lemon"]?.id == "cat.juice.lemon")
    #expect(artwork.item(named: "Limes")?.id == "cat.juice.lime")
    #expect(artwork.item(named: "Fresh lime juice")?.id == "cat.juice.lime")
    #expect(artwork.item(named: "other ingredient not in the catalog") == nil)
    let url = try #require(CatalogThumbnails.url(for: gin))
    let thumbnail = await CatalogThumbnails.load(url, height: IngredientArtworkIndex.height)
    #expect(thumbnail != nil)
  }

  @Test func drawnArtworkPrefersTheProduce() {
    let artwork = IngredientArtworkIndex.drawn
    #expect(artwork.items["gin"]?.id == "cat.gin.london-dry")
    #expect(artwork.items["lemon"]?.id == "cat.lemon")
    #expect(artwork.item(named: "Limes")?.id == "cat.lime")
    #expect(artwork.item(named: "Fresh lime juice")?.id == "cat.juice.lime")
  }

  /// Engraved and riso draw every item; only painted needs an item with a painting.
  @Test func artworkFollowsTheArtStyle() {
    #expect(IngredientArtworkIndex.forStyle(.engraved).items["lemon"]?.id == "cat.lemon")
    #expect(IngredientArtworkIndex.forStyle(.riso).items["lemon"]?.id == "cat.lemon")
    #expect(IngredientArtworkIndex.forStyle(.painted).items["lemon"]?.id == "cat.juice.lemon")
  }

  @Test func togglingRecomputesAndSaves() {
    var saved: [BarStore.Snapshot] = []
    let model = MyBarModel(
      recipes: Fixtures.library.recipes, bars: BarStore(home: []) { saved.append($0) })
    for key: IngredientKey in ["gin", "campari", "sweet-vermouth"] { model.toggle(key) }
    #expect(model.results.canMake.map(\.recipe.name).contains("Negroni"))
    #expect(saved.last?.bars.first?.ingredients == ["gin", "campari", "sweet-vermouth"])
    model.toggle("gin")
    #expect(!model.results.canMake.map(\.recipe.name).contains("Negroni"))
  }

  @Test func addingTheMissingIngredientMovesTheDrink() throws {
    let model = MyBarModel(recipes: Fixtures.library.recipes, bar: ["campari", "sweet-vermouth"])
    let americano = try #require(model.results.missingOne.first { $0.id == "iba.americano" })
    model.add(americano.missing[0])
    #expect(model.results.canMake.contains { $0.id == "iba.americano" })
  }

  @Test func togglingMovesNegroniThroughEveryBucket() {
    let recipe = Fixtures.recipe("iba.negroni")
    let model = MyBarModel(recipes: [recipe])
    #expect(model.results.missingThreeOrMore.map(\.id) == [recipe.id])
    model.toggle("gin")
    #expect(model.results.missingThreeOrMore.isEmpty)
    #expect(model.results.missingTwo.map(\.id) == [recipe.id])
    model.toggle("campari")
    #expect(model.results.missingTwo.isEmpty)
    #expect(model.results.missingOne.map(\.id) == [recipe.id])
    model.toggle("sweet-vermouth")
    #expect(model.results.missingOne.isEmpty)
    #expect(model.results.canMake.map(\.id) == [recipe.id])
  }

  @Test func regroupingUsesPersistedInventoryAfterRecreatingTheModel() throws {
    let suite = "MyBarModelTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let recipe = Fixtures.recipe("iba.negroni")
    let container = try RecipeStore.makeContainer(inMemory: true)

    func makeModel() -> MyBarModel {
      let bars = BarStore.live(context: ModelContext(container), defaults: defaults)
      return MyBarModel(recipes: [recipe], bars: bars)
    }

    let first = makeModel()
    first.toggle("gin")
    let reopened = makeModel()
    #expect(reopened.bar == ["gin"])
    #expect(reopened.results.missingTwo.map(\.id) == [recipe.id])
    reopened.toggle("campari")
    #expect(makeModel().results.missingOne.map(\.id) == [recipe.id])
  }

  @Test func shelvesCoverEveryKeyOnce() {
    let model = MyBarModel(recipes: Fixtures.library.recipes)
    let keys = model.shelves.flatMap(\.keys)
    #expect(Set(keys).count == keys.count)
    #expect(!keys.contains("water"))
    #expect(model.shelves.first?.group == .spirits)
  }

  @Test func risoShelfKeepsOriginalNamesSearchable() {
    let model = MyBarModel(recipes: Fixtures.library.recipes)
    #expect(model.shelfName("campari", style: .riso) == "Red bitter aperitif")
    #expect(model.shelfName("campari", style: .engraved) == "Campari")
    #expect(model.shelfName("angostura", style: .riso) == "Aromatic bitters")
    for (query, key) in [
      ("campari", "campari"), ("red bitter", "campari"),
      ("angostura", "angostura"), ("aromatic", "angostura"),
      ("peychauds", "peychauds"), ("creole", "peychauds"),
    ] {
      model.search = query
      #expect(model.visibleShelves(style: .riso).flatMap(\.keys).contains(IngredientKey(key)))
    }
    model.search = ""
    for shelf in model.visibleShelves(style: .riso) {
      let titles = shelf.keys.map { model.shelfName($0, style: .riso) }
      #expect(titles == titles.sorted { $0.localizedStandardCompare($1) == .orderedAscending })
    }
  }

  @Test func searchNarrowsShelves() {
    let model = MyBarModel(recipes: Fixtures.library.recipes)
    model.search = "creme"
    let names = model.visibleShelves(style: .riso).flatMap(\.keys).map(model.name)
    #expect(names.contains("Crème de cassis"))
    #expect(!names.contains("Gin"))
    model.search = "unicorn"
    #expect(model.visibleShelves(style: .riso).isEmpty)
  }
}

@MainActor
struct BarStoreTests {
  func makeDefaults(_ name: String = #function) throws -> UserDefaults {
    let suite = "BarStoreTests.\(name)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    return defaults
  }

  @Test func addRenameDeleteAndReorder() throws {
    let store = BarStore(home: ["gin"])
    let home = store.current
    let steven = store.add(name: "  Steven's ", emoji: "🍸")
    #expect(steven.name == "Steven's")
    #expect(store.current.id == steven.id, "a new bar becomes current")
    let cabin = store.add(name: "Cabin")
    #expect(store.bars.map(\.name) == ["Home", "Steven's", "Cabin"])

    store.rename(cabin.id, to: "Lake house", emoji: "🛶")
    #expect(store.bars[2].title == "🛶 Lake house")
    store.rename(cabin.id, to: "   ")
    #expect(store.bars[2].name == "Lake house", "blank names are ignored")

    store.move(fromOffsets: [2], toOffset: 0)
    #expect(store.bars.map(\.name) == ["Lake house", "Home", "Steven's"])

    store.select(home.id)
    store.delete(home.id)
    #expect(store.bars.map(\.name) == ["Lake house", "Steven's"])
    #expect(store.current.name == "Steven's", "the next bar becomes current")
    store.delete(steven.id)
    store.delete(cabin.id)
    #expect(store.bars.map(\.name) == ["Lake house"], "the last bar stays")
  }

  @Test func eachBarKeepsItsOwnIngredients() {
    let store = BarStore(home: ["gin"])
    let home = store.current
    store.add(name: "Steven's")
    store.currentIngredients = ["rum"]
    store.select(home.id)
    #expect(store.currentIngredients == ["gin"])
    #expect(store.bars[1].ingredients == ["rum"])
  }

  @Test func duplicateCopiesIngredientsAfterTheSource() throws {
    let store = BarStore(home: .homeBar)
    store.add(name: "Cabin")
    let copy = try #require(store.duplicate(store.bars[0].id, name: "Steven's"))
    #expect(store.bars.map(\.name) == ["Home", "Steven's", "Cabin"])
    #expect(copy.ingredients == .homeBar)
    #expect(copy.id != store.bars[0].id)
    #expect(store.current.id == copy.id)
    store.currentIngredients.insert("tequila")
    #expect(!store.bars[0].ingredients.contains("tequila"), "editing the copy leaves Home alone")
    #expect(store.duplicate(store.bars[0].id)?.name == "Home copy")
  }

  @Test func perBarCanMakeAndMissingOne() {
    let store = BarStore.threeBars()
    let model = MyBarModel(recipes: Fixtures.library.recipes, bars: store)
    let negroni = Fixtures.recipe("iba.negroni")
    #expect(store.bars(thatCanMake: negroni).map(\.name) == ["Home", "Steven's"])
    #expect(model.results.canMake.contains { $0.id == "iba.negroni" })

    store.select(store.bars[2].id)  // Cabin: rum, lime, sugar, mint, soda, tequila, orange liqueur
    #expect(!model.results.canMake.contains { $0.id == "iba.negroni" })
    #expect(model.results.canMake.contains { $0.id == "iba.mojito" })
    let margarita = model.results.canMake.contains { $0.id == "iba.margarita" }
    #expect(margarita)
    #expect(model.results.missingOne.allSatisfy { $0.missing.count == 1 })
    #expect(model.canMakeCount(store.bars[1].ingredients) > model.results.canMake.count)
  }

  @Test func userRecipesCountInEveryBar() throws {
    var recipe = Recipe.newUserRecipe()
    recipe.name = "Gin Rickey-ish"
    recipe.ingredients = [
      RecipeIngredient(name: "Gin", amount: .ml(50)),
      RecipeIngredient(name: "Fresh lime juice", amount: .ml(20)),
    ]
    let store = BarStore.threeBars()
    let model = MyBarModel(recipes: Fixtures.library.recipes, bars: store)
    #expect(!model.results.canMake.contains { $0.recipe.name == "Gin Rickey-ish" })
    let homeCount = model.canMakeCount(store.bars[0].ingredients)

    model.update(recipes: Fixtures.library.recipes + [recipe])
    #expect(model.results.canMake.contains { $0.recipe.name == "Gin Rickey-ish" })
    #expect(model.canMakeCount(store.bars[0].ingredients) == homeCount + 1)
    #expect(store.bars(thatCanMake: recipe).map(\.name) == ["Home", "Steven's"])

    store.select(store.bars[2].id)  // Cabin has lime but no gin: one short.
    #expect(model.results.missingOne.contains { $0.recipe.name == "Gin Rickey-ish" })
  }

  func makeStore() throws -> ModelContext {
    ModelContext(try RecipeStore.makeContainer(inMemory: true))
  }

  func liveStore(_ context: ModelContext, _ defaults: UserDefaults) -> BarStore {
    BarStore.live(context: context, defaults: defaults)
  }

  @Test func storageRoundTripsBarsAndCurrent() throws {
    let defaults = try makeDefaults()
    let context = try makeStore()
    let store = liveStore(context, defaults)
    store.currentIngredients = ["gin", "lime"]
    let steven = store.add(name: "Steven's", emoji: "🍸")
    store.currentIngredients = ["campari"]

    let reloaded = BarStorage.load(from: context, defaults: defaults)
    #expect(reloaded == store.snapshot)
    #expect(reloaded.currentID == steven.id, "the current bar is remembered")
    #expect(reloaded.bars.map(\.ingredients) == [["gin", "lime"], ["campari"]])
    store.delete(steven.id)
    #expect(BarStorage.load(from: context, defaults: defaults).bars.map(\.name) == ["Home"])
  }

  /// A new device stores nothing until the user edits a bar, so the synced bars aren't joined by
  /// an extra empty "Home".
  @Test func emptyDeviceShowsHomeWithoutStoringIt() throws {
    let defaults = try makeDefaults()
    let context = try makeStore()
    let store = liveStore(context, defaults)
    #expect(store.bars.map(\.name) == ["Home"])
    #expect(store.bars[0].ingredients.isEmpty)
    #expect(try BarRecords.all(in: context).isEmpty)
    store.currentIngredients = ["gin"]
    #expect(try BarRecords.all(in: context).map(\.ingredients) == [["gin"]])
  }

  /// Bars that arrive from another device show up, and editing one bar doesn't delete a bar this
  /// device hadn't seen yet.
  @Test func remoteBarsAreAppliedAndKept() throws {
    let defaults = try makeDefaults()
    let context = try makeStore()
    let store = liveStore(context, defaults)
    store.currentIngredients = ["gin"]
    let remote = BarRecords.StoredBar(id: UUID(), name: "Cabin", emoji: nil, ingredients: ["rum"])
    let others = try BarRecords.all(in: context) + [remote]
    try BarRecords.save(others, in: context)
    // Edited before the remote change was applied.
    store.currentIngredients = ["gin", "lime"]
    #expect(try BarRecords.all(in: context).map(\.name) == ["Home", "Cabin"])
    store.apply(BarStorage.load(from: context, defaults: defaults))
    #expect(store.bars.map(\.name) == ["Home", "Cabin"])
    #expect(store.current.ingredients == ["gin", "lime"])
  }

  @Test func migratesBarsFromDefaults() throws {
    let defaults = try makeDefaults()
    let home = Bar(name: "Home", emoji: "🏠", ingredients: ["gin", "campari"])
    let cabin = Bar(name: "Cabin", ingredients: ["rum"])
    let old = BarStore.Snapshot(bars: [home, cabin], currentID: cabin.id)
    defaults.set(try JSONEncoder().encode(old), forKey: BarStorage.key)
    let context = try makeStore()
    #expect(try BarStorage.migrateLegacy(from: defaults, into: context) == 2)
    #expect(BarStorage.load(from: context, defaults: defaults) == old)
    // Once is enough: a second run (or bars already synced) adds nothing.
    #expect(try BarStorage.migrateLegacy(from: defaults, into: context) == 0)
    #expect(try BarRecords.all(in: context).count == 2)
    #expect(defaults.data(forKey: BarStorage.key) != nil, "the old copy is kept")
  }

  @Test func migratesTheSingleBarToHome() throws {
    let defaults = try makeDefaults()
    defaults.set(["gin", "campari", "sweet-vermouth"], forKey: BarStorage.legacyKey)
    let context = try makeStore()
    #expect(try BarStorage.migrateLegacy(from: defaults, into: context) == 1)
    let snapshot = BarStorage.load(from: context, defaults: defaults)
    #expect(snapshot.bars.count == 1)
    #expect(snapshot.bars[0].name == "Home")
    #expect(snapshot.bars[0].ingredients == ["gin", "campari", "sweet-vermouth"])
    #expect(snapshot.currentID == snapshot.bars[0].id)
  }

  @Test func nothingToMigrateOnANewDevice() throws {
    let context = try makeStore()
    #expect(try BarStorage.migrateLegacy(from: try makeDefaults(), into: context) == 0)
    #expect(try BarRecords.all(in: context).isEmpty)
  }

  @Test func unknownCurrentFallsBackToTheFirstBar() {
    let bars = [Bar(name: "A"), Bar(name: "B")]
    let store = BarStore(.init(bars: bars, currentID: UUID()))
    #expect(store.current.name == "A")
  }
}
