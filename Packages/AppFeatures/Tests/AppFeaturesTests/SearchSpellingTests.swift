import CatalogKit
import RecipeKit
import Testing

@testable import AppFeatures

/// Journeys 2 and 6: a misspelled drink is still found, and a description that names a spirit or a
/// method lists the drinks that have them first.
@MainActor
@Suite struct SearchSpellingTests {
  let recipes = Fixtures.library.recipes

  /// The Search tab's model: taste searches on.
  func model(_ text: String, query: BrowseQuery = .init()) -> BrowseModel {
    let model = BrowseModel(recipes: recipes, query: query)
    model.tastes = MyBarModel(recipes: recipes, bar: Fixtures.homeBar).tastes
    model.query.text = text
    return model
  }

  func names(_ text: String) -> [String] { model(text).results.map(\.recipe.name) }

  // MARK: Typos

  @Test(arguments: [
    ("margerita", "margarita"), ("dacquiri", "daiquiri"), ("daqueri", "daiquiri"),
    ("negorni", "negroni"), ("Mohito", "mojito"), ("manhatan", "manhattan"),
    ("cosmopolitain", "cosmopolitan"), ("kosmopolitan", "cosmopolitan"),
    ("esspreso martni", "espresso martini"), ("old fashoned", "old fashioned"),
    ("moskow mule", "moscow mule"), ("pina collada", "pina colada"), ("mai thai", "mai tai"),
    ("wiskey sour", "whiskey sour"), ("negronis", "negroni"),
    // Still typing.
    ("marger", "margarita"), ("dacqui", "daiquiri"),
    // Ingredients too.
    ("tequlia", "tequila"), ("camapri", "campari"), ("chartruese", "chartreuse"),
  ])
  func aTypoFindsWhatItsSpellingWould(_ typed: String, _ meant: String) {
    let found = names(typed)
    #expect(!found.isEmpty)
    #expect(found == names(meant))
  }

  @Test func aMisspelledAliasNamesTheCard() throws {
    let model = model("aperol spirtz")
    let first = try #require(model.results.first)
    #expect(model.shownName(first) == "Aperol Spritz")
  }

  @Test(arguments: [
    "unicorn", "pizza", "chicken", "xyzzy", "asdfghjkl", "negroni unicorn", "margerita unicorn",
    // Short words have to be right.
    "gni", "rmu", "mlue", "kri", "vdka",
  ])
  func nothingStillFindsNothing(_ text: String) { #expect(names(text).isEmpty) }

  /// Anything that matches as typed is shown as before, in the same order, with no lookalikes.
  @Test func exactAndPrefixSearchesAreUnchanged() {
    let items = recipes.map(BrowseItem.init)
    let words = Set(items.flatMap(\.searchWords))
    let texts = recipes.flatMap(\.allNames) + words + words.map { String($0.prefix(3)) }
    let model = BrowseModel(recipes: recipes)
    for text in texts {
      model.query.text = text
      let exact = BrowseQuery(text: text).apply(to: items).map(\.id)
      #expect(!exact.isEmpty)
      #expect(model.results.map(\.id) == exact, "\(text)")
    }
  }

  /// A drink the filters rule out isn't a typo, and filters apply to what a typo finds.
  @Test func filtersStillApply() {
    #expect(model("sherry cobbler", query: .init(spirits: [.gin])).results.isEmpty)
    let tequila = model("margerita", query: .init(spirits: [.tequila])).results
    #expect(!tequila.isEmpty)
    #expect(tequila.allSatisfy { $0.recipe.tags.baseSpirits.contains(.tequila) })
  }

  @Test func newRecipesAreFoundByATypo() throws {
    var mine = try #require(recipes.first)
    mine.id = "user.test"
    mine.name = "Quicksilver"
    let model = BrowseModel(recipes: recipes, query: .init(text: "quiksilver"))
    #expect(model.results.isEmpty)
    model.update(recipes: recipes + [mine])
    #expect(model.results.map(\.id) == ["user.test"])
  }

  @Test func aMisspelledNameIsNotASentenceForTheModel() async {
    let stub = StubInterpreter()
    let model = BrowseModel(recipes: recipes, interpreter: stub)
    model.query.text = "death in the afternon"
    #expect(!model.isInterpreting)
    #expect(model.results.map(\.recipe.name) == ["Death in the Afternoon"])
    model.query.text = "something stirred with gin"
    #expect(model.isInterpreting)
    await model.settle()
  }

  // MARK: Named spirits and methods

  @Test func namedSpiritAndMethodComeFirst() throws {
    let model = model("bitter and stirred with gin")
    let results = model.results.map(\.recipe)
    func isGin(_ recipe: Recipe) -> Bool { recipe.tags.baseSpirits.contains(.gin) }
    let both = results.prefix { isGin($0) && $0.technique == .stir }
    #expect(both.contains { $0.name == "Hanky Panky" })
    let rest = results.dropFirst(both.count)
    #expect(!rest.contains { isGin($0) && $0.technique == .stir })
    // Then gin drinks made another way (our Negroni is built in the glass), then stirred ones
    // without gin.
    let gin = rest.prefix(while: isGin)
    #expect(gin.contains { $0.name == "Negroni" })
    #expect(!rest.dropFirst(gin.count).contains(where: isGin))
    #expect(results.allSatisfy { (model.tastes[$0.id]?[.bitter] ?? 0) >= 0.4 })
  }

  @Test func namedIngredientsLeadAndRuledOutOnesTrail() throws {
    let mezcal = model("sour with mezcal").results
    #expect(try #require(mezcal.first).recipe.tags.baseSpirits.contains(.mezcal))
    #expect(try #require(model("boozy with coffee").results.first).hasIngredient("coffee"))
    let noEgg = model("sour, no egg, with gin").results
    #expect(noEgg.prefix(5).allSatisfy { !$0.hasIngredient("egg") })
    #expect(try #require(noEgg.first).recipe.tags.baseSpirits.contains(.gin))
  }

  /// Without a spirit, ingredient or method, taste alone ranks, as before.
  @Test(arguments: [
    "Like a Negroni, but lighter", "like a gin fizz but sweeter", "like a daiquiri, less sour",
    "bitter and boozy", "something strong and herbal", "sour", "light and fruity", "less bitter",
  ])
  func tasteOnlySearchesKeepTheirOrder(_ text: String) throws {
    let model = model(text)
    let query = try #require(model.tasteQuery)
    let kinship = query.anchor.map { DrinkKinship(recipes: recipes).kinships(to: $0) } ?? [:]
    #expect(!model.results.isEmpty)
    #expect(model.results.map(\.id) == query.rank(model.tastes, kinship: kinship, limit: 20))
  }

  // MARK: Speed

  /// Typing nonsense, the slowest search, over the 1000-row stress list. The bound is loose:
  /// a debug build on a busy Mac.
  @Test func searchStaysFastOnABigLibrary() {
    let model = BrowseModel(recipes: Fixtures.stressRecipes(count: 1000))
    let time = ContinuousClock().measure {
      for text in ["margerita", "marger", "zzzzzzzzz", "negorni", "dacquiri unicorn"] {
        model.query.text = text
      }
    }
    #expect(time < .seconds(5))
  }
}
