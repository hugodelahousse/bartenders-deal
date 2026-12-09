import Foundation

/// The bundled seed file (`iba-cocktails.json`).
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

    /// URL of the seed file shipped in this package's resource bundle.
    public static var bundledURL: URL {
        get throws {
            guard let url = Bundle.module.url(forResource: "iba-cocktails", withExtension: "json") else {
                throw SeedError.missingResource
            }
            return url
        }
    }

    /// Loads the IBA seed shipped with the package.
    public static func bundled() throws -> SeedCatalog {
        try decode(Data(contentsOf: bundledURL))
    }
}

public enum SeedError: Error, Equatable {
    case missingResource
    case unsupportedSchemaVersion(Int)
}
