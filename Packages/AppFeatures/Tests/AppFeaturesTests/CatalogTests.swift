import CatalogKit
import Foundation
import Testing

@testable import AppFeatures

@MainActor
@Suite struct CatalogTests {
  /// The painted bottles showed real labels (#182): no catalog paintings ship, and every style
  /// draws the item, painted with the engraved drawing.
  @Test func catalogArtIsAlwaysDrawnAndNoPaintingsShip() throws {
    let catalog = try #require(Fixtures.catalog)
    let campari = try #require(catalog.item("cat.campari"))
    #expect(CatalogArt(campari, height: 58, style: .painted).drawing.style == .engraved)
    #expect(CatalogArt(campari, height: 58, style: .engraved).drawing.style == .engraved)
    #expect(CatalogArt(campari, height: 58, style: .riso).drawing.style == .riso)

    let resources = try #require(Bundle.module.resourceURL)
    let bundled = FileManager.default.enumerator(at: resources, includingPropertiesForKeys: nil)?
      .compactMap { $0 as? URL }
      .filter { $0.lastPathComponent.hasPrefix("cat.") && $0.pathExtension.lowercased() == "jpg" }
    #expect(bundled?.isEmpty ?? true)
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
