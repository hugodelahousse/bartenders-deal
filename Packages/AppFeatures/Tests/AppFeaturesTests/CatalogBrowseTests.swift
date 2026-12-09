import CatalogKit
import Foundation
import Testing

@testable import AppFeatures

@MainActor
@Suite struct CatalogBrowseTests {
  @Test func shelvesPreserveCatalogOrderAndCategoryFilter() throws {
    let catalog = try #require(Fixtures.catalog)
    let shelves = CatalogShelf.shelves(in: catalog)
    #expect(shelves.map(\.id) == CatalogCategory.allCases)
    #expect(shelves.flatMap(\.items) == catalog.items)

    let spirits = CatalogShelf.shelves(in: catalog, category: .spirit)
    #expect(spirits.map(\.id) == [.spirit])
    #expect(spirits.flatMap(\.items) == catalog.items(in: .spirit))
  }

  @Test func bundledArtDownsamplesAndMissingArtHasNoURL() async throws {
    let catalog = try #require(Fixtures.catalog)
    let campari = try #require(catalog.item("cat.campari"))
    let url = try #require(CatalogThumbnails.url(for: campari))
    let image = try #require(await CatalogThumbnails.load(url)?.cgImage)
    #expect(image.height == 630)
    #expect(image.width == 420)

    var missingArt = campari
    missingArt.id = "cat.test-missing-art"
    #expect(CatalogThumbnails.url(for: missingArt) == nil)
  }

  @Test func everyBundledCatalogJPEGResolvesForItsItem() throws {
    let catalog = try #require(Fixtures.catalog)
    let resources = try #require(Bundle.module.resourceURL)
    let directory = resources.appending(path: "Catalog", directoryHint: .isDirectory)
    let images = try FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: nil
    ).filter { $0.pathExtension.lowercased() == "jpg" }
    try #require(!images.isEmpty)

    for image in images {
      let id = image.deletingPathExtension().lastPathComponent
      let item = try #require(catalog.item(id), "No catalog item for \(image.lastPathComponent)")
      #expect(CatalogThumbnails.url(for: item)?.standardizedFileURL == image.standardizedFileURL)
    }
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
