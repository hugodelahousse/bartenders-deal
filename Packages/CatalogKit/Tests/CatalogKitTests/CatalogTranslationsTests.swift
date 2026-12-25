import Foundation
import Testing

@testable import CatalogKit

/// The catalog in French (#247), `catalog.fr.json`.
@Suite("Catalog translations")
struct CatalogTranslationsTests {
  let french = try! #require(CatalogTranslations.load(language: "fr"))
  let catalog = try! Catalog.bundled()
  let file = try! JSONDecoder().decode(
    IngredientVocabulary.File.self,
    from: Data(contentsOf: Bundle.module.url(forResource: "ingredients", withExtension: "json")!))

  @Test func everyNameIsTranslated() {
    #expect(catalog.items.filter { french.items[$0.id]?.name == nil }.map(\.id) == [])
    #expect(catalog.categories.filter { french.categories[$0.id.rawValue] == nil }.map(\.id) == [])
    let subcategories = catalog.categories.flatMap { c in c.subcategories.map { "\(c.id)/\($0.id)" }
    }
    #expect(subcategories.filter { french.subcategories[$0] == nil } == [])
    #expect(file.ingredients.filter { french.ingredients[$0.id.rawValue] == nil }.map(\.id) == [])
    #expect(IngredientShelf.allCases.filter { french.shelf($0) == nil } == [])
  }

  @Test func everyDescriptionIsTranslated() {
    let translated = french.translated(catalog)
    #expect(catalog.items.filter { french.items[$0.id]?.summary == nil }.map(\.id) == [])
    #expect(
      catalog.items.filter { $0.lookFor != nil && french.items[$0.id]?.lookFor == nil }.map(\.id)
        == [])
    #expect(
      catalog.categories.filter { french.categorySummaries?[$0.id.rawValue] == nil }.map(\.id)
        == [])
    #expect(translated.categories.first?.summary != catalog.categories.first?.summary)
  }

  @Test func frenchNamesShowAndMatch() throws {
    let vocabulary = try IngredientVocabulary(french.translated(file))
    #expect(vocabulary.displayName(of: "lime") == "Citrons verts")
    #expect(vocabulary.keys(forIngredient: "Jus de citron vert") == ["lime-juice"])
    #expect(vocabulary.keys(forIngredient: "eau gazeuse") == ["soda-water"])
    #expect(french.translated(catalog).item("cat.soda-water")?.name == "Eau gazeuse")
  }

  /// No French name is dropped for clashing with another ingredient's wording.
  @Test func everyFrenchNameIsKept() throws {
    let vocabulary = try IngredientVocabulary(french.translated(file))
    for info in file.ingredients {
      #expect(vocabulary.displayName(of: info.id) == french.ingredients[info.id.rawValue])
    }
  }

  /// Translating never changes what a recipe line matches.
  @Test func englishWordingsStillMatch() throws {
    let english = try IngredientVocabulary(file)
    let translated = try IngredientVocabulary(french.translated(file))
    for seed in SeedData.seeds {
      for recipe in try SeedData.recipes(seed) {
        for line in recipe.ingredients {
          #expect(
            translated.keys(forIngredient: line.name) == english.keys(forIngredient: line.name),
            "\(line.name)")
        }
      }
    }
  }
}
