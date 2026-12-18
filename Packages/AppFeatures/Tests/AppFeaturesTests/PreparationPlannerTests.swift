import Foundation
import FoundationModels
import RecipeKit
import Testing

@testable import AppFeatures

@MainActor
@Suite struct PreparationPlannerTests {
  static var highball: Recipe {
    var r = Recipe.newUserRecipe()
    r.name = "Rum highball"
    r.glass = .highball
    r.ice = .pebble
    r.ingredients = [
      .init(name: "Aged rum", amount: .ml(45)), .init(name: "Lime juice", amount: .ml(20)),
      .init(name: "Ginger beer", amount: .ml(30)), .init(name: "Grenadine", amount: .ml(5)),
      .init(name: "Mint sprig", isGarnish: true),
    ]
    r.steps = [
      "Into your Boston go the rum and citrus, along with a handful of ice.",
      "Put the lid on and give it hell for ten seconds.",
      "Send it through a Hawthorne into a Collins full of nuggets.",
      "Lengthen with the fizzy stuff.",
      "Let the grenadine sink. Don't stir.",
      "A mint bouquet to finish.",
    ]
    return r
  }

  static func checkHighball(_ recipe: Recipe, hints: PreparationPlanner.Hints) {
    let plan = MakeItPlan(recipe, hints: hints)
    let steps = recipe.steps.indices.map { DrinkStep(recipe, index: $0, preparation: plan.method) }
    #expect(steps[0].loadShaker && steps[0].addMixingIce)
    #expect(steps[0].pours.map(\.name) == ["Aged rum", "Lime juice"])
    #expect(steps[1].shake && !steps[1].addMixingIce)
    #expect(StepTimer.seconds(recipe, step: 1, method: plan.method) == 10)
    #expect(steps[2].transfer && steps[2].dropIce)
    #expect(steps[3].pours.first?.name == "Ginger beer" && steps[3].pours.first?.bottle != nil)
    #expect(!steps[4].stir && !steps[4].shake && steps[4].endFill == 1)
    #expect(steps[5].garnish)
  }

  @Test func onlyUnresolvedQuestionsReachTheModel() async throws {
    let r = Self.highball
    let hints = try await PreparationPlanner.resolve(r) { q in
      if q.prompt.contains("Ginger beer") {
        #expect(q.choices == [r.steps[3]])
        return r.steps[3]
      }
      if q.prompt.contains("Lime juice") { return r.steps[0] }
      if q.prompt.contains("lid") { return "shake the closed tins" }
      if q.prompt.contains("Hawthorne") {
        return "strain or pour the prepared drink into a serving glass"
      }
      if q.prompt.contains("fizzy") { return "add ingredients to the glass" }
      if q.prompt.contains("bouquet") { return "garnish the drink" }
      Issue.record("Asked for an already explicit step")
      return nil
    }
    Self.checkHighball(r, hints: hints)
    #expect(!DrinkStep(r, index: 1).shake)
    #expect(r.steps[1] == "Put the lid on and give it hell for ten seconds.")
  }

  @Test func explicitInstructionsAndCatalogStayDeterministic() async throws {
    for r in [Fixtures.wholeShebang, Fixtures.recipe("iba.mojito")] {
      let hints = try await PreparationPlanner.resolve(r) { _ in
        Issue.record("Unnecessary generation")
        return nil
      }
      #expect(hints.isEmpty)
    }
  }

  @Test func unknownAnswersAndInvalidDestinationsAreDiscarded() async throws {
    var recipe = Self.highball
    recipe.ingredients = [.init(name: "Rum", amount: .ml(45))]
    recipe.steps = ["Give it a whirl.", "Add the rum.", "Don't shake.", "Carry on."]
    let hints = try await PreparationPlanner.resolve(recipe) { q in
      #expect(!q.prompt.contains("Don't"))
      return q.prompt.contains("whirl") ? "transfer a prepared mixture into a shaker" : "unlisted"
    }
    #expect(hints.isEmpty)
  }

  @Test func ambiguousShakesKeepCarbonatedMixersOutOfTheTin() async throws {
    var r = Self.highball
    r.steps = ["Shake with ice.", "Strain.", "Lengthen with the fizzy stuff."]
    let fallback = DrinkStep(r, index: 0)
    #expect(!fallback.pours.contains { $0.name == "Ginger beer" })
    r.technique = .build
    r.steps = ["Add the rum and ginger beer.", "Give it a whirl."]
    let hints = try await PreparationPlanner.resolve(r) { _ in "shake the closed tins" }
    #expect(!PreparationMethod(r, hints: hints).steps[1].shake)
  }

  @Test func offlineAndFailuresKeepTheRules() async {
    let offline = PreparationPlanner(available: { false }) { _ in
      Issue.record("Unavailable model was called")
      return nil
    }
    let unavailable = await offline.plan(for: Self.highball)
    #expect(unavailable == nil)
    let broken = PreparationPlanner { _ in throw CancellationError() }
    let failed = await broken.plan(for: Self.highball)
    #expect(failed == nil)
  }

  @Test func cachedHintsAreLocalAndInvalidatedByEdits() async {
    var r = Recipe.newUserRecipe()
    r.steps = ["Give the sealed tins a workout."]
    let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    let writer = PreparationPlanner(directory: url) { _ in "shake the closed tins" }
    let original = await writer.plan(for: r)
    #expect(original?.method.steps.first?.shake == true)
    let reader = PreparationPlanner(directory: url) { _ in "stir with a spoon" }
    let cached = await reader.plan(for: r)
    #expect(cached?.method.steps.first?.shake == true)
    r.steps = ["Take the barspoon for a few laps."]
    let edited = await reader.plan(for: r)
    #expect(edited?.method.steps.first?.stir == true)
  }
}

@MainActor
@Suite(
  .enabled(if: ProcessInfo.processInfo.environment["BD_MODEL_TESTS"] == "1"),
  .enabled(if: SystemLanguageModel.default.isAvailable))
struct PreparationModelTests {
  @Test func colloquialHighball() async throws {
    let r = PreparationPlannerTests.highball
    let hints = try await read(r)
    PreparationPlannerTests.checkHighball(r, hints: hints)
  }

  @Test func doubleShakeAndBitters() async throws {
    var r = Recipe.newUserRecipe()
    r.ice = .none
    r.glass = .cocktail
    r.ingredients = [
      .init(name: "Gin", amount: .ml(45)), .init(name: "Lemon juice", amount: .ml(20)),
      .init(name: "Simple syrup", amount: .ml(15)), .init(name: "Egg white", amount: .ml(20)),
      .init(name: "Angostura bitters", isGarnish: true),
    ]
    r.steps = [
      "Combine the gin, lemon, sweetener and egg white in the bottom half of a Boston.",
      "Seal the tins and give them a vigorous workout, dry.",
      "Now throw in a handful of cubes and repeat until frosty.",
      "Pass it through a Hawthorne into your waiting coupe.",
      "Paint three little freckles of Angostura on the white cap.",
    ]
    let hints = try await read(r)
    let method = PreparationMethod(r, hints: hints)
    let steps = r.steps.indices.map { DrinkStep(r, index: $0, preparation: method) }
    #expect(steps[0].pours.count == 4 && steps[0].loadShaker)
    #expect(steps[1].shake && !steps[1].addMixingIce)
    #expect(steps[2].shake && steps[2].addMixingIce)
    #expect(steps[3].transfer && !steps[3].ice)
    #expect(steps[4].foamBitters && steps[4].pours.isEmpty)
  }

  private func read(_ recipe: Recipe) async throws -> PreparationPlanner.Hints {
    do {
      return try await PreparationPlanner.resolve(recipe) { try await $0.read() }
    } catch {
      if let reason = FreeformModelTests.environmentalReason(error) {
        try Test.cancel(Comment(rawValue: reason))
      }
      throw error
    }
  }
}
