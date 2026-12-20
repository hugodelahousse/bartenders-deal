import MakeItKit
import RecipeKit
import Testing

@testable import AppFeatures

@MainActor
struct RecipeQuantitiesTests {
  @Test func brambleUsesTwoOuncesOfGinPerServing() {
    let recipe = Fixtures.recipe("iba.bramble")
    func amounts(_ servings: Int, _ unit: VolumeUnit) -> [String] {
      let quantities = RecipeQuantities(recipe, servings: servings, volumeUnit: unit)
      return recipe.mixIngredients.map { quantities[$0].text }
    }
    #expect(amounts(1, .oz) == ["2 oz", "1 oz", "½ oz", "½ oz"])
    #expect(amounts(2, .oz) == ["4 oz", "2 oz", "1 oz", "1 oz"])
    #expect(amounts(3, .oz) == ["6 oz", "3 oz", "1½ oz", "1¾ oz"])
    #expect(amounts(1, .ml) == ["50 ml", "25 ml", "12.5 ml", "15 ml"])
  }

  @Test func highballMixersAreFlexibleWithAScaledGuide() {
    let recipe = Fixtures.recipe("common.gin-and-tonic")
    let gin = recipe.ingredients[0]
    let tonic = recipe.ingredients[1]
    let single = RecipeQuantities(recipe, volumeUnit: .oz)
    #expect(single[gin].text == "2 oz")
    #expect(single[tonic].text == "Top up")
    #expect(single[tonic].topUpGuide == "6 oz")
    let double = RecipeQuantities(recipe, servings: 2, volumeUnit: .oz)
    #expect(double[gin].text == "4 oz")
    #expect(double[tonic].topUpGuide == "12 oz")
    let metric = RecipeQuantities(recipe, volumeUnit: .ml)
    #expect(metric[gin].text == "50 ml")
    #expect(metric[tonic].text == "150 ml")
    let step = StepText.plain(StepText.parts(recipe, quantities: single)[1])
    #expect(step.contains("2 oz gin, then the tonic water (about 6 oz)"))
    #expect(MakeItActivityAttributes(recipe: recipe, volumeUnit: .oz).steps[1].plain == step)
    #expect(SiriAnswers.howTo(recipe, volumeUnit: .oz).contains("about 6 oz Tonic water to top up"))
    let shared = ShareContent.recipe(recipe, volumeUnit: .oz)
    #expect(shared.plainText.contains("Top up with Tonic water (about 6 oz)"))
    #expect(shared.preview.sections[0].lines[1].contains("About 6 oz"))
    #expect(shared.payload.recipes[0].ingredients == recipe.ingredients)
  }

  @Test func anchorsUseIngredientRolesRegardlessOfOrder() {
    var sidecar = Fixtures.recipe("iba.sidecar")
    sidecar.ingredients.reverse()
    let amounts = RecipeQuantities(sidecar, volumeUnit: .oz)
    #expect(sidecar.mixIngredients.map { amounts[$0].text } == ["¾ oz", "¾ oz", "1½ oz"])
    let negroni = Fixtures.recipe("iba.negroni")
    let equal = RecipeQuantities(negroni, volumeUnit: .oz)
    #expect(negroni.mixIngredients.allSatisfy { equal[$0].text == "1 oz" })
    var custom = Fixtures.recipe("iba.bramble")
    custom.ingredients[0].amount = .measured(Measure(1.75, .oz))
    #expect(RecipeQuantities(custom, volumeUnit: .oz)[custom.ingredients[0]].text == "1¾ oz")
  }

  @Test func keepSplitJuicesAndFloatsMeasured() {
    for id in ["common.bay-breeze", "iba.dark-n-stormy"] {
      let recipe = Fixtures.recipe(id)
      let quantities = RecipeQuantities(recipe, volumeUnit: .oz)
      #expect(recipe.mixIngredients.allSatisfy { quantities[$0].topUpGuide == nil })
    }
  }

  @Test func samePoursInInstructionsSiriAndShares() {
    let recipe = Fixtures.recipe("iba.bramble")
    let steps = StepText.parts(recipe, servings: 1, volumeUnit: .oz).map(StepText.plain)
    #expect(steps[0] == "Shake the 2 oz gin, 1 oz lemon and ½ oz syrup with ice.")
    #expect(steps[2].contains("½ oz crème de mûre"))
    #expect(MakeItActivityAttributes(recipe: recipe, volumeUnit: .oz).steps.map(\.plain) == steps)
    let shared = ShareContent.recipe(recipe, volumeUnit: .oz)
    let expected = [
      "2 oz Gin", "1 oz Fresh lemon juice", "½ oz Simple syrup", "½ oz Crème de mûre",
    ]
    #expect(shared.preview.sections[0].lines == expected)
    #expect(shared.cacheKey != ShareContent.recipe(recipe, volumeUnit: .ml).cacheKey)
    for line in expected {
      #expect(shared.plainText.contains(line))
      #expect(SiriAnswers.howTo(recipe, volumeUnit: .oz).contains(line))
    }
    #expect(shared.payload.recipes[0].ingredients == recipe.ingredients)
  }

  @Test func onlyFixedRequiredPoursAffectBalance() {
    var recipe = Fixtures.recipe("iba.bramble")
    let extras: [RecipeIngredient] = [
      .init(name: "Sparkling wine", amount: .ml(50), isOptional: true),
      .init(name: "Rinse", amount: .ml(2), isGarnish: true),
      .init(name: "Water", amount: .measured(.init(15, upTo: 30, .ml))),
      .init(name: "Sugar", amount: .measured(.init(2, .teaspoon))),
      .init(name: "Bitters", amount: .measured(.init(2, .dash))),
      .init(name: "Soda", amount: .approximate(.topUp)),
    ]
    recipe.ingredients += extras
    let quantities = RecipeQuantities(recipe, volumeUnit: .oz)
    #expect(quantities[recipe.ingredients[0]].text == "2 oz")
    #expect(
      extras.map { quantities[$0].text } == [
        "1¾ oz", "⅛ oz", "½–1 oz", "2 tsp", "2 dashes", "Top up",
      ])
  }

  @Test func equalPartsStayEqualEvenWhenQuarterOuncesCannotFit() {
    let recipe = Fixtures.recipe("iba.grasshopper")
    let one = RecipeQuantities(recipe, volumeUnit: .oz)
    let two = RecipeQuantities(recipe, servings: 2, volumeUnit: .oz)
    for item in recipe.mixIngredients {
      #expect(one[item].text == "20 ml")
      #expect(two[item].text == "1¼ oz")
    }
  }

  /// Check what actually prints, including tiny pours and the fallback, at every stepper size.
  @Test func catalogPoursStayWithinBudget() throws {
    for recipe in Fixtures.library.recipes {
      for servings in 1...12 {
        let quantities = RecipeQuantities(recipe, servings: servings, volumeUnit: .oz)
        var total = 0.0
        var shown = 0.0
        for ingredient in recipe.mixIngredients where !ingredient.isOptional {
          guard let measure = ingredient.amount?.measure, measure.upTo == nil,
            measure.followsVolumeUnit(for: ingredient.name), let ml = measure.millilitres
          else { continue }
          let q = quantities[ingredient]
          let text = q.topUpGuide ?? q.text
          let value = try #require(QuantityText.parse(String(text.prefix { $0 != " " }))?.value)
          let original = ml * Double(servings)
          let actual: Double
          switch text.split(separator: " ").last {
          case "oz":
            let marks = q.topUpGuide == nil ? 4.0 : 2.0
            #expect((value * marks).rounded() == value * marks)
            actual = value * MeasureUnit.millilitresPerOunce
          case "tsp":
            #expect(value == 1 || value == 2)
            actual = value * 5
          default:
            #expect(q.unit == "ml" && recipe.id == "iba.grasshopper" && servings == 1)
            actual = value
          }
          #expect(abs(actual - original) <= original * 0.2, "\(recipe.id) · \(ingredient.name)")
          total += original
          shown += actual
        }
        let difference = abs(shown - total)
        #expect(difference <= total * 0.2, "\(recipe.id) ×\(servings)")
      }
    }
  }
}
