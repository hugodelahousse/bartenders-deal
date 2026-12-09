import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

@MainActor
struct RecipeDataTests {
  @Test func fixturesHoldTheWholeSeedSortedByName() throws {
    let recipes = Fixtures.library.recipes
    let seeded = try BundledSeed.allCases.map { try SeedCatalog.bundled($0).recipes.count }
    #expect(recipes.count == seeded.reduce(0, +))
    #expect(recipes.count >= 100)
    #expect(
      recipes.map(\.name)
        == recipes.map(\.name).sorted { $0.localizedStandardCompare($1) == .orderedAscending })
    #expect(Fixtures.recipe("iba.negroni").name == "Negroni")
    #expect(Fixtures.recipe("common.gin-and-tonic").name == "Gin & Tonic")
  }

  @Test func routeRecipeIdsExist() {
    for route in Routes.all where route.id.hasPrefix("detail/") {
      // `detail/<recipe id>` or `detail/<recipe id>/<variant>`.
      let id = String(route.id.split(separator: "/")[1])
      // `Fixtures.myLibrary` is the seed plus the fixture user recipes.
      #expect(Fixtures.myLibrary.recipe(id: id) != nil, "\(route.id)")
    }
  }

  @Test func stressListHasUniqueIds() {
    let recipes = Fixtures.stressRecipes(count: 1_000)
    #expect(recipes.count == 1_000)
    #expect(Set(recipes.map(\.id)).count == 1_000)
  }

  @Test func seededLibraryIsIdempotent() throws {
    let container = try RecipeStore.makeContainer(inMemory: true)
    let first = try RecipeLibrary.seeded(container: container)
    let second = try RecipeLibrary.seeded(container: container)
    #expect(second.recipes.count == first.recipes.count)
  }

  @Test(arguments: [
    (RecipeIngredient(name: "Gin", amount: .ml(30)), "30 ml Gin"),
    (RecipeIngredient(name: "Lime juice", amount: .ml(22.5)), "22.5 ml Lime juice"),
    (
      RecipeIngredient(name: "Mint", amount: .measured(Measure(6, upTo: 8, .leaf))),
      "6–8 leaves Mint"
    ),
    (
      RecipeIngredient(name: "Sugar syrup", amount: .measured(Measure(1, .barSpoon))),
      "1 bar spoon Sugar syrup"
    ),
    (
      RecipeIngredient(name: "Bitters", amount: .approximate(.few, unit: .dash)),
      "A few dashes Bitters"
    ),
    (RecipeIngredient(name: "Soda water", amount: .approximate(.topUp)), "Soda water, to top up"),
    (RecipeIngredient(name: "Orange slice", isGarnish: true, note: "half"), "Orange slice (half)"),
    (
      RecipeIngredient(name: "Egg white", amount: .ml(15), isOptional: true),
      "15 ml Egg white (optional)"
    ),
  ])
  func ingredientLine(_ ingredient: RecipeIngredient, expected: String) {
    #expect(RecipeFormatting.line(ingredient) == expected)
  }

  @Test func subtitle() {
    #expect(
      RecipeFormatting.subtitle(Fixtures.recipe("iba.negroni")) == "Gin · Bitter/liqueur · Build")
  }
}
