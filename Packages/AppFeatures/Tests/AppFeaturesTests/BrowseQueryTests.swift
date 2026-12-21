import RecipeKit
import Testing

@testable import AppFeatures

@MainActor
struct BrowseQueryTests {
  let items = Fixtures.library.recipes.map(BrowseItem.init)

  func names(_ query: BrowseQuery) -> [String] { query.apply(to: items).map(\.recipe.name) }

  @Test func emptyQueryShowsEverythingInLibraryOrder() {
    #expect(names(.init()) == Fixtures.library.recipes.map(\.name))
    #expect(BrowseQuery().isEmpty)
    #expect(BrowseQuery(text: "   ").isEmpty)
  }

  @Test func searchIgnoresCaseAndDiacritics() {
    #expect(names(.init(text: "NEGRONI")).contains("Negroni"))
    #expect(names(.init(text: "caipirinha")) == names(.init(text: "CAÍPIRINHA")))
  }

  @Test func searchMatchesIngredientsAfterNames() throws {
    let results = names(.init(text: "campari"))
    #expect(results.contains("Negroni"))  // Campari is an ingredient, not in the name
    let query = BrowseQuery(text: "mint")
    let matched = query.apply(to: items)
    let firstIngredientOnly = try #require(
      matched.firstIndex { !$0.recipe.name.localizedCaseInsensitiveContains("mint") })
    #expect(
      matched[..<firstIngredientOnly].allSatisfy {
        $0.recipe.name.localizedCaseInsensitiveContains("mint")
      })
    #expect(names(query).contains("Mojito"))
  }

  @Test(arguments: [
    ("Aperol Spritz", "Spritz"), ("Brandy Alexander", "Alexander"),
    ("Hemingway Daiquiri", "Hemingway Special"), ("Rum and Coke", "Cuba Libre"),
    ("rum & coke", "Cuba Libre"), ("Vodka Cranberry", "Cape Codder"),
    ("Southside Fizz", "South Side"), ("gluhwein", "Mulled Wine"),
  ])
  func aliasFindsTheDrinkAndNamesTheCard(_ text: String, _ name: String) throws {
    let model = BrowseModel(recipes: Fixtures.library.recipes, query: .init(text: text))
    let first = try #require(model.results.first)
    #expect(first.recipe.name == name)
    #expect(first.recipe.aliases?.contains(model.shownName(first)) == true)
  }

  /// Spellings that need no alias, and the card keeps our name.
  @Test(arguments: [
    ("bees knees", "Bee's Knees"), ("bee’s knees", "Bee's Knees"),
    ("gin and tonic", "Gin & Tonic"), ("the last word", "Last Word"),
    ("vieux carre", "Vieux Carré"), ("daiquirí", "Daiquiri"), ("ti punch", "Ti' Punch"),
    ("spritz", "Spritz"),
  ])
  func ownNameMatchesInAnySpelling(_ text: String, _ name: String) throws {
    let model = BrowseModel(recipes: Fixtures.library.recipes, query: .init(text: text))
    let item = try #require(model.results.first { $0.recipe.name == name })
    #expect(item.match(model.query.searchTerms) == .name)
    #expect(model.shownName(item) == name)
  }

  @Test func aliasMatchesRankBetweenNamesAndIngredients() {
    let query = BrowseQuery(text: "vodka cranberry")
    #expect(names(query).first == "Cape Codder")
    #expect(names(query).contains("Cosmopolitan"))
    #expect(names(.init(text: "hemingway")) == ["Hemingway Special", "Death in the Afternoon"])
  }

  /// Browsing by ingredient never renames the cards ("Vodka Mule" for the Moscow Mule).
  @Test(arguments: ["vodka", "rum", "aperol", "passion fruit"])
  func anIngredientIsNotHalfAnAlias(_ text: String) {
    let model = BrowseModel(recipes: Fixtures.library.recipes, query: .init(text: text))
    #expect(!model.results.isEmpty)
    #expect(model.results.allSatisfy { model.shownName($0) == $0.recipe.name })
  }

  /// With taste search on (the Search tab), a full name wins over the taste words in it.
  @Test(arguments: [("Boston Sour", "Whiskey Sour"), ("whiskey sour", "Whiskey Sour")])
  func fullNamesArentTasteSearches(_ text: String, _ name: String) {
    let model = BrowseModel(recipes: Fixtures.library.recipes)
    model.tastes = MyBarModel(recipes: Fixtures.library.recipes, bar: Fixtures.homeBar).tastes
    model.query.text = text
    #expect(model.tasteQuery == nil)
    #expect(model.results.first?.recipe.name == name)
    model.query.text = "sour"
    #expect(model.tasteQuery != nil)
  }

  @Test func everySearchWordMustMatch() {
    let results = BrowseQuery(text: "gin campari").apply(to: items)
    #expect(results.map(\.recipe.name).contains("Negroni"))
    #expect(!results.map(\.recipe.name).contains("Martini"))
  }

  @Test func filtersAreOrWithinAFacetAndAcrossFacets() {
    let ginOrRum = BrowseQuery(spirits: [.gin, .rum]).apply(to: items)
    #expect(
      ginOrRum.allSatisfy { !$0.recipe.tags.baseSpirits.filter([.gin, .rum].contains).isEmpty })
    #expect(ginOrRum.count > BrowseQuery(spirits: [.gin]).apply(to: items).count)

    let strong = BrowseQuery.browseFiltered.apply(to: items)
    #expect(!strong.isEmpty)
    #expect(strong.count < ginOrRum.count)
    #expect(strong.allSatisfy { $0.recipe.tags.strength == .strong })

    let unforgettables = BrowseQuery(categories: [.unforgettables]).apply(to: items)
    #expect(!unforgettables.isEmpty)
    #expect(unforgettables.allSatisfy { $0.recipe.ibaCategory == .unforgettables })

    let bitter = BrowseQuery(flavors: [.bitter]).apply(to: items)
    #expect(bitter.map(\.recipe.name).contains("Negroni"))
  }

  /// Classics are everywhere IBA drinks are: the full list, search, and spirit filters.
  @Test func classicsAreSearchableAndFilterable() {
    #expect(names(.init()).contains("Gin & Tonic"))
    #expect(names(.init(text: "tonic")).prefix(2).contains("Gin & Tonic"))
    #expect(names(.init(spirits: [.gin])).contains("Gin & Tonic"))
  }

  @Test func sourceFilter() {
    let classics = BrowseQuery(sources: [.classic]).apply(to: items)
    #expect(!classics.isEmpty)
    #expect(classics.allSatisfy { $0.recipe.source == .classic })
    #expect(classics.map(\.recipe.name).contains("Gin & Tonic"))

    let iba = BrowseQuery(sources: [.iba]).apply(to: items)
    #expect(iba.count == 102)
    #expect(BrowseQuery(sources: [.iba, .classic]).apply(to: items).count == items.count)
    // An IBA category only matches IBA drinks, so it and Classic together match nothing.
    #expect(BrowseQuery(sources: [.classic], categories: [.newEra]).apply(to: items).isEmpty)

    #expect(
      BrowseFacet.source.options(in: Fixtures.myLibrary.recipes) == [
        .source(.iba), .source(.classic),
      ])
    var query = BrowseQuery()
    query.toggle(.source(.classic))
    #expect(query.hasFilters && query.selection(.source) == [.source(.classic)])
    query.clearFilters()
    #expect(query.sources.isEmpty)
  }

  @Test func noResults() {
    #expect(names(.init(text: "unicorn")).isEmpty)
  }

  @Test func toggleAndClear() {
    var query = BrowseQuery()
    query.toggle(.spirit(.gin))
    query.toggle(.strength(.light))
    #expect(query.contains(.spirit(.gin)))
    #expect(query.selection(.spirit) == [.spirit(.gin)])
    query.toggle(.spirit(.gin))
    #expect(query.spirits.isEmpty && query.hasFilters)
    query.clearFilters()
    #expect(!query.hasFilters)
  }

  @Test func facetsOnlyOfferValuesInTheLibrary() {
    let recipes = Fixtures.library.recipes
    for facet in BrowseFacet.allCases {
      let options = facet.options(in: recipes)
      #expect(!options.isEmpty, "\(facet)")
      for option in options {
        var query = BrowseQuery()
        query.toggle(option)
        #expect(!query.apply(to: items).isEmpty, "\(option)")
      }
    }
  }

  @Test func modelRecomputesResultsWhenTheQueryChanges() {
    let model = BrowseModel(recipes: Fixtures.library.recipes)
    #expect(model.results.count == model.items.count)
    model.query.text = "negroni"
    #expect(model.results.first?.recipe.name == "Negroni")
  }

  @Test func favoritesFilterReturnsExactlyTheFavorites() {
    let book = Fixtures.makeBook()
    let saved = Set(book.entries.map(\.recipeID))
    let results = BrowseQuery(favoritesOnly: true).apply(to: items, favorites: saved)
    #expect(Set(results.map(\.id)) == saved)
    #expect(BrowseQuery(favoritesOnly: true).apply(to: items).isEmpty)
    // AND-ed with the other filters.
    let savedGin = BrowseQuery(spirits: [.gin], favoritesOnly: true).apply(
      to: items, favorites: saved)
    #expect(savedGin.map(\.recipe.name) == ["Negroni"])
    var query = BrowseQuery(favoritesOnly: true)
    #expect(query.hasFilters && query.isOnlyFavorites)
    query.clearFilters()
    #expect(!query.favoritesOnly)
  }

  @Test func heartingFromACardUpdatesTheFilter() {
    let book = Fixtures.makeEmptyBook()
    let model = BrowseModel(
      recipes: Fixtures.library.recipes, query: .init(favoritesOnly: true), book: book)
    #expect(model.results.isEmpty)
    model.toggleFavorite("iba.daiquiri")
    #expect(book.contains("iba.daiquiri"))
    #expect(model.results.map(\.id) == ["iba.daiquiri"])
    #expect(model.isFavorite("iba.daiquiri"))
    model.toggleFavorite("iba.daiquiri")
    #expect(!book.contains("iba.daiquiri"))
    #expect(model.results.isEmpty)
  }

  @Test func modelPicksUpBookChangesFromElsewhere() {
    let book = Fixtures.makeEmptyBook()
    let model = BrowseModel(
      recipes: Fixtures.library.recipes, query: .init(favoritesOnly: true), book: book)
    book.add("iba.negroni")  // the heart on Recipe detail
    model.bookDidChange()
    #expect(model.results.map(\.id) == ["iba.negroni"])
  }

  @Test func favoritesAndMineCombine() throws {
    let items = Fixtures.myLibrary.recipes.map(BrowseItem.init)
    let mine = try #require(items.first { $0.recipe.isUserRecipe })
    let saved: Set<RecipeID> = [mine.id, "iba.negroni"]
    let both = BrowseQuery(onlyMine: true, favoritesOnly: true).apply(to: items, favorites: saved)
    #expect(both.map(\.id) == [mine.id])
    // Mine is another filter, so an empty result there isn't "no favorites yet".
    #expect(!BrowseQuery(onlyMine: true, favoritesOnly: true).isOnlyFavorites)
    var query = BrowseQuery(onlyMine: true, favoritesOnly: true)
    query.clearFilters()
    #expect(!query.onlyMine && !query.favoritesOnly)
  }
}
