import Foundation

/// A cocktail recipe as a plain value. This is the canonical shape used by the
/// UI, the seed file and tests. Persistence (`RecipeRecord`) wraps it.
public struct Recipe: Codable, Hashable, Sendable, Identifiable {
  /// Stable identifier. Seeded recipes use `iba.<slug>` (e.g. `iba.negroni`) or
  /// `common.<slug>` (e.g. `common.gin-and-tonic`) so they keep the same ID across
  /// app versions and re-imports. User recipes use `user.<uuid>`.
  public var id: RecipeID
  public var name: String
  /// Other names people know this drink by ("Aperol Spritz" for the IBA's Spritz), best known
  /// first. `nil` when it has none. Search and Siri match them; the app always shows `name`.
  /// Curated in the seeds only: user recipes, remixes and shares carry none.
  public var aliases: [String]?
  /// Where the recipe came from: an IBA official cocktail, a common classic, or the user.
  public var source: RecipeSource
  /// IBA category. `nil` for anything that isn't an IBA official cocktail.
  public var ibaCategory: IBACategory?
  /// The recipe this one was remixed from, if any. Unused by the seed; reserved
  /// so a remix can point at its parent without a schema migration.
  public var remixedFrom: RecipeID?
  /// Content revision of this recipe. Bump when the recipe's content changes.
  /// The importer only overwrites a stored seed recipe when the seed's revision
  /// is higher, and user edits will bump it too.
  public var revision: Int

  /// One or two sentences, written by us.
  public var summary: String
  public var ingredients: [RecipeIngredient]
  /// Preparation steps, optionally containing `{index:label}` ingredient tags.
  /// Use `stepSegments(_:)` for tagged content or `plainTextSteps` for display as plain text.
  public var steps: [String]
  public var technique: Technique
  public var glass: Glass
  /// Ice the drink is served on. `.none` means served "up".
  public var ice: Ice
  public var tags: RecipeTags
  /// How the drink tastes, as people describe it. Every seed recipe has one; `nil` for shared or
  /// older user recipes, where the app estimates it from the ingredients.
  public var taste: RecipeTaste?
  /// Image slot. `nil` until art lands.
  public var image: ImageReference?
  /// Where the spec came from (the IBA page for IBA recipes; `nil` for classics).
  public var sourceURL: URL?
  /// Set on a recipe imported from a share link: the sender's recipe it copies. Lets a second
  /// open of the same link find the copy instead of importing it again.
  public var importedFrom: ShareOrigin?

  public init(
    id: RecipeID,
    name: String,
    aliases: [String]? = nil,
    source: RecipeSource,
    ibaCategory: IBACategory? = nil,
    remixedFrom: RecipeID? = nil,
    revision: Int = 1,
    summary: String,
    ingredients: [RecipeIngredient],
    steps: [String],
    technique: Technique,
    glass: Glass,
    ice: Ice,
    tags: RecipeTags,
    taste: RecipeTaste? = nil,
    image: ImageReference? = nil,
    sourceURL: URL? = nil,
    importedFrom: ShareOrigin? = nil
  ) {
    self.id = id
    self.name = name
    self.aliases = aliases
    self.source = source
    self.ibaCategory = ibaCategory
    self.remixedFrom = remixedFrom
    self.revision = revision
    self.summary = summary
    self.ingredients = ingredients
    self.steps = steps
    self.technique = technique
    self.glass = glass
    self.ice = ice
    self.tags = tags
    self.taste = taste
    self.image = image
    self.sourceURL = sourceURL
    self.importedFrom = importedFrom
  }

  /// `name`, then the aliases.
  public var allNames: [String] { [name] + (aliases ?? []) }

  /// Ingredients that go into the drink (everything that isn't a garnish).
  public var mixIngredients: [RecipeIngredient] { ingredients.filter { !$0.isGarnish } }

  /// Garnishes, kept in `ingredients` with `isGarnish == true`.
  public var garnishes: [RecipeIngredient] { ingredients.filter { $0.isGarnish } }

  /// A copy with every measured amount multiplied by `factor` (e.g. 2 for two servings).
  public func scaled(by factor: Double) -> Recipe {
    var copy = self
    copy.ingredients = ingredients.map { $0.scaled(by: factor) }
    return copy
  }
}

public typealias RecipeID = String

public enum RecipeSource: String, Codable, Hashable, Sendable, CaseIterable {
  /// IBA official cocktails (`iba-cocktails.json`).
  case iba
  /// Common cocktails that aren't on the IBA list: Gin & Tonic, Whisky Highball…
  /// (`common-cocktails.json`).
  case classic
  case user
}

public enum IBACategory: String, Codable, Hashable, Sendable, CaseIterable {
  case unforgettables
  case contemporaryClassics
  case newEra

  public var displayName: String {
    switch self {
    case .unforgettables: "The Unforgettables"
    case .contemporaryClassics: "Contemporary Classics"
    case .newEra: "New Era"
    }
  }
}

public enum ImageReference: Codable, Hashable, Sendable {
  /// Asset catalog name shipped with the app.
  case asset(String)
  /// File stored by the app (e.g. a photo a user took), relative to its container.
  case file(String)
}
