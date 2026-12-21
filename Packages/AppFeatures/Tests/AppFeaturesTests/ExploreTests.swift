import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// Journey 6: Explore in the Search tab, plain-language taste search, "Like this, but…".
@MainActor
@Suite struct ExploreTests {
  let recipes = Fixtures.library.recipes
  var model: MyBarModel { MyBarModel(recipes: recipes, bar: Fixtures.homeBar) }

  func explore(_ model: MyBarModel, loved: Set<RecipeID> = []) -> Explore {
    ExploreSource(model: model, madeDrinks: nil).explore(favorites: loved)
  }

  @Test func dayOneWorksFromTheBarAlone() {
    let explore = explore(model)
    #expect(explore.taste != nil)
    #expect(!explore.profile.isConfident)
    #expect(explore.starters.count >= 8)
  }

  @Test func lovingDrinksSharpensIt() throws {
    let model = model
    let loved: Set<RecipeID> = ["iba.negroni", "iba.paper-plane", "common.old-pal"]
    let explore = explore(model, loved: loved)
    #expect(explore.profile.isConfident)
    #expect(!explore.youdLike.isEmpty)
    #expect(explore.youdLike.allSatisfy { !loved.contains($0.id) })
    // A bitter palate is offered bitter drinks first.
    let first = try #require(explore.youdLike.first)
    #expect((explore.tastes[first.id]?[.bitter] ?? 0) >= 0.5)
  }

  @Test func buyNextUnlocksDrinksYoudLike() throws {
    let model = model
    let explore = explore(model, loved: ["iba.negroni", "iba.paper-plane", "common.old-pal"])
    let missingOne = Set(model.results.missingOne.map(\.id))
    let bottle = try #require(explore.buyNext.first)
    #expect(bottle.drinks.allSatisfy { missingOne.contains($0.id) })
    #expect(explore.buyNext.count <= 4)
    // A bitter palate's first bottle leads with a bitter drink, whatever unlocks most.
    let lead = try #require(bottle.drinks.first)
    #expect((explore.tastes[lead.id]?[.bitter] ?? 0) >= 0.5)
  }

  @Test func theStarterRowStaysWhileYouTap() {
    let model = model
    #expect(explore(model).showsStarters(favorites: []))
    let two: Set<RecipeID> = ["iba.negroni", "iba.daiquiri"]
    let afterTwo = explore(model, loved: two)
    #expect(afterTwo.profile.isConfident)
    #expect(afterTwo.showsStarters(favorites: two))
    let five: Set<RecipeID> = Set(Explore.starterIDs.prefix(5))
    #expect(!explore(model, loved: five).showsStarters(favorites: five))
  }

  /// Once you've chosen drinks, "Your taste" is about them, not everything the bar makes.
  @Test func yourTasteFollowsYourChoices() throws {
    let model = model
    let bitter = try #require(explore(model, loved: ["iba.negroni", "common.old-pal"]).taste)
    let dayOne = try #require(explore(model).taste)
    #expect(bitter[.bitter] > dayOne[.bitter] + 0.3)
  }

  @Test func unlocksReadsShort() {
    #expect(ExploreSections.unlocks(["Paloma"]) == "Unlocks Paloma")
    #expect(ExploreSections.unlocks(["Paloma", "Americano"]) == "Unlocks Paloma and Americano")
    #expect(ExploreSections.unlocks(["A", "B", "C", "D"]) == "Unlocks A, B and 2 more")
  }

  @Test func searchReadsTaste() {
    let browse = BrowseModel(recipes: recipes)
    browse.tastes = model.tastes
    browse.query.text = "like a negroni but lighter"
    #expect(browse.tasteQuery?.anchor == "iba.negroni")
    #expect(browse.results.contains { $0.id == "iba.americano" })
    #expect(!browse.results.contains { $0.id == "iba.negroni" })
    #expect(browse.tasteNotes["iba.americano"]?.hasPrefix("Lighter") == true)

    browse.query.text = "negroni"
    #expect(browse.tasteQuery == nil)
    #expect(browse.results.first?.id == "iba.negroni")
  }

  /// "Like a Negroni but lighter" leads with drinks made like one (Campari, vermouth), not with
  /// every bitter highball.
  @Test func likeANegroniStaysInTheFamily() throws {
    let browse = BrowseModel(recipes: recipes)
    browse.tastes = model.tastes
    browse.query.text = "like a negroni but lighter"
    let top = browse.results.prefix(4).map(\.id)
    #expect(top.first == "iba.americano")
    #expect(Set(top).isSuperset(of: ["common.negroni-sbagliato", "common.campari-soda"]))
    let ids = browse.results.map(\.id)
    let spritz = try #require(ids.firstIndex(of: "iba.spritz"))
    let tonic = try #require(ids.firstIndex(of: "common.gin-and-tonic"))
    #expect(spritz < tonic)
    if let vodkaTonic = ids.firstIndex(of: "common.vodka-tonic") { #expect(vodkaTonic > 4) }
  }

  @Test func kinshipWeighsTellingBottles() {
    let kinship = DrinkKinship(recipes: recipes)
    let americano = kinship.kinship(of: "iba.americano", to: "iba.negroni")
    let tonic = kinship.kinship(of: "common.gin-and-tonic", to: "iba.negroni")
    let spritz = kinship.kinship(of: "iba.spritz", to: "iba.negroni")
    #expect(americano > 0.6)
    #expect(spritz > tonic)  // Aperol is Campari's family; gin is everywhere
    #expect(kinship.kinship(of: "iba.negroni", to: "iba.negroni") == 1)
  }

  @Test func keywordsWinWhenAsked() {
    let browse = BrowseModel(recipes: recipes)
    browse.tastes = model.tastes
    browse.query.text = "bitter and boozy"
    #expect(browse.tasteQuery != nil)
    browse.useKeywords()
    #expect(browse.tasteQuery == nil)
    #expect(browse.tasteNotes.isEmpty)
  }

  @Test func theLibraryHasNoTasteSearch() {
    let browse = BrowseModel(recipes: recipes)
    browse.query.text = "like a negroni but lighter"
    #expect(browse.tasteQuery == nil)
  }

  @Test func notesLeadWithWhatWasAsked() {
    let negroni = Taste([.bitter: 1, .sweet: 0.67, .boozy: 0.67])
    let lighter = Taste([.bitter: 1, .sweet: 0.67, .boozy: 0.33, .herbal: 0.4])
    #expect(
      BrowseModel.tasteNote(lighter, anchor: negroni, shifts: [.boozy: .less])
        == "Lighter · more herbal")
    #expect(BrowseModel.tasteNote(negroni, anchor: negroni, shifts: [:]) == nil)
  }

  /// VoiceOver says "None" only for a bar that shows no length (#234).
  @Test func tasteBarsSayWhatTheyShow() {
    #expect(TasteBars.spoken(0) == "None")
    #expect(TasteBars.spoken(0.01) == "None")
    #expect(TasteBars.spoken(0.05) == "A little")
    #expect(TasteBars.spoken(0.16) == "A little")
    // The levels a drink's taste is entered in keep the editor's words.
    let levels = RecipeTaste.levels.map { Double($0) / Double(RecipeTaste.levels.upperBound) }
    #expect(levels.map(TasteBars.spoken) == ["None", "A little", "Clearly", "A lot"])
  }

  @Test func likeThisButMovesAwayFromTheDrink() throws {
    let negroni = try #require(DrinkTaste.taste(of: Fixtures.recipe("iba.negroni")))
    #expect(LikeThisBut.shifts(for: negroni) == ["lighter", "drier", "less bitter"])
    let daiquiri = try #require(DrinkTaste.taste(of: Fixtures.recipe("iba.daiquiri")))
    #expect(LikeThisBut.shifts(for: daiquiri) == ["lighter", "sweeter", "less sour"])
    // Every shift is one the search understands.
    for shift in LikeThisBut.shifts(for: negroni) + LikeThisBut.shifts(for: daiquiri) {
      let names = ["iba.negroni": ["Negroni"]]
      #expect(TasteQuery.parse("like Negroni but \(shift)", names: names)?.shifts.count == 1)
    }
  }

  @Test func favoritesToggle() {
    let favorites = Fixtures.makeBook(["iba.negroni"])
    #expect(favorites.contains("iba.negroni"))
    favorites.toggle("iba.negroni")
    favorites.toggle("iba.daiquiri")
    #expect(favorites.ids == ["iba.daiquiri"])
  }

  /// Hearts from before Favorites (on the device only) join the synced favorites, once.
  @Test func oldHeartsMoveIntoFavorites() {
    let name = "tests.lovedDrinks.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    defaults.set(["iba.negroni", "iba.daiquiri"], forKey: LovedDrinksMigration.storageKey)
    let favorites = Fixtures.makeBook(["iba.negroni"])
    LovedDrinksMigration.run(defaults: defaults, into: favorites)
    #expect(favorites.ids == ["iba.negroni", "iba.daiquiri"])
    #expect(defaults.object(forKey: LovedDrinksMigration.storageKey) == nil)
    favorites.remove("iba.daiquiri")
    LovedDrinksMigration.run(defaults: defaults, into: favorites)
    #expect(!favorites.contains("iba.daiquiri"))
  }
}
