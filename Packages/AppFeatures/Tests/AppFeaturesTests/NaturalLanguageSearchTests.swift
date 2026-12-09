import RecipeKit
import Testing

@testable import AppFeatures

struct SentenceDetectorTests {
  @Test(arguments: [
    ("something bitter and stirred with gin", true),
    ("what can I make with rum and lime that isn't too sweet?", true),
    ("a refreshing drink for summer", true),
    ("rum and lime", true),
    ("anything with mezcal?", true),
    ("strong whiskey drink no egg", true),
    ("lime", false),
    ("negroni", false),
    ("gin campari", false),
    ("dry martini", false),
    ("bitter gin stirred", false),
    ("", false),
    ("   ", false),
  ])
  func detects(_ text: String, isSentence: Bool) {
    #expect(SentenceDetector.isSentence(text) == isSentence)
  }
}

@MainActor
struct SearchInterpretationTests {
  let vocabulary = IngredientVocabulary(recipes: Fixtures.library.recipes)
  let items = Fixtures.library.recipes.map(BrowseItem.init)

  @Test func dropsValuesOutsideTheVocabularies() {
    let interpretation = SearchInterpretation(
      spirits: ["gin", "moonshine"], flavors: ["bitter", "umami"],
      techniques: ["stir", "shaken", "thrown"],
      ingredients: ["Limes", "unicorn tears", "gin"], vocabulary: vocabulary)
    #expect(interpretation.spirits == [.gin])
    #expect(interpretation.flavors == [.bitter])
    #expect(interpretation.techniques == [.stir, .shake])  // "shaken" is a synonym
    // "Limes" is singularized; "gin" restates the spirit; unknown ingredients are dropped.
    #expect(interpretation.ingredients == ["lime"])
  }

  @Test func avoidingWhatYouAskForIsDropped() {
    let interpretation = SearchInterpretation(
      flavors: ["sweet"], avoidedFlavors: ["sweet", "creamy"], ingredients: ["mint"],
      avoidedIngredients: ["mint", "egg"], vocabulary: vocabulary)
    #expect(interpretation.avoidedFlavors == [.creamy])
    #expect(interpretation.avoidedIngredients == ["egg"])
  }

  @Test func filtersAndRanks() {
    let rumLimeNotSweet = SearchInterpretation(
      spirits: ["rum"], avoidedFlavors: ["sweet"], ingredients: ["lime"], vocabulary: vocabulary)
    let results = BrowseQuery(text: "x", interpretation: rumLimeNotSweet).apply(to: items)
    #expect(!results.isEmpty)
    for item in results {
      #expect(item.recipe.tags.baseSpirits.contains(.rum))
      #expect(!item.recipe.tags.flavors.contains(.sweet))
      #expect(item.hasIngredient("lime"))
    }

    let flavors = SearchInterpretation(flavors: ["bitter", "herbal"], vocabulary: vocabulary)
    let ranked = BrowseQuery(text: "x", interpretation: flavors).apply(to: items)
    let scores = ranked.map(flavors.score)
    #expect(scores == scores.sorted(by: >))
  }

  @Test(arguments: [
    ("what can I make with rum and lime that isn't too sweet?", ["Rum", "Lime"]),
    ("fruitless tequila cocktail without triple sec", ["Tequila", "No triple sec"]),
    ("strong whiskey drink, no egg", ["Whiskey", "Strong", "No egg"]),
    ("something shaken with fresh lemon", ["Lemon", "Shaken"]),
    ("a sour with egg white", ["Egg white"]),
    ("i want a nice drink", []),
  ])
  func mentionsInTheText(_ text: String, chips: [String]) {
    var interpretation = SearchInterpretation()
    interpretation.addMentions(in: text, vocabulary: vocabulary)
    #expect(interpretation.chips.map(\.title) == chips)
  }

  @Test func modelValuesAreFiledByVocabulary() {
    var interpretation = SearchInterpretation()
    interpretation.add("spiritForward", negated: false, vocabulary: vocabulary)  // camelCase echo
    interpretation.add("bubbles", negated: false, vocabulary: vocabulary)  // said technique
    interpretation.add("cocktail glass", negated: false, vocabulary: vocabulary)
    interpretation.add("strong", negated: true, vocabulary: vocabulary)
    #expect(interpretation.flavors == [.spiritForward, .sparkling])
    #expect(interpretation.glasses == [.cocktail])
    #expect(interpretation.strengths == [.light, .medium])
  }

  @Test func chipsCanBeRemoved() {
    var interpretation = SearchInterpretation.ginBitterStirred
    #expect(interpretation.chips.map(\.title) == ["Gin", "Bitter", "Stirred"])
    interpretation.remove(.technique(.stir))
    #expect(interpretation.chips.map(\.title) == ["Gin", "Bitter"])
  }
}

/// Answers from a table, instantly.
@MainActor
final class StubInterpreter: SearchInterpreter {
  var isAvailable = true
  var answers: [String: SearchInterpretation] = [:]
  private(set) var requests: [String] = []

  func prepare() {}
  func interpret(_ text: String, vocabulary: IngredientVocabulary) async throws
    -> SearchInterpretation?
  {
    requests.append(text)
    return answers[text]
  }
}

@MainActor
struct BrowseModelInterpretationTests {
  let sentence = "something bitter and stirred with gin"

  func model(_ stub: StubInterpreter) -> BrowseModel {
    stub.answers[sentence] = .ginBitterStirred
    return BrowseModel(recipes: Fixtures.library.recipes, interpreter: stub)
  }

  @Test func sentencesAreInterpreted() async {
    let stub = StubInterpreter()
    let model = model(stub)
    model.query.text = sentence
    #expect(model.isInterpreting)
    await model.settle()
    #expect(!model.isInterpreting)
    #expect(model.query.interpretation == .ginBitterStirred)
    #expect(!model.results.isEmpty)
    #expect(model.results.allSatisfy { $0.recipe.tags.baseSpirits.contains(.gin) })
  }

  @Test func keywordsAndNamesNeverCallTheModel() async {
    let stub = StubInterpreter()
    let model = model(stub)
    for text in ["lime", "gin campari", "between the sheets"] {
      model.query.text = text
      #expect(!model.isInterpreting)
      await model.settle()
      #expect(model.query.interpretation == nil)
    }
    #expect(stub.requests.isEmpty)
  }

  @Test func unavailableModelFallsBackToKeywords() async {
    let stub = StubInterpreter()
    stub.isAvailable = false
    let model = model(stub)
    model.query.text = sentence
    await model.settle()
    #expect(stub.requests.isEmpty)
    #expect(model.query.interpretation == nil)
    #expect(model.results.isEmpty)  // plain keyword search finds nothing for a sentence
  }

  @Test func whatTheTextNamesIsUsedWhenTheModelHasNothing() async {
    let stub = StubInterpreter()
    let model = model(stub)
    model.query.text = "something with campari but not a negroni"
    await model.settle()
    #expect(stub.requests.count == 1)
    #expect(model.query.interpretation?.chips.map(\.title) == ["Campari"])
    #expect(model.results.contains { $0.recipe.name == "Negroni" })
  }

  @Test func searchAsKeywordsAndRemovingChips() async {
    let stub = StubInterpreter()
    let model = model(stub)
    model.query.text = sentence
    await model.settle()
    model.remove(.flavor(.bitter))
    #expect(model.query.interpretation?.chips.count == 2)
    model.useKeywords()
    #expect(model.query.interpretation == nil)
    #expect(model.query.text == sentence)
    // Editing the text interprets again.
    model.query.text = sentence + " please"
    #expect(model.isInterpreting)
  }

  @Test func editingTheTextDropsTheOldInterpretation() async {
    let stub = StubInterpreter()
    let model = model(stub)
    model.query.text = sentence
    await model.settle()
    model.query.text = "lime"
    #expect(model.query.interpretation == nil)
    #expect(model.results.allSatisfy { $0.hasIngredient("lime") || $0.match(["lime"]) != nil })
  }
}
