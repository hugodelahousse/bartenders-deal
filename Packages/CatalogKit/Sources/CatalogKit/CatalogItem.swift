import Foundation

public typealias CatalogItemID = String

/// One thing a bar stocks: a bottle, a juice, a garnish.
public struct CatalogItem: Codable, Hashable, Sendable, Identifiable {
  /// Stable, namespaced: `cat.<slug>`, e.g. `cat.gin.london-dry`.
  public var id: CatalogItemID
  public var name: String
  public var category: CatalogCategory
  /// One of `CategoryInfo.subcategories` ids for `category`.
  public var subcategory: String
  /// Typical alcohol by volume in percent. `nil` for non-alcoholic items.
  public var abv: Double?
  public var summary: String
  /// Real products that fit, for reference and shopping. Text only: the bottle art is original.
  public var references: [String]
  /// What to look for when buying, in a short line ("Rich and vanilla-forward for a Manhattan").
  /// Only where it helps.
  public var lookFor: String?
  /// Ingredient names, exactly as they appear in recipes, that this item satisfies.
  public var ingredients: [String]

  /// Asset name of the bottle illustration (`Assets/catalog/<id>.jpg`, bundled resized in
  /// AppFeatures' `Resources/Catalog/`).
  public var imageName: String { id }

  enum CodingKeys: String, CodingKey {
    case id, name, category, subcategory, abv, summary, references, lookFor, ingredients
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(String.self, forKey: .id)
    name = try c.decode(String.self, forKey: .name)
    category = try c.decode(CatalogCategory.self, forKey: .category)
    subcategory = try c.decode(String.self, forKey: .subcategory)
    abv = try c.decodeIfPresent(Double.self, forKey: .abv)
    summary = try c.decode(String.self, forKey: .summary)
    references = try c.decodeIfPresent([String].self, forKey: .references) ?? []
    lookFor = try c.decodeIfPresent(String.self, forKey: .lookFor)
    ingredients = try c.decode([String].self, forKey: .ingredients)
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(id, forKey: .id)
    try c.encode(name, forKey: .name)
    try c.encode(category, forKey: .category)
    try c.encode(subcategory, forKey: .subcategory)
    try c.encodeIfPresent(abv, forKey: .abv)
    try c.encode(summary, forKey: .summary)
    if !references.isEmpty { try c.encode(references, forKey: .references) }
    try c.encodeIfPresent(lookFor, forKey: .lookFor)
    try c.encode(ingredients, forKey: .ingredients)
  }
}
