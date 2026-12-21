import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// Siri & Shortcuts logic (#106), without Siri: name resolution, what-can-I-make answers, how-to
/// text and bar edits.
@MainActor
@Suite struct SiriTests {
  let recipes = Fixtures.library.recipes

  // MARK: Resolution by name

  @Test(arguments: [
    ("negroni", "iba.negroni"),
    ("the Negroni", "iba.negroni"),
    ("a negroni cocktail", "iba.negroni"),
    ("bees knees", "iba.bees-knees"),
    ("gin and tonic", "common.gin-and-tonic"),
    ("Pina colada", "iba.pina-colada"),
  ])
  func recipeResolvesBySpokenName(_ spoken: String, _ id: RecipeID) {
    let match = RecipeEntityQuery.entities(matching: spoken, in: recipes).first
    #expect(match?.id == id)
  }

  @Test(arguments: [
    ("an Aperol Spritz", "iba.spritz"), ("rum and coke", "iba.cuba-libre"),
    ("martini", "iba.dry-martini"), ("Hemingway Daiquiri", "iba.hemingway-special"),
    ("daiquiri", "iba.daiquiri"),
  ])
  func recipeResolvesByAlias(_ spoken: String, _ id: RecipeID) {
    #expect(RecipeEntityQuery.entities(matching: spoken, in: recipes).first?.id == id)
  }

  @Test func entityCarriesItsAliases() throws {
    let spritz = try #require(recipes.first { $0.id == "iba.spritz" })
    let entity = RecipeEntity(spritz)
    #expect(entity.displayRepresentation.synonyms.count == spritz.aliases?.count)
    #expect(entity.attributeSet.alternateNames == spritz.aliases)
  }

  @Test func exactNameRanksBeforeLongerNames() {
    let ids = RecipeEntityQuery.entities(matching: "negroni", in: recipes).map(\.id)
    #expect(ids.first == "iba.negroni")
    #expect(ids.contains("common.negroni-sbagliato"))
  }

  @Test func recipeEntitiesCoverIBACommonAndUserRecipes() {
    let mine = Fixtures.myLibrary.recipes
    let ids = ["iba.negroni", "common.gin-and-tonic", "user.sample"]
    #expect(RecipeEntityQuery.entities(for: ids, in: mine).map(\.id) == ids)
    #expect(RecipeEntityQuery.entities(matching: "nothing like this", in: mine).isEmpty)
  }

  @Test(arguments: [
    ("Cointreau", "orange-liqueur"),
    ("campari", "campari"),
    ("London dry gin", "gin"),
    ("aperol", "aperol"),
    ("the Aperol", "aperol"),
  ])
  func ingredientResolvesByNameOrAlias(_ spoken: String, _ key: String) {
    #expect(IngredientEntityQuery.entities(matching: spoken, in: recipes).first?.id == key)
  }

  @Test func barResolvesBySpokenName() {
    let bars = BarStore.threeBars()
    #expect(BarEntityQuery.entities(matching: "stevens", in: bars).first?.name == "Steven's")
    #expect(BarEntityQuery.entities(matching: "the cabin", in: bars).first?.name == "Cabin")
    #expect(BarEntityQuery.all(in: bars).filter(\.isCurrent).map(\.name) == ["Home"])
  }

  // MARK: What can I make?

  @Test func whatCanIMakeListsMakeableDrinks() throws {
    let answer = SiriAnswers.WhatCanIMake(barName: "Home", recipes: recipes, bar: .homeBar)
    #expect(answer.canMake.count > 3)
    #expect(answer.missingOne.isEmpty)
    let first = try #require(answer.canMake.first)
    #expect(answer.dialog.hasPrefix("At Home you can make \(answer.canMake.count) drinks"))
    #expect(answer.dialog.contains(first.name))
  }

  @Test func whatCanIMakeOffersDrinksOneIngredientAway() throws {
    let answer = SiriAnswers.WhatCanIMake(
      barName: "Cabin", recipes: recipes, bar: ["gin", "sweet-vermouth"])
    #expect(answer.canMake.isEmpty)
    let negroni = try #require(answer.missingOne.first { $0.recipe.id == "iba.negroni" })
    #expect(negroni.missing == "Campari")
    #expect(answer.dialog.hasPrefix("Nothing yet at Cabin, but"))
    #expect(answer.dialog.contains("one ingredient away"))
  }

  @Test func whatCanIMakeWithAnEmptyBar() {
    let answer = SiriAnswers.WhatCanIMake(barName: "Home", recipes: recipes, bar: [])
    #expect(answer.canMake.isEmpty)
    #expect(
      answer.dialog == "There's nothing you can make at Home yet. Add a few bottles in Ingredients."
    )
  }

  @Test func whatCanIMakeOneDrink() {
    let negroni = Fixtures.recipe("iba.negroni")
    let answer = SiriAnswers.WhatCanIMake(
      barName: "Home", recipes: [negroni], bar: ["gin", "campari", "sweet-vermouth", "orange"])
    #expect(answer.dialog == "At Home you can make one drink: the Negroni.")
  }

  // MARK: How do I make X?

  @Test func howToReadsIngredientsMethodAndGlass() {
    let text = SiriAnswers.howTo(Fixtures.recipe("iba.negroni"), volumeUnit: .ml)
    #expect(text.hasPrefix("For a Negroni, you need 30 ml Gin, 30 ml Campari and 30 ml"))
    #expect(text.hasSuffix("Built, served in a rocks glass, garnished with an orange slice."))
  }

  @Test func listJoinsWithAnd() {
    #expect(SiriAnswers.list(["a"]) == "a")
    #expect(SiriAnswers.list(["a", "b"]) == "a and b")
    #expect(SiriAnswers.list(["a", "b", "c"]) == "a, b and c")
  }

  // MARK: Bar edits

  @Test func addingToTheCurrentBarSaysWhatItUnlocks() {
    var saved: [BarStore.Snapshot] = []
    let bars = BarStore(home: ["gin", "sweet-vermouth", "orange"], save: { saved.append($0) })
    let edit = SiriAnswers.edit(.add, "campari", in: bars, recipes: recipes)
    #expect(bars.current.ingredients.contains("campari"))
    #expect(!edit.wasNoOp)
    #expect(edit.drinkDelta >= 1)
    #expect(edit.dialog.hasPrefix("Added Campari to Home."))
    #expect(saved.last?.bars[0].ingredients.contains("campari") == true)
  }

  @Test func removingFromANamedBarLeavesTheCurrentOneAlone() {
    let bars = BarStore.threeBars()
    let stevens = bars.bars[1]
    let edit = SiriAnswers.edit(.remove, "campari", in: bars, barID: stevens.id, recipes: recipes)
    #expect(!bars.bars[1].ingredients.contains("campari"))
    #expect(bars.current.ingredients.contains("campari"))
    #expect(bars.currentID == bars.bars[0].id)
    #expect(edit.dialog.hasPrefix("Removed Campari from Steven's."))
  }

  @Test func noOpEditsSaySo() {
    let bars = BarStore(home: ["gin"])
    #expect(
      SiriAnswers.edit(.add, "gin", in: bars, recipes: recipes).dialog == "Gin is already in Home.")
    #expect(
      SiriAnswers.edit(.remove, "campari", in: bars, recipes: recipes).dialog
        == "Campari wasn't in Home.")
  }

  // MARK: Add a recipe by voice

  @Test func dictationFillsTheDraftWithTheParser() async throws {
    let draft = try await RecipeDraft.filling(
      "Negroni: 30 ml gin, 30 ml Campari, 30 ml sweet vermouth, stir, rocks, orange peel",
      with: .heuristicOnly(), fallbackWhenNothingFound: true)
    #expect(
      draft.ingredients.map(\.name).contains { $0.localizedCaseInsensitiveContains("campari") })
    #expect(draft.mode == .new)
  }

  @Test func withoutAppleIntelligenceTheDictationGoesInTheDescription() async throws {
    let text = "equal parts gin campari and vermouth"
    let draft = try await RecipeDraft.filling(
      text, with: .heuristicOnly(unavailableReason: "No Apple Intelligence."),
      fallbackWhenNothingFound: true)
    #expect(draft.summary == text)
    #expect(draft.notice?.hasPrefix("No Apple Intelligence.") == true)
  }
}

/// `AppServices.entitiesDidChange()` resends Siri's parameters and Spotlight's index only when
/// these change.
@MainActor @Suite struct EntityFingerprintTests {
  let recipes = Array(Fixtures.library.recipes.prefix(5))
  let home = Bar(name: "Home", emoji: "🏠", ingredients: ["gin"])

  @Test func stableForTheSameEntities() {
    #expect(EntityFingerprint.spotlight(recipes) == EntityFingerprint.spotlight(recipes))
    #expect(
      EntityFingerprint.shortcuts(recipes, bars: [home], currentBar: home.id)
        == EntityFingerprint.shortcuts(recipes, bars: [home], currentBar: home.id))
  }

  @Test func whatABarHoldsDoesNotChangeThePhrases() {
    var stocked = home
    stocked.ingredients = ["gin", "campari", "sweet-vermouth"]
    #expect(
      EntityFingerprint.shortcuts(recipes, bars: [home], currentBar: home.id)
        == EntityFingerprint.shortcuts(recipes, bars: [stocked], currentBar: home.id))
  }

  @Test func namesChangeThem() {
    var renamed = recipes
    renamed[0].name += " (mine)"
    #expect(EntityFingerprint.spotlight(recipes) != EntityFingerprint.spotlight(renamed))
    #expect(
      EntityFingerprint.shortcuts(recipes, bars: [home], currentBar: home.id)
        != EntityFingerprint.shortcuts(renamed, bars: [home], currentBar: home.id))
    var bar = home
    bar.name = "Cabin"
    #expect(
      EntityFingerprint.shortcuts(recipes, bars: [home], currentBar: home.id)
        != EntityFingerprint.shortcuts(recipes, bars: [bar], currentBar: home.id))
  }

  @Test func aliasesChangeThem() {
    var changed = recipes
    changed[0].aliases = ["Another Name"]
    #expect(EntityFingerprint.spotlight(recipes) != EntityFingerprint.spotlight(changed))
    #expect(
      EntityFingerprint.shortcuts(recipes, bars: [home], currentBar: home.id)
        != EntityFingerprint.shortcuts(changed, bars: [home], currentBar: home.id))
  }

  @Test func aNewBuildChangesThem() {
    #expect(
      EntityFingerprint.hash([["a"]], build: "1") != EntityFingerprint.hash([["a"]], build: "2"))
  }
}
