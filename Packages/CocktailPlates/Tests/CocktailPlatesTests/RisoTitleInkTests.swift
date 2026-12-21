import RecipeKit
import Testing

@testable import CocktailPlates

@Suite struct RisoTitleInkTests {
  private let key = PlateColor("#8a8988")

  private func title(_ id: String, dark: Bool = true) throws -> PlateColor {
    let seed = try #require(try Seeds.all().first { $0.recipe.id == id })
    let m = DrinkModel(PlateSpec(recipe: seed.recipe), style: .riso)
    let liquid = m.gradient == nil ? m.spec.appearance?.risoColor ?? m.color : m.color
    return risoTitleInk(m, key: key, liquid: liquid, dark: dark)
  }

  @Test func titleTakesTheDrinksColour() throws {
    let cosmo = try title("iba.cosmopolitan")
    #expect(cosmo.r > cosmo.g && cosmo.r > cosmo.b)
    let lagoon = try title("common.blue-lagoon")
    #expect(lagoon.b > lagoon.r)
    // Clear, but strongly coloured.
    let negroni = try title("iba.negroni")
    #expect(negroni != key && negroni.r > negroni.g)
  }

  @Test(arguments: ["common.gin-and-tonic", "common.vodka-soda", "iba.dry-martini"])
  func nearlyClearDrinksKeepTheKeyInk(_ id: String) throws {
    #expect(try title(id) == key)
  }

  @Test func espressoUsesItsCrema() throws {
    let ink = try title("iba.espresso-martini")
    #expect(ink.r > ink.g && ink.g > ink.b)
    #expect(ink.g > 130)
  }

  @Test func paperKeepsTheKeyInk() throws {
    #expect(try title("iba.cosmopolitan", dark: false) == key)
  }

  @Test func everyTitleReadsOnBlack() throws {
    for seed in try Seeds.all() {
      let ink = try title(seed.recipe.id)
      if ink != key { #expect(luminance(ink.vector / 255) > 0.26, "\(seed.recipe.name) \(ink)") }
    }
  }
}
