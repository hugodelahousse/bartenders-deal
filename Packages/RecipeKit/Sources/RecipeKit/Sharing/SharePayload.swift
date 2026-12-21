import Foundation

/// What a share link carries: one recipe, or a recipe book with the recipes in it.
///
/// This is the canonical, versioned share format. The share service stores it as-is under a short
/// link and the receiving app decodes it with `SharePayload.decode(_:)`. Recipes are embedded in
/// full, seeded ones included, so a link renders on the web without the app and imports on any
/// version of it. Notes are never shared.
///
/// Versions: 1, the first format; 2 adds each recipe's `taste` (optional, so version 1 payloads
/// still decode, with no taste).
///
///     { "format": "bartendersdeal.share", "version": 2, "kind": "recipe",
///       "recipes": [ <Recipe> ], "sharedBy": "Hugo", "sharedAt": "2026-12-08T12:00:00Z" }
///     { …, "kind": "book", "book": { "title": "…", "entries": ["iba.negroni", "user.…"] },
///       "recipes": [ <every recipe in entries> ] }
public struct SharePayload: Codable, Hashable, Sendable {
  public static let format = "bartendersdeal.share"
  public static let currentVersion = 2

  public enum Kind: String, Codable, Hashable, Sendable {
    case recipe
    case book
  }

  public struct Book: Codable, Hashable, Sendable {
    public var title: String
    /// Recipe IDs in the sender's order. Each one is in `recipes`.
    public var entries: [RecipeID]

    public init(title: String, entries: [RecipeID]) {
      self.title = title
      self.entries = entries
    }
  }

  public var format: String
  public var version: Int
  public var kind: Kind
  public var recipes: [Recipe]
  public var book: Book?
  /// The display name the sender set ("Hugo"), if any. Not an account: nothing checks it.
  /// Optional and additive, so it stays version 1 (older apps ignore it).
  public var sharedBy: String?
  public var sharedAt: Date

  /// A payload for one recipe.
  public static func recipe(_ recipe: Recipe, sharedBy: String? = nil, sharedAt: Date = .now)
    -> SharePayload
  {
    SharePayload(
      kind: .recipe, recipes: [shareable(recipe)], book: nil, sharedBy: sharedBy,
      sharedAt: sharedAt)
  }

  /// A payload for a book: `recipes` in book order.
  public static func book(
    title: String, recipes: [Recipe], sharedBy: String? = nil, sharedAt: Date = .now
  ) -> SharePayload {
    SharePayload(
      kind: .book, recipes: recipes.map(shareable),
      book: Book(title: title, entries: recipes.map(\.id)), sharedBy: sharedBy, sharedAt: sharedAt)
  }

  init(kind: Kind, recipes: [Recipe], book: Book?, sharedBy: String?, sharedAt: Date) {
    format = Self.format
    version = Self.currentVersion
    self.kind = kind
    self.recipes = recipes
    self.book = book
    self.sharedBy = Self.displayName(sharedBy)
    self.sharedAt = sharedAt
  }

  /// A display name as shared: trimmed, at most `Limits.name` characters, `nil` if empty.
  public static func displayName(_ name: String?) -> String? {
    guard let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty
    else { return nil }
    return String(trimmed.prefix(Limits.name))
  }

  /// What leaves the device: no on-device image files, no record of where the sender got
  /// it, no aliases (seed data the receiving app has already, so the format doesn't change).
  private static func shareable(_ recipe: Recipe) -> Recipe {
    var copy = recipe
    if case .file = copy.image { copy.image = nil }
    copy.importedFrom = nil
    copy.aliases = nil
    return copy
  }

  // MARK: Encoding

  public func encoded() throws -> Data {
    try Self.encoder.encode(self)
  }

  /// Decodes and validates untrusted data (a downloaded share).
  public static func decode(_ data: Data) throws(ShareError) -> SharePayload {
    guard data.count <= Limits.encodedBytes else { throw .tooLarge }
    // Read the header first, so a newer format reads as "update the app", not as corrupt data.
    guard let header = try? decoder.decode(Header.self, from: data), header.format == format else {
      throw .unreadable
    }
    guard header.version <= currentVersion else { throw .newerVersion(header.version) }
    let payload: SharePayload
    do {
      payload = try decoder.decode(SharePayload.self, from: data)
    } catch {
      throw .unreadable
    }
    try payload.validate()
    return payload
  }

  /// The checks `decode` runs. Public so a sender can check before uploading.
  public func validate() throws(ShareError) {
    guard format == Self.format, version <= Self.currentVersion else { throw .unreadable }
    guard !recipes.isEmpty, recipes.count <= Limits.recipes else { throw .invalid("recipe count") }
    if let sharedBy {
      guard Self.displayName(sharedBy) == sharedBy else { throw .invalid("sharedBy") }
    }
    guard Set(recipes.map(\.id)).count == recipes.count else { throw .invalid("duplicate recipe") }
    for recipe in recipes { try Self.validate(recipe) }
    switch kind {
    case .recipe:
      guard recipes.count == 1, book == nil else { throw .invalid("recipe share shape") }
    case .book:
      guard let book else { throw .invalid("missing book") }
      guard book.title.count <= Limits.shortText else { throw .invalid("book title") }
      let ids = Set(recipes.map(\.id))
      guard book.entries.count == ids.count, Set(book.entries) == ids else {
        throw .invalid("book entries")
      }
    }
  }

  private static func validate(_ recipe: Recipe) throws(ShareError) {
    let name = recipe.name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !recipe.id.isEmpty, recipe.id.count <= Limits.shortText,
      !name.isEmpty, recipe.name.count <= Limits.shortText,
      recipe.summary.count <= Limits.longText,
      !recipe.ingredients.isEmpty || !recipe.steps.isEmpty,
      recipe.ingredients.count <= Limits.listItems, recipe.steps.count <= Limits.listItems,
      recipe.ingredients.allSatisfy({
        !$0.name.isEmpty && $0.name.count <= Limits.shortText
          && ($0.note?.count ?? 0) <= Limits.shortText
      }),
      recipe.steps.allSatisfy({ $0.count <= Limits.longText })
    else { throw .invalid("recipe \(recipe.id)") }
  }

  public enum Limits {
    /// The share service rejects bigger uploads too.
    public static let encodedBytes = 512 * 1024
    public static let recipes = 300
    public static let listItems = 60
    public static let shortText = 200
    /// A display name (`sharedBy`).
    public static let name = 40
    public static let longText = 2_000
  }

  private struct Header: Decodable {
    var format: String
    var version: Int
  }

  private static var encoder: JSONEncoder {
    let e = JSONEncoder()
    e.outputFormatting = .sortedKeys
    e.dateEncodingStrategy = .iso8601
    return e
  }

  private static var decoder: JSONDecoder {
    let d = JSONDecoder()
    d.dateDecodingStrategy = .iso8601
    return d
  }
}

/// Why a share couldn't be read.
public enum ShareError: Error, Hashable, Sendable {
  /// Not a Last Word share, or corrupt.
  case unreadable
  /// Made by a newer version of the app.
  case newerVersion(Int)
  case tooLarge
  /// Well-formed but breaks a rule (`SharePayload.validate()`); the string is for logs.
  case invalid(String)
}

/// Where an imported recipe came from: the sender's recipe ID, the revision imported, and the
/// sender's display name if they set one.
public struct ShareOrigin: Codable, Hashable, Sendable {
  public var recipeID: RecipeID
  public var revision: Int
  public var sharedBy: String?

  public init(recipeID: RecipeID, revision: Int, sharedBy: String? = nil) {
    self.recipeID = recipeID
    self.revision = revision
    self.sharedBy = sharedBy
  }
}
