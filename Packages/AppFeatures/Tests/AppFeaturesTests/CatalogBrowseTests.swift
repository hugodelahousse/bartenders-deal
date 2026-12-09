import CatalogKit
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

    let missingArt = try #require(catalog.item("cat.cachaca"))
    #expect(CatalogThumbnails.url(for: missingArt) == nil)
  }
}
