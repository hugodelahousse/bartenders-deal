import Foundation

/// Top-level shelf a catalog item sits on. Order is display order.
public enum CatalogCategory: String, Codable, Hashable, Sendable, CaseIterable {
  case spirit
  case liqueur
  case bitters
  /// Amari and aperitivi: Campari, Aperol, Fernet…
  case amaro
  /// Vermouth, aromatized wine (Lillet), sherry, port.
  case fortified
  case wine
  case syrup
  case juice
  case mixer
  case dairy
  case produce
  case pantry

  /// Whether items in this category are alcoholic.
  public var isAlcoholic: Bool {
    switch self {
    case .spirit, .liqueur, .bitters, .amaro, .fortified, .wine: true
    case .syrup, .juice, .mixer, .dairy, .produce, .pantry: false
    }
  }
}

/// A category with its display name and subcategories, as listed in the catalog.
public struct CategoryInfo: Codable, Hashable, Sendable, Identifiable {
  public var id: CatalogCategory
  public var name: String
  public var summary: String
  public var subcategories: [Subcategory]

  public struct Subcategory: Codable, Hashable, Sendable, Identifiable {
    /// Unique within its category, e.g. `gin`, `aperitivo`.
    public var id: String
    public var name: String
  }
}
