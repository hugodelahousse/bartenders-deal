import Foundation
import SwiftData

/// SwiftData row for a `Recipe`.
///
/// The full recipe is kept as an encoded `Recipe` (`payload`). The columns next
/// to it are copies of the fields we sort, filter and search on, kept in sync by
/// `update(from:)`. This keeps the persisted schema small and stable: adding a
/// field to `Recipe` doesn't need a SwiftData migration unless we also want to
/// query on it.
@Model
public final class RecipeRecord {
    @Attribute(.unique) public private(set) var id: String
    public private(set) var name: String
    /// `RecipeSource.rawValue`
    public private(set) var source: String
    /// `IBACategory.rawValue`
    public private(set) var ibaCategory: String?
    public private(set) var remixedFrom: String?
    public private(set) var revision: Int
    /// `Strength.rawValue`
    public private(set) var strength: String
    /// `BaseSpirit.rawValue`s joined as `|gin|vodka|`. Query with
    /// `RecipeRecord.facetToken(_:)`. Stored as a string, not `[String]`, because
    /// SwiftData can't evaluate `contains` predicates on array attributes.
    public private(set) var baseSpiritsFacet: String
    /// Lower-cased ingredient names joined the same way (`|gin|campari|sweet vermouth|`),
    /// for "what can I make with…" search.
    public private(set) var ingredientsFacet: String
    public private(set) var payload: Data
    public private(set) var createdAt: Date
    public private(set) var updatedAt: Date

    public init(_ recipe: Recipe, now: Date = .now) throws {
        id = recipe.id
        name = recipe.name
        source = recipe.source.rawValue
        revision = recipe.revision
        strength = recipe.tags.strength.rawValue
        baseSpiritsFacet = ""
        ingredientsFacet = ""
        payload = Data()
        createdAt = now
        updatedAt = now
        try update(from: recipe, now: now)
    }

    /// Replaces this row's contents with `recipe`. The ID never changes.
    public func update(from recipe: Recipe, now: Date = .now) throws {
        precondition(recipe.id == id, "A record's recipe ID never changes")
        name = recipe.name
        source = recipe.source.rawValue
        ibaCategory = recipe.ibaCategory?.rawValue
        remixedFrom = recipe.remixedFrom
        revision = recipe.revision
        strength = recipe.tags.strength.rawValue
        baseSpiritsFacet = Self.facet(recipe.tags.baseSpirits.map(\.rawValue))
        ingredientsFacet = Self.facet(recipe.mixIngredients.map { $0.name.lowercased() })
        payload = try Self.encoder.encode(recipe)
        updatedAt = now
    }

    /// The stored recipe.
    public func recipe() throws -> Recipe {
        try JSONDecoder().decode(Recipe.self, from: payload)
    }

    /// The token to look for in a facet column, e.g. `facetToken("gin") == "|gin|"`.
    public static func facetToken(_ value: String) -> String { "|\(value)|" }

    private static func facet(_ values: [String]) -> String {
        values.isEmpty ? "" : "|" + values.joined(separator: "|") + "|"
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = .sortedKeys
        return e
    }
}

public enum RecipeStore {
    public static let schema = Schema([RecipeRecord.self])

    /// Builds the app's model container. Pass `inMemory: true` for tests and previews.
    public static func makeContainer(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let config: ModelConfiguration
        if inMemory {
            config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if let url {
            config = ModelConfiguration(schema: schema, url: url)
        } else {
            config = ModelConfiguration(schema: schema)
        }
        return try ModelContainer(for: schema, configurations: config)
    }
}
