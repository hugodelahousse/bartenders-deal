import Foundation

/// The catalog's words in the interface's language (#247), from `catalog.<language>.json`: item,
/// category, shelf and ingredient names (and, as they're written, item summaries and tips).
///
/// Applied when the bundled catalog and vocabulary load, so every screen shows them. Matching never
/// loses English: a translated ingredient keeps its English name among the wordings it matches, and
/// gains its French one, so "citron vert" and "lime" find the same bottle.
public struct CatalogTranslations: Decodable, Sendable {
  public struct Item: Decodable, Sendable {
    var name: String?
    var summary: String?
    var lookFor: String?
  }

  public var language: String
  var categories: [String: String] = [:]
  /// What each category is ("Distilled base spirits."), by category id.
  var categorySummaries: [String: String]?
  /// `<category>/<subcategory>`.
  var subcategories: [String: String] = [:]
  var shelves: [String: String] = [:]
  var items: [CatalogItemID: Item] = [:]
  var ingredients: [String: String] = [:]

  /// The interface's language (the first of the user's languages the app has), or `nil` in English.
  public static let current = load(language: Bundle.main.preferredLocalizations.first ?? "en")

  public static func load(language: String) -> CatalogTranslations? {
    let code = String(language.prefix { $0 != "-" && $0 != "_" })
    guard code != "en",
      let url = Bundle.module.url(forResource: "catalog.\(code)", withExtension: "json"),
      let data = try? Data(contentsOf: url)
    else { return nil }
    return try? JSONDecoder().decode(CatalogTranslations.self, from: data)
  }

  public func translated(_ catalog: Catalog) -> Catalog {
    var catalog = catalog
    for c in catalog.categories.indices {
      let id = catalog.categories[c].id.rawValue
      catalog.categories[c].name = categories[id] ?? catalog.categories[c].name
      catalog.categories[c].summary = categorySummaries?[id] ?? catalog.categories[c].summary
      for s in catalog.categories[c].subcategories.indices {
        let sub = catalog.categories[c].subcategories[s]
        catalog.categories[c].subcategories[s].name = subcategories["\(id)/\(sub.id)"] ?? sub.name
      }
    }
    for i in catalog.items.indices {
      guard let item = items[catalog.items[i].id] else { continue }
      catalog.items[i].name = item.name ?? catalog.items[i].name
      catalog.items[i].summary = item.summary ?? catalog.items[i].summary
      catalog.items[i].lookFor = item.lookFor ?? catalog.items[i].lookFor
    }
    return catalog
  }

  public func translated(_ file: IngredientVocabulary.File) -> IngredientVocabulary.File {
    var file = file
    // Every wording and the key it means; a translation that would take another key's wording
    // keeps its English name (the catalog tests list none).
    var taken: [String: IngredientKey] = [:]
    for info in file.ingredients {
      for name in [IngredientVocabulary.normalize(info.name)] + info.names { taken[name] = info.id }
    }
    for name in file.alternatives.keys { taken[name] = IngredientKey(name) }
    for i in file.ingredients.indices {
      let info = file.ingredients[i]
      guard let name = ingredients[info.id.rawValue], name != info.name else { continue }
      let translated = IngredientVocabulary.normalize(name)
      guard taken[translated, default: info.id] == info.id else { continue }
      let english = IngredientVocabulary.normalize(info.name)
      file.ingredients[i].name = name
      if english != translated, !info.names.contains(english) {
        file.ingredients[i].names.append(english)
      }
      file.ingredients[i].names.removeAll { $0 == translated }
      taken[translated] = info.id
    }
    return file
  }

  func shelf(_ shelf: IngredientShelf) -> String? { shelves[shelf.rawValue] }

  /// An item's name in this language, if it has one ("Citron vert" for `cat.lime`).
  public func itemName(_ id: CatalogItemID) -> String? { items[id]?.name }
}
