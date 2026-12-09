import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// Manual eval of the on-device model: ~15 sentences with the filters we'd expect. Not a pass/fail
/// test (the model's output varies by OS build); it writes a Markdown table of what the model
/// returned, how long it took and how many drinks it left.
///
///     TEST_RUNNER_BD_EVAL=1 TEST_RUNNER_BD_EVAL_OUT=$PWD/artifacts/eval.md \
///       scripts/test --sim-only --only AppFeaturesTests/SearchModelEval
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["BD_EVAL"] != nil))
struct SearchModelEval {
  static let cases: [(String, String)] = [
    ("something bitter and stirred with gin", "Gin · Bitter · Stirred"),
    ("what can I make with rum and lime that isn't too sweet?", "Rum · Lime · Not sweet"),
    ("a light refreshing drink with bubbles", "Refreshing · Sparkling · Light"),
    ("creamy dessert cocktail with coffee", "Creamy · Coffee"),
    ("strong whiskey drink, no egg", "Whiskey · Strong · No egg"),
    ("something tropical with rum and pineapple", "Rum · Pineapple · Tropical"),
    ("I want a smoky mezcal drink", "Mezcal · Smoky"),
    ("a sour with egg white", "Egg white · Sour"),
    ("what can I make with vodka and cranberry?", "Vodka · Cranberry"),
    ("spirit forward stirred drink with rye", "Rye · Spirit-forward · Stirred"),
    ("something with mint that is not too strong", "Mint · Light/Medium"),
    ("a herbal drink with chartreuse", "Chartreuse · Herbal"),
    ("fruity tequila cocktail without triple sec", "Tequila · Fruity · No triple sec"),
    ("a classic brandy drink served in a cocktail glass", "Brandy · Cocktail glass"),
    ("something with campari but not a negroni", "Campari"),
    ("what's a good shaken gin drink with lemon?", "Gin · Lemon · Shaken"),
  ]

  @Test func run() async throws {
    let interpreter = OnDeviceSearchInterpreter()
    let available = interpreter.isAvailable
    var lines = [
      "Model available: \(available)", "",
      "| Sentence | Expected | Model | ms | Drinks |", "|---|---|---|---|---|",
    ]
    let recipes = Fixtures.library.recipes
    let vocabulary = IngredientVocabulary(recipes: recipes)
    let items = recipes.map(BrowseItem.init)
    if available {
      interpreter.prepare()
      try await Task.sleep(for: .seconds(2))
      for (sentence, expected) in Self.cases {
        let start = ContinuousClock.now
        let result: String
        var count = "–"
        do {
          let raw = try await interpreter.generate(sentence)
          let interpretation = raw.interpretation(request: sentence, vocabulary: vocabulary)
          lines.append("<!-- \(raw.criteria.map { "\($0.kind) \($0.value) '\($0.quote)'" }) -->")
          if !interpretation.isEmpty {
            result = interpretation.chips.map(\.title).joined(separator: " · ")
            count =
              "\(BrowseQuery(text: sentence, interpretation: interpretation).apply(to: items).count)"
          } else {
            result = "(nil)"
          }
        } catch {
          var quick = SearchInterpretation()
          quick.addMentions(in: sentence, vocabulary: vocabulary)
          result =
            "model error (\(error)); from the text: "
            + quick.chips.map(\.title).joined(separator: " · ")
          count = "\(BrowseQuery(text: sentence, interpretation: quick).apply(to: items).count)"
        }
        let ms =
          (ContinuousClock.now - start).components.attoseconds / 1_000_000_000_000_000
          + (ContinuousClock.now - start).components.seconds * 1000
        lines.append("| \(sentence) | \(expected) | \(result) | \(ms) | \(count) |")
      }
    }
    let report = lines.joined(separator: "\n")
    print(report)
    if let out = ProcessInfo.processInfo.environment["BD_EVAL_OUT"] {
      try report.write(toFile: out, atomically: true, encoding: .utf8)
    }
  }
}
