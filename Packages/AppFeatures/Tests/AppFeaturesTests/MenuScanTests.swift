import Foundation
import RecipeKit
import Testing
import UIKit

@testable import AppFeatures

@Suite struct MenuScanTests {
  private func fixture(_ filename: String) throws -> String {
    let url = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "Menu").appending(path: filename)
    return try String(contentsOf: url, encoding: .utf8)
  }

  /// The actual iOS Vision observations, with the original normalized bounding boxes.
  @Test func recordedMenu() throws {
    let lines = try fixture("Vision.txt").split(separator: "\n").map { row in
      let fields = row.split(separator: " ", maxSplits: 4)
      let box = fields.prefix(4).compactMap { Double($0) }
      try #require(box.count == 4 && fields.count == 5)
      return ScanText(
        String(fields[4]), CGRect(x: box[0], y: box[1], width: box[2], height: box[3]))
    }
    try evaluate(MenuReader.drinks(in: lines.reversed()))
  }

  /// Rerun from the original JPEG with no fixture substituted for Vision.
  /// TEST_RUNNER_BD_MENU_PHOTO=/path/to/image.jpg TEST_RUNNER_BD_EVAL_OUT="$PWD/artifacts/menu.md" \
  ///   scripts/test --sim-only --only AppFeaturesTests/MenuScanTests
  @Test(.enabled(if: ProcessInfo.processInfo.environment["BD_MENU_PHOTO"] != nil))
  func photo() async throws {
    let env = ProcessInfo.processInfo.environment
    let path = try #require(env["BD_MENU_PHOTO"])
    let image = try #require(UIImage(contentsOfFile: path))
    let result = try await MenuReader.scan(image)
    for drink in result.drinks { #expect(drink.excerpt(from: result.photo) != nil) }
    try evaluate(result.drinks, report: env["BD_EVAL_OUT"])
  }

  private func evaluate(_ drinks: [MenuDrink], report: String? = nil) throws {
    let specs = try fixture("Peacekeeper.md").components(separatedBy: "\n## ").dropFirst()
      .dropLast()
    var remaining = drinks
    var output = [
      "# Menu photo evaluation", "",
      """
      Each draft serves one. The references are reconstructions based on this same menu.
      The comparison allows ±30% or 5 ml, whichever is larger, and one unit for counts.
      Rum covers aged rum. Pairing allows one misread letter after removing punctuation
      and spaces. Exact names are scored separately. Method compares the technique.
      The steps are included for review.
      """,
      "",
    ]
    var extras = 0
    var exact = 0, hits = 0, total = 0, doses = 0, methods = 0, glasses = 0, ice = 0
    for spec in specs {
      let lines = spec.components(separatedBy: "\n")
      try #require(lines.count >= 4)
      let name = lines[0]
      let expected = lines[1].components(separatedBy: ", ")
      let serving = lines[3].lowercased().components(separatedBy: " • ")
      try #require(serving.count == 3)
      total += expected.count
      func key(_ value: String) -> String {
        value.lowercased().filter { $0.isLetter || $0.isNumber }
      }
      guard
        let index = remaining.firstIndex(where: {
          let read = key($0.name), written = key(name)
          return abs(read.count - written.count) <= 1 && read.difference(from: written).count <= 2
        })
      else {
        Issue.record("Missing \(name)")
        output.append("## \(name) missing\n")
        continue
      }
      let drink = remaining.remove(at: index)
      let draft = RecipeDraft(menuDrink: drink, volumeUnit: .ml)
      let recipe = draft.recipe()
      if name == recipe.name { exact += 1 }
      if serving[0] == recipe.technique.rawValue { methods += 1 }
      if serving[1] == recipe.glass.rawValue { glasses += 1 }
      if serving[2] == recipe.ice.rawValue { ice += 1 }
      #expect(draft.canSave)
      #expect(recipe.steps.count >= 2)
      var candidates = recipe.ingredients
      var notes: [String] = []
      if name != recipe.name { notes.append("Check spelling against “\(name)”") }
      if serving != [recipe.technique.rawValue, recipe.glass.rawValue, recipe.ice.rawValue] {
        notes.append("Reference serving is \(lines[3])")
      }
      for ingredient in expected {
        let tokens = ingredient.lowercased().split(separator: " ", maxSplits: 2)
        try #require(tokens.count == 3)
        let quantity = try #require(Double(tokens[0]))
        let unit =
          ["slices": "slice", "drops": "drop", "leaves": "leaf"][String(tokens[1])]
          ?? String(tokens[1])
        let term = String(tokens[2]).replacingOccurrences(of: "aged rum", with: "rum")
        guard let i = candidates.firstIndex(where: { $0.name.lowercased() == term }) else {
          notes.append("Missing \(ingredient)")
          continue
        }
        hits += 1
        let actual = try #require(candidates.remove(at: i).amount?.measure)
        let tolerance = unit == "ml" ? max(5, quantity * 0.3) : 1
        if actual.unit.rawValue == unit && abs(actual.value - quantity) <= tolerance {
          doses += 1
        } else {
          notes.append("Outside tolerance for \(ingredient)")
        }
      }
      extras += candidates.count
      for extra in candidates { notes.append("Extra \(extra.name)") }
      let pours = try recipe.ingredients.enumerated().map { i, item in
        try #require(item.amount?.measure != nil)
        #expect(recipe.steps.contains { $0.contains("{\(i):") }, "\(name) · \(item.name)")
        return RecipeFormatting.line(item)
      }
      output += [
        "## \(name)", "", "Read as **\(recipe.name)** — \(drink.source)", "",
        pours.joined(separator: ", "), "",
        "\(recipe.technique.rawValue) • \(recipe.glass.rawValue) • \(recipe.ice.rawValue)", "",
        recipe.plainTextSteps.joined(separator: " "), "", notes.joined(separator: ". "), "",
      ]
    }
    let summary =
      "Found \(drinks.count) drinks. \(exact)/\(specs.count) exact names. \(hits)/\(total) ingredients (\(extras) extra), \(doses)/\(total) amounts, \(methods)/\(specs.count) methods, \(glasses)/\(specs.count) glasses, \(ice)/\(specs.count) ice choices."
    print(summary)
    output.insert(summary + "\n", at: 2)
    if let report {
      try output.joined(separator: "\n").write(toFile: report, atomically: true, encoding: .utf8)
    }
    #expect(specs.count == 13)
    #expect(remaining.isEmpty)
    #expect(exact >= 10)
    #expect(extras <= 3)
    #expect(hits * 100 >= total * 95)
    #expect(doses * 100 >= total * 85)
    #expect(methods >= 11)
  }
}

extension MenuScanTests {
  private func row(_ text: String, _ y: Double = 0.8, x: Double = 0.05) -> ScanText {
    ScanText(text, CGRect(x: x, y: y, width: 0.4, height: 0.03))
  }

  @Test func nearbyColumnsAndFood() throws {
    let drinks = MenuReader.drinks(in: [
      row("Night Train $16"), row("steak, fries, aioli 19", 0.76, x: 0.55),
      row("rye, sweet vermouth,", 0.76), row("House Special", 0.8, x: 0.55),
      row("Angostura bitters 16", 0.72), row("Gin & Tonic", 0.64),
      row("Gin • Tonic Water", 0.6),
    ])
    #expect(drinks.map(\.name) == ["Night Train", "Gin & Tonic"])
    let rye = MenuRecipe.recipe(for: try #require(drinks.first), volumeUnit: .ml)
    #expect(rye.technique == .stir)
    #expect(rye.ingredients.last?.amount == .measured(Measure(2, .dash)))
    let highball = MenuRecipe.recipe(for: try #require(drinks.last), volumeUnit: .ml)
    #expect(highball.technique == .build)
    #expect(highball.glass == .highball)
    #expect(highball.steps.last?.hasPrefix("Top with tonic water") == true)
  }

  @Test func inlineMenusAndWrittenMeasures() throws {
    let drinks = MenuReader.drinks(in: [
      row("French 75 — gin, lemon, sugar, champagne"),
      row("Copper Sky: 2 oz blanco tequila, 3/4 oz lime, salted plum syrup $17", 0.76),
    ])
    #expect(drinks.map(\.name) == ["French 75", "Copper Sky"])
    let sparkling = MenuRecipe.recipe(for: try #require(drinks.first), volumeUnit: .ml)
    #expect(sparkling.steps.last?.contains("champagne") == true)
    #expect(!sparkling.steps.dropLast().joined().contains("champagne"))
    let plum = MenuRecipe.recipe(for: try #require(drinks.last), volumeUnit: .ml)
    #expect(plum.ingredients.map(\.name) == ["Blanco tequila", "Lime juice", "Salted plum syrup"])
    #expect(plum.ingredients.map(\.amount) == [.ml(60), .ml(22.5), .ml(20)])
  }

  /// Ounces come out as jigger measures, printed or estimated, never 0.67 oz (#235).
  @Test func amountsAreInYourUnit() {
    func amounts(_ ingredients: [String], _ unit: VolumeUnit) -> [Amount?] {
      let drink = MenuDrink(name: "Test", ingredients: ingredients, source: "")
      return RecipeDraft(menuDrink: drink, volumeUnit: unit).recipe().ingredients.map(\.amount)
    }
    func oz(_ value: Double) -> Amount { .measured(Measure(value, .oz)) }

    let fizz = ["gin", "lime", "simple syrup", "egg white", "soda", "angostura bitters"]
    let dashes = Amount.measured(Measure(2, .dash))
    #expect(amounts(fizz, .oz) == [oz(1.5), oz(0.75), oz(0.75), oz(0.75), oz(2.5), dashes])
    #expect(amounts(fizz, .ml) == [.ml(45), .ml(22.5), .ml(20), .ml(20), .ml(75), dashes])
    // Two sours: 10 ml each is two teaspoons, not a third of an ounce.
    #expect(
      amounts(["vodka", "lemon", "lime"], .oz).dropFirst().prefix(2)
        == [.measured(Measure(2, .teaspoon)), .measured(Measure(2, .teaspoon))])
    // Printed on the menu in the other unit.
    #expect(amounts(["50 ml gin", "20 ml lime"], .oz).prefix(2) == [oz(1.75), oz(0.75)])
    #expect(amounts(["2 oz gin", "3/4 oz lime"], .oz).prefix(2) == [oz(2), oz(0.75)])
    #expect(amounts(["2 oz gin", "3/4 oz lime"], .ml).prefix(2) == [.ml(60), .ml(22.5)])
  }

  @Test func reviewAndScaling() throws {
    let drink = try #require(
      MenuReader.drinks(in: [
        row("Apricot Fizz"), row("gin / apricot syrup / lemon / egg white / soda", 0.76),
      ]).first)
    let draft = RecipeDraft(menuDrink: drink, volumeUnit: .ml)
    #expect(draft.notice?.contains("Estimated") == true)
    #expect(draft.uncertain.contains(.steps))
    #expect(draft.ingredients.allSatisfy { draft.uncertain.contains(.line($0.id)) })
    let recipe = draft.recipe()
    #expect(recipe.plainTextSteps.contains { $0.contains("without ice") })
    #expect(recipe.plainTextSteps.last?.contains("soda water") == true)
    let gin = try #require(recipe.ingredients.first)
    #expect(IngredientQuantity(gin, servings: 2, volumeUnit: .oz).quantity == "3")
    #expect(IngredientQuantity(gin, servings: 2, volumeUnit: .ml).quantity == "90")
    #expect(recipe.steps.first?.contains("{0:gin}") == true)
  }

  @Test func lowercaseMenu() {
    let drinks = MenuReader.drinks(in: [row("last light"), row("rum, lime, mint", 0.76)])
    #expect(drinks.map(\.name) == ["Last light"])
  }

  @Test func ignoresUnrelatedText() {
    #expect(MenuReader.drinks(in: []).isEmpty)
    #expect(
      MenuReader.drinks(in: [
        row("House Menu"), row("Dinner", 0.76), row("corn, peppers, salt", 0.72),
        row("Main Street", 0.3), row("Bar & Grill", 0.26),
      ]).isEmpty)
  }
}
