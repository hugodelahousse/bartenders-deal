import RecipeKit
import Testing

@testable import AppFeatures

/// Searching in French (#247): drinks by their French names, ingredients by theirs, and sentence
/// searches read like English ones.
@MainActor
struct FrenchSearchTests {
  let french = RecipeTranslations.load(language: "fr")
  let vocabulary = IngredientVocabulary(recipes: Fixtures.library.recipes)

  @Test func frenchIngredientNamesFindDrinks() throws {
    let items = Fixtures.library.recipes.map { BrowseItem($0, translations: french) }
    let results = BrowseQuery(text: "citron vert").apply(to: items)
    #expect(results.contains { $0.id == "iba.daiquiri" })
    // Aliases still work, through `searchAliases`.
    let spritz = try #require(items.first { $0.id == "iba.spritz" })
    #expect(spritz.match(["aperol", "spritz"]) != nil)
    #expect(spritz.isNamed(["aperol", "spritz"]))
    // In English, French ingredient names aren't searched.
    let english = Fixtures.library.recipes.map { BrowseItem($0, translations: .english) }
    #expect(
      !BrowseQuery(text: "citron vert").apply(to: english).contains { $0.id == "iba.daiquiri" })
  }

  @Test func smallFrenchWordsAreDropped() {
    #expect(BrowseQuery(text: "gin et tonic").searchTerms == ["gin", "tonic"])
  }

  @Test(arguments: [
    ("un cocktail au gin avec du citron vert", ["Gin", "Lime"]),
    ("quelque chose au rhum, sans blanc d'œuf", ["Rum", "No egg white"]),
    ("un whisky secoué", ["Whiskey", "Shaken"]),
    ("un cocktail sans alcool", ["Light"]),
    ("un ti punch au rhum agricole", ["Rhum agricole"]),
  ])
  func mentionsInFrench(_ text: String, chips: [String]) {
    var interpretation = SearchInterpretation()
    interpretation.addMentions(in: text, vocabulary: vocabulary)
    #expect(interpretation.chips.map(\.title) == chips, "\(text)")
  }

  @Test(arguments: [
    "comme un Negroni mais plus léger", "un cocktail rafraîchissant au gin",
    "quelque chose d'amer", "pas trop sucré avec du citron vert",
  ])
  func frenchSentencesGoToTheModel(_ text: String) {
    #expect(SentenceDetector.isSentence(text))
  }

  @Test func modelAnswersToAFrenchRequest() {
    let request = "un cocktail rafraîchissant au gin, pas trop sucré, avec du citron vert"
    let filter = CocktailSearchFilter(criteria: [
      .init(quote: "rafraîchissant", kind: .flavor, value: "refreshing"),
      .init(quote: "pas trop sucré", kind: .avoidFlavor, value: "sucré"),  // echoed in French
      .init(quote: "citron vert", kind: .ingredient, value: "lime"),
      .init(quote: "très amer", kind: .flavor, value: "bitter"),  // not in the request
    ])
    let interpretation = filter.interpretation(request: request, vocabulary: vocabulary)
    #expect(interpretation.spirits == [.gin])
    #expect(interpretation.flavors == [.refreshing])
    #expect(interpretation.avoidedFlavors == [.sweet])
    #expect(interpretation.ingredients == ["lime"])
  }

  @Test func frenchValuesAreFiled() {
    var interpretation = SearchInterpretation()
    for value in ["amer", "acidulé", "corsé", "rafraîchissant", "secoué"] {
      interpretation.add(value, negated: false, vocabulary: vocabulary)
    }
    #expect(interpretation.flavors == [.bitter, .sour, .refreshing])
    #expect(interpretation.strengths == [.strong])
    #expect(interpretation.techniques == [.shake])
  }

  @Test func spotlightFindsFrenchNames() {
    let entity = RecipeEntity(Fixtures.recipe("iba.daiquiri"))
    // Tests run in English: the shown names are the English ones, nothing doubled.
    #expect(entity.otherIngredientNames.isEmpty)
    #expect(entity.aliases == Fixtures.recipe("iba.daiquiri").searchAliases())
  }
}
