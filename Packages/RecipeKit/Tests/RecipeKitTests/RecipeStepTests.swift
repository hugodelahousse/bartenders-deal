import Testing

@testable import RecipeKit

struct RecipeStepTests {
  private let recipe: Recipe

  init() throws {
    recipe = try #require(SeedCatalog.bundled().recipes.first { $0.id == "iba.negroni" })
  }

  @Test func parsesPlainTextAndMultipleTags() {
    #expect(recipe.stepSegments("") == [])
    #expect(recipe.stepSegments("Stir well.") == [.text("Stir well.")])
    #expect(
      recipe.stepSegments("Stir {0:gin}, {1:Campari} and {2:sweet vermouth}.") == [
        .text("Stir "), .ingredient(index: 0, text: "gin"), .text(", "),
        .ingredient(index: 1, text: "Campari"), .text(" and "),
        .ingredient(index: 2, text: "sweet vermouth"), .text("."),
      ])
  }

  @Test func invalidIndicesAndBracesArePlainText() {
    var recipe = recipe
    recipe.steps = [
      "Stir {40:gin} and {-1:vermouth}.",
      "Add {oops:Campari} and stir}.",
      "Add {0:gin.",
      "Stir {gently.",
      "Add {0:gin} and {1:Campari}.",
    ]
    #expect(recipe.stepSegments(recipe.steps[0]) == [.text("Stir gin and vermouth.")])
    #expect(recipe.stepSegments(recipe.steps[2]) == [.text("Add gin.")])
    #expect(
      recipe.plainTextSteps == [
        "Stir gin and vermouth.", "Add Campari and stir.", "Add gin.", "Stir gently.",
        "Add gin and Campari.",
      ])
  }

  @Test func taggedStepsPreserveStepOrderAndGarnishLabels() {
    var recipe = recipe
    recipe.steps = ["Stir {0:dry gin}.", "Garnish with an {3:orange wheel}."]
    #expect(
      recipe.taggedSteps == [
        [.text("Stir "), .ingredient(index: 0, text: "dry gin"), .text(".")],
        [.text("Garnish with an "), .ingredient(index: 3, text: "orange wheel"), .text(".")],
      ])
  }
}
