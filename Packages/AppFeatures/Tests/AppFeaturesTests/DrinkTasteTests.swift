import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// The taste model on the real library: does it read like the drinks people know?
@MainActor
@Suite struct DrinkTasteTests {
  let tastes = DrinkTaste.tastes(of: Fixtures.library.recipes)

  func taste(_ id: RecipeID) throws -> Taste { try #require(tastes[id]) }

  @Test func everySeedDrinkHasATaste() {
    let missing = Fixtures.library.recipes.map(\.id).filter { tastes[$0] == nil }
    #expect(missing.isEmpty)
  }

  @Test func classicsReadLikeThemselves() throws {
    #expect(try taste("iba.negroni").headline().contains(.bitter))
    #expect(try taste("iba.daiquiri").headline().contains(.sour))
    #expect(try taste("iba.dry-martini").headline().first == .boozy)
    #expect(try taste("iba.pina-colada").headline().allSatisfy { [.sweet, .fruity].contains($0) })
    #expect(try taste("iba.spritz")[.boozy] < taste("iba.negroni")[.boozy] - 0.3)
    #expect(try taste("iba.old-fashioned")[.boozy] > taste("iba.mojito")[.boozy])
  }

  /// Curated tastes read the way people describe the drinks, several profiles at once: a Gin &
  /// Tonic is bitter and sweet.
  @Test func spotChecksReadLikeTheDrinks() throws {
    let expected: [String: [TasteAxis]] = [
      "common.gin-and-tonic": [.bitter, .sweet],
      "iba.americano": [.bitter, .sweet],
      "iba.moscow-mule": [.herbal, .sweet],
      "iba.paloma": [.sour, .fruity],
      "iba.cuba-libre": [.sweet, .sour],
      "iba.negroni": [.bitter, .sweet],
      "iba.daiquiri": [.sour, .boozy],
      "iba.dry-martini": [.boozy, .herbal],
      "iba.pina-colada": [.fruity, .sweet],
    ]
    for (id, axes) in expected {
      #expect(try taste(id).headline() == axes, "\(id)")
    }
  }

  @Test func theRecipesTasteWinsOverTheEstimate() throws {
    var recipe = try #require(Fixtures.recipe("common.gin-and-tonic"))
    recipe.taste = RecipeTaste([.sour: 3])
    #expect(DrinkTaste.taste(of: recipe)?.headline() == [.sour])
    recipe.taste = nil
    // Without one, the estimate: sodas count as only mildly sweet, so tonic reads bitter.
    #expect(DrinkTaste.taste(of: recipe)?.headline().first == .bitter)
  }

  @Test func estimatesRoundToLevels() {
    let taste = RecipeTaste(Taste([.bitter: 0.7, .sweet: 0.3, .sour: 0.1]))
    #expect(taste[.bitter] == 2 && taste[.sweet] == 1 && taste[.sour] == 0)
  }

  @Test func axesUseTheirRange() {
    // Calibrated on the seed: each axis has drinks near the top and near the bottom.
    for axis in TasteAxis.allCases {
      let values = tastes.values.map { $0[axis] }
      #expect(values.max()! > 0.8, "\(axis)")
      #expect(values.min()! < 0.15, "\(axis)")
    }
  }

  @Test func likeANegroniButLighter() throws {
    let names = Dictionary(uniqueKeysWithValues: Fixtures.library.recipes.map { ($0.id, $0.name) })
    let query = try #require(
      TasteQuery.parse("Something like a Negroni, but lighter", names: names))
    #expect(query.anchor == "iba.negroni")
    let results = query.rank(tastes, limit: 5)
    #expect(results.contains("iba.americano"), "\(results)")
    for id in results { #expect(try taste(id)[.boozy] < taste("iba.negroni")[.boozy]) }
  }

  @Test func aDaiquiriLoverGetsSours() throws {
    let profile = TasteProfile(signals: ["iba.daiquiri": [.loved]], tastes: tastes)
    let suggestions = profile.suggestions(from: tastes, limit: 5)
    #expect(!suggestions.isEmpty)
    for id in suggestions { #expect(try taste(id)[.sour] > 0.4, "\(id)") }
  }

  @Test func signalsFromWhatYouDid() {
    let defaults = UserDefaults(suiteName: "tests.tasteSignals")!
    defaults.removePersistentDomain(forName: "tests.tasteSignals")
    let made = MadeDrinks(defaults: defaults)
    made.recordMade("iba.negroni")
    made.setFeedback(.again, for: "iba.negroni")
    made.recordMade("iba.mojito")
    let signals = TasteSignals.gather(
      made: made, saved: ["iba.daiquiri"], loved: ["iba.sidecar"], canMake: ["iba.negroni"])
    #expect(signals["iba.negroni"] == [.canMake, .made(count: 1), .again])
    #expect(signals["iba.mojito"] == [.made(count: 1)])
    #expect(signals["iba.daiquiri"] == [.saved])
    #expect(signals["iba.sidecar"] == [.loved])
  }

  @Test func amountsWithoutAVolume() {
    #expect(DrinkTaste.millilitres(.measured(Measure(2, .dash))) == 1.6)
    #expect(DrinkTaste.millilitres(.measured(Measure(1, .piece))) == 25)
    #expect(DrinkTaste.millilitres(.approximate(.topUp)) == 60)
    #expect(DrinkTaste.millilitres(.approximate(.few, unit: .dash)) == 2.4000000000000004)
    #expect(DrinkTaste.millilitres(nil) == nil)
  }
}
