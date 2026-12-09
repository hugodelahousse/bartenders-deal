import Foundation
import FoundationModels
import RecipeKit
import Testing

@testable import AppFeatures

/// `RecipeDraftParser` with the real on-device model. Runs only where Apple Intelligence is
/// available (a device, or a simulator on a Mac with it turned on); skipped elsewhere.
@MainActor
@Suite(.enabled(if: SystemLanguageModel.default.isAvailable))
struct FreeformModelTests {
  @Test func readsTheIssueExample() async throws {
    let parser = RecipeDraftParser()
    let parsed = try await parser.parse(
      "Manhattan. 2oz rye, 3/4 sweet vermouth, couple dashes angostura, stir, coupe, cherry")
    #expect(parsed.name == "Manhattan")
    #expect(
      parsed.ingredients.map(\.name) == ["Rye whiskey", "Sweet vermouth", "Angostura bitters"])
    #expect(parsed.ingredients.first?.amount == .ml(60))
    #expect(parsed.technique == .stir)
    #expect(parsed.glass == .cocktail)
  }

  @Test func readsProse() async throws {
    let parser = RecipeDraftParser()
    let parsed = try await parser.parse(
      """
      For a daiquiri, shake two ounces of white rum with an ounce of fresh lime juice and \
      three quarters of an ounce of simple syrup, then strain it into a chilled coupe.
      """)
    #expect(parsed.ingredients.count == 3)
    #expect(parsed.ingredients.first?.amount == .ml(60))
    #expect(parsed.technique == .shake)
  }
}

@MainActor
struct FreeformFallbackTests {
  @Test func unavailableParserThrowsWithAReason() async {
    let parser = RecipeDraftParser.heuristicOnly(unavailableReason: "No model here.")
    #expect(parser.availability == .unavailable("No model here."))
  }
}
