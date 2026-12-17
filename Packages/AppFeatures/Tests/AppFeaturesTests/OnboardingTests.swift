import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// The first-run onboarding (#157): once per device, over the user's own bar, never taking away
/// what they had.
@MainActor
@Suite struct OnboardingTests {
  let recipes = Fixtures.library.recipes

  func model(bar: Set<IngredientKey> = [], loved: Set<RecipeID> = []) -> OnboardingModel {
    OnboardingModel(
      bar: MyBarModel(recipes: recipes, bar: bar), favorites: Fixtures.makeBook(Array(loved)))
  }

  func defaults() -> UserDefaults {
    let name = "tests.onboarding.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
  }

  @Test func showsOnceThenNever() {
    let defaults = defaults()
    #expect(OnboardingGate(defaults: defaults).isNeeded)
    OnboardingGate(defaults: defaults).complete()
    #expect(!OnboardingGate(defaults: defaults).isNeeded)
  }

  /// Existing users get it too: the gate is the flag, not an empty bar.
  @Test func existingUsersGetItOverTheirBar() {
    #expect(OnboardingGate(defaults: defaults()).isNeeded)
    let model = model(bar: .homeBar, loved: ["iba.negroni"])
    #expect(model.bar.bar == .homeBar)
    #expect(model.canMake > 0)
    #expect(model.favorites.contains("iba.negroni"))
  }

  @Test func startingOutFillsRecipes() {
    let model = model()
    #expect(model.canMake == 0)
    model.toggle(.startingOut)
    #expect(model.has(.startingOut))
    // Enough for a full first screen of Recipes.
    #expect(model.canMake >= 8)
  }

  @Test func takingAKitOutKeepsWhatOtherKitsNeed() {
    let model = model()
    model.toggle(.startingOut)
    model.toggle(.sours)
    model.toggle(.sours)
    #expect(!model.has(.sours))
    #expect(model.has(.startingOut))
    #expect(!model.bar.contains("tequila"))
  }

  @Test func takingAKitOutNeverRemovesWhatWasThereBefore() {
    let model = model(bar: ["tequila", "campari"])
    model.toggle(.sours)
    model.toggle(.sours)
    #expect(model.bar.contains("tequila"))
    #expect(model.bar.contains("campari"))
    #expect(!model.bar.contains("eggs"))
  }

  @Test func kitsOnlyUseKnownBottles() {
    let vocabulary = BundledIngredientCatalog.shared.vocabulary
    let keys = StarterKit.all.flatMap(\.keys) + OnboardingModel.shelves.flatMap(\.keys)
    for key in keys {
      #expect(vocabulary.info(key) != nil, "\(key.rawValue)")
    }
  }

  @Test func moreBottlesLeavesOutTheCommonOnes() {
    let model = model()
    let common = Set(OnboardingModel.shelves.flatMap(\.keys))
    let more = model.moreShelves.flatMap(\.keys)
    #expect(!more.isEmpty)
    #expect(common.isDisjoint(with: more))
  }

  @Test func tasteIsWordsOnceSomethingIsLoved() {
    let model = model()
    #expect(model.taste == nil)
    model.favorites.toggle("iba.negroni")
    model.favorites.toggle("iba.old-fashioned")
    let taste = model.taste ?? ""
    #expect(!taste.isEmpty)
    #expect(!taste.contains("%"))
  }
}
