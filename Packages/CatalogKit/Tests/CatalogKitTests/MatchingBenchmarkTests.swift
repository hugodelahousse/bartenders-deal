import Foundation
import Testing

@testable import CatalogKit

/// Times the engine on the full bundled library and on a 1,000-recipe library (the seeds
/// repeated with fresh ids), the way the app uses it: prepare once, then match every recipe on
/// each bar change. Prints the numbers; the bounds are loose so a debug build on a busy machine
/// passes, and only catch accidental quadratic behaviour.
@Suite("Matching benchmark", .serialized)
struct MatchingBenchmarkTests {
  let graph = IngredientGraph.bundled

  static let bars: [Set<IngredientKey>] = [
    [],
    [
      "gin", "vodka", "white-rum", "bourbon", "campari", "sweet-vermouth", "dry-vermouth",
      "orange-liqueur", "angostura", "sugar", "lemon", "lime", "orange", "mint", "eggs",
    ],
    Set(IngredientGraph.bundled.vocabulary.ingredients.filter(\.listed).map(\.id)),
  ]

  func time(_ work: () -> Void, runs: Int) -> Duration {
    work()  // warm up
    let clock = ContinuousClock()
    let start = clock.now
    for _ in 0..<runs { work() }
    return (clock.now - start) / runs
  }

  func ms(_ duration: Duration) -> String {
    let ms =
      Double(duration.components.attoseconds) / 1e15 + Double(duration.components.seconds) * 1000
    return String(format: "%.3f ms", ms)
  }

  func library(size: Int) throws -> [SeedData.Recipe] {
    let seeds = try SeedData.library()
    return (0..<size).map { i in
      var recipe = seeds[i % seeds.count]
      recipe.id += ".\(i)"
      return recipe
    }
  }

  @Test(arguments: [146, 1000])
  func matchesTheLibrary(size: Int) throws {
    let recipes = try library(size: size)
    var prepared: [PreparedRecipe] = []
    let prepare = time(
      { prepared = recipes.map { graph.prepare(id: $0.id, lines: $0.lines) } }, runs: 5)
    let index = RecipeIndex(graph: graph, recipes: prepared)
    var results: [Duration] = []
    for bar in Self.bars {
      results.append(time({ _ = index.matches(for: bar) }, runs: 20))
    }
    let unlocks = time(
      { _ = index.improvements(adding: "aperol", to: Self.bars[1]) }, runs: 20)
    print(
      "Matching \(size) recipes: prepare \(ms(prepare)), match (empty / home / full bar) "
        + results.map(ms).joined(separator: " / ") + ", unlocks \(ms(unlocks))")
    // Loose ceilings (debug build): 1,000 recipes must match in well under a frame budget's worth
    // of milliseconds per 100 recipes.
    let ceiling = Duration.milliseconds(size / 4)
    for result in results { #expect(result < ceiling, "match took \(result)") }
    #expect(unlocks < ceiling)
  }

  @Test func buildsTheGraphQuickly() throws {
    let vocabulary = try IngredientVocabulary.bundled()
    let relationships = try Relationships.bundled()
    let build = time(
      { _ = try? IngredientGraph(vocabulary: vocabulary, relationships: relationships) }, runs: 10)
    let load = time(
      {
        _ = try? IngredientVocabulary.bundled(); _ = try? Relationships.bundled()
      }, runs: 10)
    print("Ingredient graph: load JSON \(ms(load)), build \(ms(build))")
    #expect(build + load < .milliseconds(100))
  }
}
