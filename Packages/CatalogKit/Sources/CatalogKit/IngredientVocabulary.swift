import Foundation

/// The identity of something you can keep in a bar: one key per bottle, fruit or staple, shared
/// by every recipe wording it satisfies ("London dry gin" and "Gin" are both `gin`).
///
/// Keys are what bars store (and sync), so they never change meaning. A finer key is added next
/// to an old one and derives from it (`lemon-juice` from `lemon`), so stored bars keep working.
/// Wordings no ingredient lists become their own key (`yuzu juice`), so user recipes still match
/// exactly.
public struct IngredientKey: RawRepresentable, Hashable, Comparable, Codable, Sendable {
  public let rawValue: String

  public init(rawValue: String) { self.rawValue = rawValue }
  public init(_ rawValue: String) { self.rawValue = rawValue }

  public init(from decoder: any Decoder) throws {
    rawValue = try decoder.singleValueContainer().decode(String.self)
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(rawValue)
  }

  public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

extension IngredientKey: ExpressibleByStringLiteral {
  public init(stringLiteral value: String) { self.init(value) }
}

extension IngredientKey: CustomStringConvertible {
  public var description: String { rawValue }
}

/// The shelves of the bar picker, in display order.
public enum IngredientShelf: String, Codable, CaseIterable, Identifiable, Sendable {
  case spirits, liqueurs, vermouthAndWine, bitters, syrups, juiceAndFresh, mixers, dairyAndEgg
  case other

  public var id: Self { self }

  public var title: String {
    CatalogTranslations.current?.shelf(self) ?? englishTitle
  }

  var englishTitle: String {
    switch self {
    case .spirits: "Spirits"
    case .liqueurs: "Liqueurs"
    case .vermouthAndWine: "Vermouth & wine"
    case .bitters: "Bitters"
    case .syrups: "Syrups & sugar"
    case .juiceAndFresh: "Juice & fresh"
    case .mixers: "Mixers"
    case .dairyAndEgg: "Dairy & egg"
    case .other: "Other"
    }
  }
}

/// One ingredient a bar can hold, as listed in `ingredients.json`.
public struct IngredientInfo: Codable, Hashable, Sendable, Identifiable {
  public var id: IngredientKey
  /// Shown in the picker and in "Missing: …".
  public var name: String
  public var shelf: IngredientShelf
  /// Normalized recipe wordings that mean this key, besides `name` itself
  /// (`IngredientVocabulary.normalize`).
  public var names: [String]
  /// The catalog items this key stands for: their art, scan matches and ingredient page.
  public var items: [CatalogItemID]
  /// Offered in the bar picker. `false` for keys you normally make rather than buy (lemon juice,
  /// honey syrup) and generic keys only recipes ask for ("Rum"). Still valid in a bar.
  public var listed: Bool
  /// Always at hand (water): never asked for, never missing.
  public var staple: Bool

  enum CodingKeys: String, CodingKey { case id, name, shelf, names, items, listed, staple }

  public init(
    id: IngredientKey, name: String, shelf: IngredientShelf, names: [String] = [],
    items: [CatalogItemID] = [], listed: Bool = true, staple: Bool = false
  ) {
    self.id = id
    self.name = name
    self.shelf = shelf
    self.names = names
    self.items = items
    self.listed = listed
    self.staple = staple
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(IngredientKey.self, forKey: .id)
    name = try c.decode(String.self, forKey: .name)
    shelf = try c.decode(IngredientShelf.self, forKey: .shelf)
    names = try c.decodeIfPresent([String].self, forKey: .names) ?? []
    items = try c.decodeIfPresent([CatalogItemID].self, forKey: .items) ?? []
    listed = try c.decodeIfPresent(Bool.self, forKey: .listed) ?? true
    staple = try c.decodeIfPresent(Bool.self, forKey: .staple) ?? false
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(id, forKey: .id)
    try c.encode(name, forKey: .name)
    try c.encode(shelf, forKey: .shelf)
    if !names.isEmpty { try c.encode(names, forKey: .names) }
    if !items.isEmpty { try c.encode(items, forKey: .items) }
    if !listed { try c.encode(false, forKey: .listed) }
    if staple { try c.encode(true, forKey: .staple) }
  }
}

/// The bar vocabulary (`Resources/ingredients.json`): every key a bar can hold, and which recipe
/// wordings each one satisfies.
///
/// Wordings are normalized (case, diacritics, spacing, a leading "fresh") and looked up among the
/// keys' names. "X or Y" lines map to several keys through `alternatives`. A wording nothing
/// lists becomes its own key, so new recipes still match exactly.
public struct IngredientVocabulary: Sendable {
  public struct File: Codable, Sendable {
    public var schemaVersion: Int
    /// Normalized wordings satisfied by any one of several keys ("bourbon or rye whiskey").
    public var alternatives: [String: [IngredientKey]]
    /// In display order within each shelf.
    public var ingredients: [IngredientInfo]
  }

  public static let supportedSchemaVersion = 1

  public let file: File
  /// In file order.
  public var ingredients: [IngredientInfo] { file.ingredients }
  private let byKey: [IngredientKey: IngredientInfo]
  private let byName: [String: [IngredientKey]]
  private let byItem: [CatalogItemID: [IngredientKey]]

  public enum LoadError: Error, Equatable {
    case missingResource
    case unsupportedSchema(Int)
    case duplicateKey(IngredientKey)
    case duplicateName(String)
  }

  public init(_ file: File) throws {
    guard file.schemaVersion == Self.supportedSchemaVersion else {
      throw LoadError.unsupportedSchema(file.schemaVersion)
    }
    var byKey: [IngredientKey: IngredientInfo] = [:]
    var byName: [String: [IngredientKey]] = [:]
    var byItem: [CatalogItemID: [IngredientKey]] = [:]
    for info in file.ingredients {
      guard byKey.updateValue(info, forKey: info.id) == nil else {
        throw LoadError.duplicateKey(info.id)
      }
      for name in Set([Self.normalize(info.name)] + info.names) {
        guard byName.updateValue([info.id], forKey: name) == nil else {
          throw LoadError.duplicateName(name)
        }
      }
      for item in info.items { byItem[item, default: []].append(info.id) }
    }
    for (name, keys) in file.alternatives {
      guard byName.updateValue(keys, forKey: name) == nil else {
        throw LoadError.duplicateName(name)
      }
    }
    self.file = file
    self.byKey = byKey
    self.byName = byName
    self.byItem = byItem
  }

  public static func bundled() throws -> IngredientVocabulary {
    guard let url = Bundle.module.url(forResource: "ingredients", withExtension: "json") else {
      throw LoadError.missingResource
    }
    let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
    return try IngredientVocabulary(CatalogTranslations.current?.translated(file) ?? file)
  }

  public static func decode(_ data: Data) throws -> IngredientVocabulary {
    try IngredientVocabulary(JSONDecoder().decode(File.self, from: data))
  }

  /// The keys that satisfy a recipe line. Any one of them is enough: "Bourbon or rye whiskey" →
  /// `[bourbon, rye]`. Never empty: an unknown wording is its own key.
  public func keys(forIngredient name: String) -> [IngredientKey] {
    let normalized = Self.normalize(name)
    return byName[normalized] ?? [IngredientKey(normalized)]
  }

  /// Whether `name` is listed (as opposed to falling back to its own key).
  public func knows(_ name: String) -> Bool { byName[Self.normalize(name)] != nil }

  public func info(_ key: IngredientKey) -> IngredientInfo? { byKey[key] }

  /// The listed name, or the key itself capitalized for wordings nothing lists.
  public func displayName(of key: IngredientKey) -> String {
    byKey[key]?.name ?? key.rawValue.prefix(1).uppercased() + key.rawValue.dropFirst()
  }

  public func shelf(of key: IngredientKey) -> IngredientShelf { byKey[key]?.shelf ?? .other }

  public func isStaple(_ key: IngredientKey) -> Bool { byKey[key]?.staple ?? false }

  /// Unknown keys (from user recipes) are listed: the picker offers whatever recipes use.
  public func isListed(_ key: IngredientKey) -> Bool { byKey[key]?.listed ?? true }

  /// The keys that stand for a catalog item, in file order (`cat.spices` → nutmeg, cloves…).
  public func keys(forItem id: CatalogItemID) -> [IngredientKey] { byItem[id] ?? [] }

  /// Lowercased, diacritics folded, single-spaced, without a leading "fresh".
  public static func normalize(_ name: String) -> String {
    var text = name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
      .lowercased()
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    if text.hasPrefix("fresh ") { text.removeFirst("fresh ".count) }
    return text
  }
}
