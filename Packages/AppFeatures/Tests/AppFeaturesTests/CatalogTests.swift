import CatalogKit
import Foundation
import Testing

@testable import AppFeatures

@MainActor
@Suite struct CatalogTests {
  /// The painted bottles showed real labels (#182): no catalog paintings ship, and every style
  /// draws the item.
  @Test func catalogArtIsAlwaysDrawnAndNoPaintingsShip() throws {
    let catalog = try #require(Fixtures.catalog)
    let campari = try #require(catalog.item("cat.campari"))
    #expect(CatalogArt(campari, height: 58, style: .engraved).drawing.style == .engraved)
    #expect(CatalogArt(campari, height: 58, style: .riso).drawing.style == .riso)

    // AppFeatures bundles no resources at all since Painted went (#184); look through every
    // bundle the tests load instead.
    let bundled = Bundle.allBundles.flatMap { bundle in
      FileManager.default.enumerator(at: bundle.bundleURL, includingPropertiesForKeys: nil)?
        .compactMap { $0 as? URL } ?? []
    }
    .filter { $0.lastPathComponent.hasPrefix("cat.") && $0.pathExtension.lowercased() == "jpg" }
    #expect(bundled.isEmpty)
  }

  @Test func recipesLinkBackToNormalizedIngredientsAndAllAlternatives() throws {
    let catalog = try #require(Fixtures.catalog)
    let campari = try #require(catalog.item("cat.campari"))
    var negroni = Fixtures.recipe("iba.negroni")
    let index = try #require(negroni.ingredients.firstIndex { $0.name == "Campari" })
    negroni.ingredients[index].name = "  CAMPARI  "
    let recipes = [negroni, Fixtures.recipe("iba.mojito")]
    #expect(CatalogData.recipes(using: campari, catalog: catalog, recipes: recipes) == [negroni])

    var whiskeyRecipe = negroni
    whiskeyRecipe.ingredients[index].name = "Bourbon or rye whiskey"
    let items = catalog.items(forIngredient: whiskeyRecipe.ingredients[index].name)
    #expect(Set(items.map(\.id)) == ["cat.whiskey.bourbon", "cat.whiskey.rye"])
    for item in items {
      #expect(
        CatalogData.recipes(using: item, catalog: catalog, recipes: [whiskeyRecipe])
          == [whiskeyRecipe])
    }
  }
}
