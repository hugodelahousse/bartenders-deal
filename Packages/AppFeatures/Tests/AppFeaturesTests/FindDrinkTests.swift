import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// Journey 2: a search result and a recipe page say whether the current bar makes the drink.
@MainActor
@Suite struct FindDrinkTests {
  /// The home bar without tonic, which would stand in for the Americano's soda.
  let model = MyBarModel(
    recipes: Fixtures.library.recipes, bar: Fixtures.homeBar.subtracting(["tonic-water"]))

  func match(_ id: String) throws -> BarMatch {
    try #require(model.match(for: RecipeID(id)))
  }

  @Test func resultLinesSayWhatsMissing() throws {
    #expect(try CoverageText.resultLine(for: match("iba.negroni"), barIsEmpty: false) == "Can make")
    #expect(
      try CoverageText.resultLine(for: match("iba.manhattan"), barIsEmpty: false)
        == "Can make with a substitute")
    #expect(
      try CoverageText.resultLine(for: match("iba.americano"), barIsEmpty: false)
        == "Missing: Soda water")
  }

  @Test func anEmptyBarSaysNothing() throws {
    #expect(try CoverageText.resultLine(for: match("iba.americano"), barIsEmpty: true) == nil)
  }

  @Test func pageStatusNamesTheBarOrTheSwap() throws {
    #expect(
      try CoverageText.status(for: match("iba.negroni"), barName: "Home").spoken
        == "Can make it at Home")
    let manhattan = try CoverageText.status(for: match("iba.manhattan"), barName: "Home").spoken
    #expect(manhattan.hasPrefix("Can make it with"))
    #expect(manhattan.localizedCaseInsensitiveContains("bourbon"))
  }

  @Test func matchFollowsTheBar() throws {
    #expect(try match("iba.americano").canMake == false)
    model.toggle("soda-water")
    #expect(try match("iba.americano").canMake)
  }
}
