import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// Journey 1: the Recipes list's ranking, groups, moods and shopping list.
@MainActor
@Suite struct RecipesListTests {
  let recipes = Fixtures.library.recipes

  var model: MyBarModel { MyBarModel(recipes: recipes, bar: Fixtures.homeBar) }

  @Test func feedbackMovesADrinkUp() {
    let model = model
    let canMake = model.results.canMake
    let base = TasteSignals.gather(
      made: nil, saved: [], loved: [], canMake: canMake.map(\.id))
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
        made: nil, saved: [], loved: [], canMake: canMake.map(\.id)))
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
  }

  @Test func effortIsMinutes() {
    #expect(Effort.minutes(Fixtures.recipe("common.gin-and-tonic")) == 1)
    #expect(Effort.minutes(Fixtures.recipe("iba.negroni")) >= 1)
    #expect(
      Effort.minutes(Fixtures.recipe("iba.zombie"))
        > Effort.minutes(Fixtures.recipe("iba.daiquiri")))
  }

  @Test func shoppingListKeepsOrderAndSaves() {
    let name = "tests.shoppingList"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    let list = ShoppingList(defaults: defaults)
    list.add("soda-water")
    list.add("lime")
    list.add("soda-water")
    #expect(list.items == ["soda-water", "lime"])
    list.toggle("soda-water")
    #expect(list.items == ["lime"])
    #expect(ShoppingList(defaults: defaults).items == ["lime"])
  }
}
