import Foundation
import Testing

@testable import CatalogKit

@Suite("Liquor catalog")
struct CatalogTests {
  let catalog: Catalog

  init() throws {
    catalog = try Catalog.bundled()
  }

  @Test func listsEveryCategoryOnceInOrder() {
    #expect(catalog.categories.map(\.id) == CatalogCategory.allCases)
    for info in catalog.categories {
      #expect(!info.subcategories.isEmpty, "\(info.id)")
      let ids = info.subcategories.map(\.id)
      #expect(Set(ids).count == ids.count, "\(info.id)")
    }
  }

  @Test func idsAreUniqueStableSlugs() {
    let ids = catalog.items.map(\.id)
    #expect(Set(ids).count == ids.count)
    for id in ids {
      #expect(
        id.wholeMatch(of: /cat\.[a-z0-9]+(-[a-z0-9]+)*(\.[a-z0-9]+(-[a-z0-9]+)*)*/) != nil, "\(id)")
    }
  }

  @Test func everyItemIsProperlyLabeled() {
    for item in catalog.items {
      let subcategories = catalog.info(for: item.category)?.subcategories.map(\.id) ?? []
      #expect(subcategories.contains(item.subcategory), "\(item.id): \(item.subcategory)")
      #expect(!item.name.isEmpty && !item.summary.isEmpty, "\(item.id)")
      #expect(!item.ingredients.isEmpty, "\(item.id)")
      if item.category.isAlcoholic {
        #expect((0.5...80).contains(item.abv ?? -1), "\(item.id) needs an ABV")
      } else {
        #expect(item.abv == nil, "\(item.id)")
      }
    }
  }

  /// Brands where the bottle matters (#163): every spirit, liqueur, bitters, amaro and fortified
  /// wine lists some; produce never does ("limes" has no brand). A buying tip stays one short line.
  @Test func brandsWhereTheyMatter() {
    let branded: Set<CatalogCategory> = [.spirit, .liqueur, .bitters, .amaro, .fortified]
    for item in catalog.items {
      if branded.contains(item.category) {
        #expect(!item.references.isEmpty, "\(item.id) needs common brands")
      }
      if item.category == .produce {
        #expect(item.references.isEmpty && item.lookFor == nil, "\(item.id) has no brands")
      }
      if let tip = item.lookFor {
        #expect(!tip.isEmpty && tip.count <= 80, "\(item.id): keep the tip short")
      }
    }
  }

  @Test func itemsAreGroupedByCategoryInDisplayOrder() {
    let order = catalog.items.map { CatalogCategory.allCases.firstIndex(of: $0.category)! }
    #expect(order == order.sorted())
  }

  /// Every ingredient in RecipeKit's bundled seeds (garnishes included) maps to at least one item.
  @Test(arguments: ["iba-cocktails", "common-cocktails"])
  func coversEverySeedIngredient(_ seed: String) throws {
    let names = try seedIngredientNames(seed)
    #expect(!names.isEmpty)
    for name in names {
      #expect(!catalog.items(forIngredient: name).isEmpty, "\(seed): \(name)")
    }
  }

  @Test func lookups() {
    #expect(catalog.items(forIngredient: "angostura BITTERS").map(\.id) == ["cat.bitters.aromatic"])
    #expect(catalog.items(forIngredient: "Cachaca").map(\.id) == ["cat.cachaca"])
    #expect(
      Set(catalog.items(forIngredient: "Bourbon or rye whiskey").map(\.id))
        == ["cat.whiskey.bourbon", "cat.whiskey.rye"])
    #expect(catalog.items(forIngredient: "Unobtainium").isEmpty)
    #expect(catalog.item("cat.campari")?.category == .amaro)
    #expect(catalog.items(in: .spirit, subcategory: "gin").count == 2)
  }

  @Test func roundTrips() throws {
    let data = try JSONEncoder().encode(catalog)
    let decoded = try Catalog.decode(data)
    #expect(decoded.items == catalog.items)
  }

  private func seedIngredientNames(_ seed: String) throws -> Set<String> {
    struct Seed: Decodable {
      struct Recipe: Decodable { var ingredients: [Ingredient] }
      struct Ingredient: Decodable { var name: String }
      var recipes: [Recipe]
    }
    let url = URL(filePath: #filePath)
      .deletingLastPathComponent()
      .appending(path: "../../../RecipeKit/Sources/RecipeKit/Resources/\(seed).json")
      .standardized
    let seed = try JSONDecoder().decode(Seed.self, from: Data(contentsOf: url))
    return Set(seed.recipes.flatMap { $0.ingredients.map(\.name) })
  }
}
