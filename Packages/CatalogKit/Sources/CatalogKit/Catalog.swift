import Foundation

/// The bundled liquor and ingredient catalog (`Resources/catalog.json`).
public struct Catalog: Codable, Sendable {
  public static let supportedSchemaVersion = 1

  public var schemaVersion: Int
  /// In display order.
  public var categories: [CategoryInfo]
  /// In display order: by category, then as listed.
  public var items: [CatalogItem]

  public enum LoadError: Error {
    case missingResource
    case unsupportedSchema(Int)
  }

  /// The bundled catalog, in the interface's language unless `translated` is false (the English
  /// names recipes store).
  public static func bundled(translated: Bool = true) throws -> Catalog {
    guard let url = Bundle.module.url(forResource: "catalog", withExtension: "json") else {
      throw LoadError.missingResource
    }
    let catalog = try decode(Data(contentsOf: url))
    guard translated else { return catalog }
    return CatalogTranslations.current?.translated(catalog) ?? catalog
  }

  public static func decode(_ data: Data) throws -> Catalog {
    let catalog = try JSONDecoder().decode(Catalog.self, from: data)
    guard catalog.schemaVersion == supportedSchemaVersion else {
      throw LoadError.unsupportedSchema(catalog.schemaVersion)
    }
    return catalog
  }

  public func item(_ id: CatalogItemID) -> CatalogItem? {
    items.first { $0.id == id }
  }

  public func info(for category: CatalogCategory) -> CategoryInfo? {
    categories.first { $0.id == category }
  }

  public func items(in category: CatalogCategory, subcategory: String? = nil) -> [CatalogItem] {
    items.filter {
      $0.category == category && (subcategory == nil || $0.subcategory == subcategory)
    }
  }

  /// Items that satisfy a recipe ingredient name. More than one for "or" lines
  /// ("Bourbon or rye whiskey"); empty if the name isn't cataloged.
  public func items(forIngredient name: String) -> [CatalogItem] {
    let key = Self.normalized(name)
    return items.filter { $0.ingredients.contains { Self.normalized($0) == key } }
  }

  static func normalized(_ name: String) -> String {
    name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
      .trimmingCharacters(in: .whitespaces)
  }
}
