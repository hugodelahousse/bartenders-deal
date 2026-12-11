import Foundation
import FoundationModels
import RecipeKit
import Testing

@testable import AppFeatures

/// `RecipeDraftParser` with the real on-device model. Opt-in (`scripts/test --model`): it takes
/// seconds and mostly tests the model. What it checks about our code (mapping the model's output,
/// assembling it) is covered without the model by `FreeformModelOutputTests` below and
/// `FreeformRecipeTests`. Runs only where Apple Intelligence is available (a device, or a simulator
/// on a Mac with it turned on); skipped elsewhere, and skipped mid-run when the model or its safety
/// guardrail can't run (see `parse(_:)`).
@MainActor
@Suite(
  .enabled(if: ProcessInfo.processInfo.environment["BD_MODEL_TESTS"] == "1"),
  .enabled(if: SystemLanguageModel.default.isAvailable))
struct FreeformModelTests {
  /// Parses with the real model, skipping the test (not failing it) when the environment can't
  /// generate. On the simulator the safety guardrail fails intermittently even though
  /// `availability` says `.available`: a `LanguageModelError` wrapping
  /// "com.apple.SensitiveContentAnalysisML error 15 … Simulator is not supported".
  private func parse(_ text: String) async throws -> ParsedRecipe {
    do {
      return try await RecipeDraftParser().parse(text)
    } catch {
      if let reason = Self.environmentalReason(error) {
        try Test.cancel("On-device model can't run here: \(reason)")
      }
      throw error
    }
  }

  /// Why `error` is the environment's (model assets, rate limits, the simulator's guardrail)
  /// rather than a parsing failure; `nil` for errors that should fail the test.
  nonisolated static func environmentalReason(_ error: any Error) -> String? {
    if let error = error as? LanguageModelSession.GenerationError {
      switch error {
      case .assetsUnavailable: return "model assets unavailable"
      case .rateLimited, .concurrentRequests: return "model busy"
      default: break
      }
    }
    #if targetEnvironment(simulator)
      if underlyingErrors(of: error as NSError).contains(where: {
        $0.domain == "com.apple.SensitiveContentAnalysisML"
      }) {
        return "the safety guardrail isn't supported on the simulator"
      }
    #endif
    return nil
  }

  /// `error` and every error under it (`NSUnderlyingErrorKey`, `NSMultipleUnderlyingErrorsKey`).
  nonisolated static func underlyingErrors(of error: NSError) -> [NSError] {
    let info = error.userInfo
    let children =
      [info[NSUnderlyingErrorKey] as? NSError].compactMap { $0 }
      + (info[NSMultipleUnderlyingErrorsKey] as? [NSError] ?? [])
    return [error] + children.flatMap { underlyingErrors(of: $0) }
  }

  @Test func readsTheIssueExample() async throws {
    let parsed = try await parse(
      "Manhattan. 2oz rye, 3/4 sweet vermouth, couple dashes angostura, stir, coupe, cherry")
    #expect(parsed.name == "Manhattan")
    #expect(
      parsed.ingredients.map(\.name) == ["Rye whiskey", "Sweet vermouth", "Angostura bitters"])
    #expect(parsed.ingredients.first?.amount == .ml(60))
    #expect(parsed.technique == .stir)
    #expect(parsed.glass == .cocktail)
  }

  @Test func readsProse() async throws {
    let parsed = try await parse(
      """
      For a daiquiri, shake two ounces of white rum with an ounce of fresh lime juice and \
      three quarters of an ounce of simple syrup, then strain it into a chilled coupe.
      """)
    #expect(parsed.ingredients.count == 3)
    #expect(parsed.ingredients.first?.amount == .ml(60))
    #expect(parsed.technique == .shake)
  }
}

/// The simulator's guardrail error is recognised as the environment's, other errors aren't.
@Test func guardrailErrorOnTheSimulatorIsEnvironmental() {
  let guardrail = NSError(
    domain: "FoundationModels.LanguageModelError", code: -1,
    userInfo: [
      NSMultipleUnderlyingErrorsKey: [
        NSError(domain: "com.apple.SensitiveContentAnalysisML", code: 15)
      ]
    ])
  #if targetEnvironment(simulator)
    #expect(FreeformModelTests.environmentalReason(guardrail) != nil)
  #else
    #expect(FreeformModelTests.environmentalReason(guardrail) == nil)
  #endif
  #expect(FreeformModelTests.environmentalReason(RecipeDraftParser.ParseError.nothingFound) == nil)
}

/// The model's half of `readsTheIssueExample` without the model: what it returns for the issue's
/// example (a `FreeformRecipe`), mapped to a sketch and assembled. Deterministic, runs everywhere.
@MainActor
struct FreeformModelOutputTests {
  static let issueExample =
    "Manhattan. 2oz rye, 3/4 sweet vermouth, couple dashes angostura, stir, coupe, cherry"

  @Test func readsTheIssueExample() {
    let output = FreeformRecipe(
      name: "Manhattan",
      ingredients: [
        .init(text: "2oz rye", ingredient: "rye whiskey"),
        .init(text: "3/4 sweet vermouth", ingredient: "sweet vermouth"),
        .init(text: "couple dashes angostura", ingredient: "angostura bitters"),
      ],
      garnishes: ["cherry"], steps: [], technique: .stir, glass: .cocktail, ice: .unstated)
    let sketch = output.sketch
    #expect(sketch.technique == .stir)
    #expect(sketch.glass == .cocktail)
    #expect(sketch.ice == nil)
    let parsed = RecipeAssembler(matcher: IngredientMatcher(catalog: Fixtures.catalog))
      .assemble(sketch, source: Self.issueExample)
    #expect(parsed.name == "Manhattan")
    #expect(
      parsed.ingredients.map(\.name) == ["Rye whiskey", "Sweet vermouth", "Angostura bitters"])
    #expect(parsed.ingredients.first?.amount == .ml(60))
    #expect(parsed.garnishes.map(\.name) == ["Cherry"])
    #expect(parsed.technique == .stir)
    #expect(parsed.glass == .cocktail)
  }

  /// "Unstated" choices map to nil (the text decides); stated ones map to the model's values.
  @Test func unstatedChoicesAreNil() {
    let output = FreeformRecipe(
      name: "", ingredients: [], garnishes: [], steps: [], technique: .unstated,
      glass: .unstated, ice: .crushed)
    #expect(output.sketch.name == nil)
    #expect(output.sketch.technique == nil)
    #expect(output.sketch.glass == nil)
    #expect(output.sketch.ice == .crushed)
  }
}

@MainActor
struct FreeformFallbackTests {
  @Test func unavailableParserThrowsWithAReason() async {
    let parser = RecipeDraftParser.heuristicOnly(unavailableReason: "No model here.")
    #expect(parser.availability == .unavailable("No model here."))
  }
}
