import Foundation

/// How well one ingredient stands in for another, from a perfect swap to "if you really want the
/// drink". Every fit has a score band; a relationship may give an exact `score` inside its band.
public enum Fit: String, Codable, CaseIterable, Comparable, Sendable {
  /// ~100%: nobody would notice (Cointreau for triple sec, your limes for lime juice).
  case equivalent
  /// ~90%: the same drink, slightly different (bourbon for rye).
  case close
  /// ~70%: a recognizably different drink that still works (Aperol for Campari).
  case works
  /// ~50%: only if you really want this drink tonight (soda for tonic).
  case lastResort

  /// The score used when a relationship gives none.
  public var defaultScore: Double {
    switch self {
    case .equivalent: 1
    case .close: 0.9
    case .works: 0.7
    case .lastResort: 0.5
    }
  }

  /// Scores this fit covers. Bands share their edges; a score on an edge belongs to the better
  /// fit (`init(score:)`).
  public var band: ClosedRange<Double> {
    switch self {
    case .equivalent: 0.95...1
    case .close: 0.8...0.95
    case .works: 0.6...0.8
    case .lastResort: Self.minimumScore...0.6
    }
  }

  /// No relationship scores below this: worse than a last resort isn't a substitute.
  public static let minimumScore = 0.3

  /// The fit whose band holds `score` (ties go to the better fit).
  public init(score: Double) {
    self =
      switch score {
      case 0.95...: .equivalent
      case 0.8..<0.95: .close
      case 0.6..<0.8: .works
      default: .lastResort
      }
  }

  public static func < (lhs: Self, rhs: Self) -> Bool {
    // Better fits sort first.
    allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
  }

  /// "~85%" for a score.
  public static func percent(_ score: Double) -> String { "~\(Int((score * 100).rounded()))%" }
}

/// "Having all of `from` gives you `yields`": limes give lime juice, sugar and water give simple
/// syrup. A homemade approximation has a lower `fit` (simple syrup made 2:1 isn't quite demerara
/// syrup). Derivations chain: the result of one can feed another.
public struct Derivation: Codable, Hashable, Sendable {
  /// Every input is needed. Staples (water) are always at hand.
  public var from: [IngredientKey]
  public var yields: IngredientKey
  /// One line on how to make it, shown in the app ("Squeeze the lemons").
  public var how: String?
  public var fit: Fit
  public var score: Double?
  /// A caveat shown with the result ("needs a juicer").
  public var note: String?

  public var effectiveScore: Double { score ?? fit.defaultScore }

  enum CodingKeys: String, CodingKey { case from, yields, how, fit, score, note }

  public init(
    from: [IngredientKey], yields: IngredientKey, how: String? = nil, fit: Fit = .equivalent,
    score: Double? = nil, note: String? = nil
  ) {
    self.from = from
    self.yields = yields
    self.how = how
    self.fit = fit
    self.score = score
    self.note = note
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    from = try c.decode([IngredientKey].self, forKey: .from)
    yields = try c.decode(IngredientKey.self, forKey: .yields)
    how = try c.decodeIfPresent(String.self, forKey: .how)
    fit = try c.decodeIfPresent(Fit.self, forKey: .fit) ?? .equivalent
    score = try c.decodeIfPresent(Double.self, forKey: .score)
    note = try c.decodeIfPresent(String.self, forKey: .note)
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(from, forKey: .from)
    try c.encode(yields, forKey: .yields)
    try c.encodeIfPresent(how, forKey: .how)
    if fit != .equivalent { try c.encode(fit, forKey: .fit) }
    try c.encodeIfPresent(score, forKey: .score)
    try c.encodeIfPresent(note, forKey: .note)
  }
}

/// Hierarchy: `kind` is a kind of `parent` (white rum is a rum). A recipe asking for the parent
/// accepts the kind at `asParent` (equivalent by default: "Rum" takes any rum). A recipe asking
/// for the kind accepts the parent at `asKind` (close by default: "Old Tom gin" takes your gin).
/// Kinds chain (a kind of a kind is a kind, at the product of the scores).
public struct KindOf: Codable, Hashable, Sendable {
  public var kind: IngredientKey
  public var parent: IngredientKey
  public var asParent: Fit
  public var asKind: Fit

  enum CodingKeys: String, CodingKey { case kind, parent = "of", asParent, asKind }

  public init(
    kind: IngredientKey, of parent: IngredientKey, asParent: Fit = .equivalent,
    asKind: Fit = .close
  ) {
    self.kind = kind
    self.parent = parent
    self.asParent = asParent
    self.asKind = asKind
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    kind = try c.decode(IngredientKey.self, forKey: .kind)
    parent = try c.decode(IngredientKey.self, forKey: .parent)
    asParent = try c.decodeIfPresent(Fit.self, forKey: .asParent) ?? .equivalent
    asKind = try c.decodeIfPresent(Fit.self, forKey: .asKind) ?? .close
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(kind, forKey: .kind)
    try c.encode(parent, forKey: .parent)
    if asParent != .equivalent { try c.encode(asParent, forKey: .asParent) }
    if asKind != .close { try c.encode(asKind, forKey: .asKind) }
  }
}

/// "Use `replacement` for `target`" at a fit, with an optional exact score and a short note shown
/// in the app ("rounder, sweeter"). `symmetric` also means the reverse, with the same fit and
/// note. Substitutions never chain: a substitute's substitute doesn't count.
public struct Substitution: Codable, Hashable, Sendable {
  public var replacement: IngredientKey
  public var target: IngredientKey
  public var fit: Fit
  public var score: Double?
  public var symmetric: Bool
  public var note: String?

  public var effectiveScore: Double { score ?? fit.defaultScore }

  enum CodingKeys: String, CodingKey {
    case replacement = "use", target = "for", fit, score, symmetric, note
  }

  public init(
    use replacement: IngredientKey, for target: IngredientKey, fit: Fit, score: Double? = nil,
    symmetric: Bool = false, note: String? = nil
  ) {
    self.replacement = replacement
    self.target = target
    self.fit = fit
    self.score = score
    self.symmetric = symmetric
    self.note = note
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    replacement = try c.decode(IngredientKey.self, forKey: .replacement)
    target = try c.decode(IngredientKey.self, forKey: .target)
    fit = try c.decode(Fit.self, forKey: .fit)
    score = try c.decodeIfPresent(Double.self, forKey: .score)
    symmetric = try c.decodeIfPresent(Bool.self, forKey: .symmetric) ?? false
    note = try c.decodeIfPresent(String.self, forKey: .note)
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(replacement, forKey: .replacement)
    try c.encode(target, forKey: .target)
    try c.encode(fit, forKey: .fit)
    try c.encodeIfPresent(score, forKey: .score)
    if symmetric { try c.encode(true, forKey: .symmetric) }
    try c.encodeIfPresent(note, forKey: .note)
  }

  /// This edge and, if symmetric, its reverse: the directed edges the engine uses.
  public var directed: [Substitution] {
    guard symmetric else { return [self] }
    var reverse = self
    reverse.replacement = target
    reverse.target = replacement
    return [self, reverse]
  }
}

/// The curated relationships between bar keys (`Resources/relationships.json`).
public struct Relationships: Codable, Sendable {
  public static let supportedSchemaVersion = 1

  /// Shape of the file. Bump on breaking format changes.
  public var schemaVersion: Int
  /// Content version. Bump whenever relationships are added or edited.
  public var revision: Int
  public var derivations: [Derivation]
  public var kinds: [KindOf]
  public var substitutions: [Substitution]

  public enum LoadError: Error, Equatable {
    case missingResource
    case unsupportedSchema(Int)
  }

  public init(
    schemaVersion: Int = supportedSchemaVersion, revision: Int = 1,
    derivations: [Derivation] = [], kinds: [KindOf] = [], substitutions: [Substitution] = []
  ) {
    self.schemaVersion = schemaVersion
    self.revision = revision
    self.derivations = derivations
    self.kinds = kinds
    self.substitutions = substitutions
  }

  public static func bundled() throws -> Relationships {
    guard let url = Bundle.module.url(forResource: "relationships", withExtension: "json") else {
      throw LoadError.missingResource
    }
    return try decode(Data(contentsOf: url))
  }

  public static func decode(_ data: Data) throws -> Relationships {
    let relationships = try JSONDecoder().decode(Relationships.self, from: data)
    guard relationships.schemaVersion == supportedSchemaVersion else {
      throw LoadError.unsupportedSchema(relationships.schemaVersion)
    }
    return relationships
  }
}
