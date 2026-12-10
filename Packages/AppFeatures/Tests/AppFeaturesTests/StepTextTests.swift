import RecipeKit
import SwiftUI
import Testing

@testable import AppFeatures

/// Inline quantities in method steps (#123, journey 3).
@MainActor
struct StepTextTests {
  private func steps(
    _ id: RecipeID, servings: Int = 1, unit: VolumeUnit = .ml
  ) -> [String] {
    StepText.parts(Fixtures.recipe(id), servings: servings, volumeUnit: unit).map(StepText.plain)
  }

  @Test func measuredIngredientsLeadWithTheirQuantity() {
    #expect(steps("iba.negroni")[1] == "Pour in the 30 ml gin, 30 ml Campari and 30 ml vermouth.")
  }

  @Test func quantitiesFollowServingsAndUnit() {
    #expect(
      steps("iba.negroni", servings: 2, unit: .oz)[1]
        == "Pour in the 2 oz gin, 2 oz Campari and 2 oz vermouth.")
  }

  @Test func untaggedStepsAndGarnishesAreUnchanged() {
    let negroni = steps("iba.negroni")
    #expect(negroni[0] == "Fill a chilled old fashioned glass with ice.")
    #expect(negroni[3] == "Garnish with orange slice.")
  }

  @Test func countsReadAsSpoken() {
    #expect(steps("iba.gin-basil-smash")[0].contains("and 10 basil leaves to a shaker"))
    #expect(steps("iba.caipirinha")[0].hasPrefix("Put the 1 lime and 4 tsp sugar"))
    #expect(steps("common.whiskey-smash")[0].hasPrefix("Muddle the 3 lemon wedges"))
    #expect(steps("iba.mojito")[0].hasPrefix("Lightly press the 6 mint sprigs"))
  }

  @Test func vagueAmountsKeepTheStepsOwnWords() {
    #expect(steps("iba.americano")[2] == "Finish with a splash of soda and stir gently.")
  }

  @Test func aQuantityShowsAtTheFirstMentionOnly() {
    let oldFashioned = steps("iba.old-fashioned")
    #expect(oldFashioned[0].hasPrefix("Put the 1 sugar cube in"))
    #expect(oldFashioned[1] == "Muddle until the sugar dissolves.")
  }

  @Test func noTagMarkupLeaks() {
    for recipe in Fixtures.library.recipes {
      let parts = StepText.parts(recipe, servings: 1, volumeUnit: .ml)
      for step in parts.map(StepText.plain) {
        #expect(!step.contains("{") && !step.contains("}"), "\(recipe.id): \(step)")
      }
    }
  }

  @Test func inlineMethodStep() {
    let recipe = Fixtures.recipe("iba.zombie")
    let parts = StepText.parts(recipe, servings: 1, volumeUnit: .ml)[0]
    let step = MethodStepRow(number: 1, spoken: StepText.plain(parts)) {
      InlineStepText(parts: parts)
    }
    .padding(.horizontal, Theme.Space.textInset)
    .frame(width: 402)
    .background(Color.dsBackground)
    .lowLightTheme()
    renderSnapshot(
      of: step,
      as: .image(
        precision: 0.99, perceptualPrecision: 0.98, layout: .sizeThatFits,
        traits: .init(userInterfaceStyle: .dark)))
  }
}
