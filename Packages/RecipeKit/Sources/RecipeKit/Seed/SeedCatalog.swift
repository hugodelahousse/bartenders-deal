import Foundation

/// A bundled seed file: `iba-cocktails.json` or `common-cocktails.json`.
public struct SeedCatalog: Codable, Sendable {
  /// Shape of the JSON file. Bump on breaking format changes.
  public var schemaVersion: Int
  /// Content version of the seed. Bump whenever recipes are added or edited.
  public var seedVersion: Int
  public var attribution: Attribution
  public var recipes: [Recipe]

  public struct Attribution: Codable, Sendable {
    public var name: String
    public var url: URL
    /// Date the source list was read, `yyyy-MM-dd`.
    public var retrieved: String
    public var notes: String
  }

  public static let supportedSchemaVersion = 1

  public static func decode(_ data: Data) throws -> SeedCatalog {
    let catalog = try JSONDecoder().decode(SeedCatalog.self, from: data)
    guard catalog.schemaVersion <= supportedSchemaVersion else {
      throw SeedError.unsupportedSchemaVersion(catalog.schemaVersion)
    }
    return catalog
  }

  /// URL of a seed file shipped in this package's resource bundle.
  public static func bundledURL(_ seed: BundledSeed = .iba) throws -> URL {
    guard let url = Bundle.module.url(forResource: seed.resourceName, withExtension: "json") else {
      throw SeedError.missingResource
    }
    return url
  }

  /// Loads a seed shipped with the package (the IBA list by default).
  public static func bundled(_ seed: BundledSeed = .iba) throws -> SeedCatalog {
    try decode(Data(contentsOf: bundledURL(seed)))
  }
}

/// The seed files shipped with RecipeKit. Each one holds recipes of a single `RecipeSource`, so
/// the importer can tell which stored recipes a seed has retired.
public enum BundledSeed: String, CaseIterable, Sendable {
  /// The 102 IBA official cocktails, `iba.<slug>`.
  case iba
  /// Common cocktails that aren't on the IBA list, `common.<slug>`.
  case common

  public var resourceName: String {
    switch self {
    case .iba: "iba-cocktails"
    case .common: "common-cocktails"
    }
  }
}

public enum SeedError: Error, Equatable {
  case missingResource
  case unsupportedSchemaVersion(Int)
}
