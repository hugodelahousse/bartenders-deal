import RecipeKit
import SwiftUI
import Testing

@testable import AppFeatures

@MainActor
struct PaintedDrinkTests {
  @Test func everyGlassHasAVessel() {
    for glass in RecipeKit.Glass.allCases {
      let vessel = Vessel.of(Vessel.Kind(glass))
      #expect(vessel.bowlBottom > vessel.fill.upperBound, "\(glass): liquid line below the floor")
      #expect(vessel.profile.first?.y == 0 && vessel.profile.last?.y == 1, "\(glass): profile")
    }
  }

  @Test func mapsRecipeData() {
    func drink(_ id: String) -> PaintedDrink { PaintedDrink(recipe: Fixtures.recipe(id)) }
    #expect(drink("iba.negroni").vessel == .oldFashioned)
    #expect(drink("iba.dry-martini").vessel == .martini)
    #expect(drink("iba.daiquiri").vessel == .coupe)
    #expect(drink("iba.mint-julep").vessel == .julepCup)
    if case .bottom = drink("iba.tequila-sunrise").secondTone {
    } else {
      Issue.record("Tequila Sunrise: grenadine should sink")
    }
    if case .top = drink("iba.dark-n-stormy").secondTone {
    } else {
      Issue.record("Dark 'n' Stormy: rum should float")
    }
    #expect(drink("iba.daiquiri").secondTone == nil)
  }

  @Test func fullnessStaysInRange() {
    for recipe in Fixtures.library.recipes {
      let f = PaintedDrink(recipe: recipe).fullness
      #expect((0...1).contains(f), "\(recipe.id): \(f)")
    }
  }

  /// Paints all 102 recipes small, so no glass / ice / garnish combination crashes or hangs.
  @Test func paintsEveryRecipe() throws {
    PaintedDrinkCache.shared.removeAll()
    for recipe in Fixtures.library.recipes {
      let image = PaintedDrinkRenderer.image(
        PaintedDrink(recipe: recipe), size: CGSize(width: 90, height: 140), framing: .card)
      #expect(image != nil, "\(recipe.id)")
    }
  }
}

@MainActor
struct DrinkKitTests {
  @Test func kitLoadsAndMasks() throws {
    #expect(DrinkKit.manifest.bases.count >= 18)
    let drink = PaintedDrink(recipe: Fixtures.recipe("iba.negroni"))
    let name = DrinkKit.baseName(drink)
    #expect(name == "oldFashioned-cubes")
    let info = try #require(DrinkKit.manifest.bases[name])
    let painting = try #require(DrinkKit.composed(drink, base: name, info: info))
    let inside = try #require(DrinkKit.inside(painting, base: name))
    #expect(inside.width == painting.width)
    let hero = try #require(
      DrinkKit.render(drink, size: CGSize(width: 200, height: 300), scale: 2, framing: .hero))
    #expect(hero.width == 400)
  }
}
