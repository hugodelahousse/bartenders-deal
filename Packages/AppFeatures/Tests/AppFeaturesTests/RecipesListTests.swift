import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// Journey 1: the Recipes list's ranking, groups and moods.
@MainActor
@Suite struct RecipesListTests {
  let recipes = Fixtures.library.recipes

  var model: MyBarModel { MyBarModel(recipes: recipes, bar: Fixtures.homeBar) }

  @Test func feedbackMovesADrinkUp() {
    let model = model
    let canMake = model.results.canMake
    let base = TasteSignals.gather(
      made: nil, favorites: [], canMake: canMake.map(\.id))
    var loved = base
    loved["iba.negroni", default: []].append(.again)
    let before = model.ranked(canMake, signals: base).map(\.id)
    let after = model.ranked(canMake, signals: loved).map(\.id)
    // "Again" on a Negroni puts it on top; its near neighbours make room for range below it.
    #expect(after.first == "iba.negroni")
    #expect(before.first != "iba.negroni")
    #expect(Set(after) == Set(before))
  }

  @Test func theTopHasRange() throws {
    let model = model
    let canMake = model.results.canMake
    let ranked = model.ranked(
      canMake,
      signals: TasteSignals.gather(
        made: nil, favorites: [], canMake: canMake.map(\.id)))
    // The home bar makes mostly sours; the first few still aren't all sours.
    let headlines = ranked.prefix(4).compactMap { model.tastes[$0.id]?.headline().first }
    #expect(Set(headlines).count > 1, "\(ranked.prefix(4).map(\.id))")
  }

  @Test func oneAwayGroupsByWhatYouBuy() {
    let model = MyBarModel(recipes: recipes, bar: ["gin", "campari", "sweet-vermouth"])
    let groups = RecipesView.groups(model.results.missingOne)
    #expect(!groups.isEmpty)
    for group in groups {
      #expect(
        group.matches.allSatisfy { $0.missing[0].purchaseKey == group.requirement.purchaseKey })
    }
    let counts = groups.map(\.matches.count)
    #expect(counts == counts.sorted(by: >))
  }

  @Test func moods() throws {
    let model = model
    let negroni = Fixtures.recipe("iba.negroni")
    #expect(RecipesView.Mood.bitter.admits(negroni, taste: model.tastes[negroni.id]))
    #expect(!RecipesView.Mood.sour.admits(negroni, taste: model.tastes[negroni.id]))
    let daiquiri = Fixtures.recipe("iba.daiquiri")
    #expect(RecipesView.Mood.sour.admits(daiquiri, taste: model.tastes[daiquiri.id]))
    #expect(RecipesView.Mood.any.admits(daiquiri, taste: nil))
    // Favorites is a mood too: only the drinks you hearted, whatever they taste of.
    let favorites: Set<RecipeID> = ["iba.negroni"]
    #expect(RecipesView.Mood.favorites.admits(negroni, taste: nil, favorites: favorites))
    #expect(!RecipesView.Mood.favorites.admits(daiquiri, taste: nil, favorites: favorites))
  }

  /// An empty bar offers the two kits that stand on their own, each making something, smallest
  /// first, with well-known drinks named first.
  @Test func emptyBarOffersKitsThatMakeDrinks() {
    let offers = RecipesView.kits(MyBarModel(recipes: recipes))
    #expect(offers.map(\.kit) == [.startingOut, .homeBar])
    #expect(offers.allSatisfy { !$0.drinks.isEmpty })
    #expect(offers[0].drinks.count < offers[1].drinks.count)
    #expect(offers[0].drinks.first?.id == "iba.daiquiri")
    #expect(RecipesView.makes(["A", "B", "C", "D"]) == "Makes A, B and 2 more")
  }

  /// Basil alone is far from every drink: Recipes shows popular drinks, not a blank page.
  @Test func aFirstIngredientOutOfReachOfEveryDrink() {
    #expect(
      RecipesView.nothingInReach(MyBarModel(recipes: recipes, bar: ["basil"]).results))
    #expect(!RecipesView.nothingInReach(model.results))
  }

  @Test func effortIsMinutes() {
    #expect(Effort.minutes(Fixtures.recipe("common.gin-and-tonic")) == 1)
    #expect(Effort.minutes(Fixtures.recipe("iba.negroni")) >= 1)
    #expect(
      Effort.minutes(Fixtures.recipe("iba.zombie"))
        > Effort.minutes(Fixtures.recipe("iba.daiquiri")))
  }
}
