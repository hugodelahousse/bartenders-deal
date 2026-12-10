import Foundation

/// The six things a drink tastes of, as journey 6 shows them (`docs/user-journeys.md`). Fixed, so a
/// drink and a palate can be compared on the same scale everywhere.
public enum TasteAxis: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
  case sweet, sour, bitter, boozy, herbal, fruity

  public var id: Self { self }

  /// "Sweet", "Boozy".
  public var title: String { rawValue.capitalized }

  /// How a drink compares with another on this axis, in words: "lighter", "more bitter".
  public func comparison(_ direction: TasteDirection) -> String {
    switch (self, direction) {
    case (.boozy, .less): "lighter"
    case (.boozy, .more): "stronger"
    case (.sweet, .less): "drier"
    case (.sweet, .more): "sweeter"
    case (.sour, .less): "less sour"
    case (.sour, .more): "more sour"
    case (.bitter, .less): "less bitter"
    case (.bitter, .more): "more bitter"
    case (.herbal, .less): "less herbal"
    case (.herbal, .more): "more herbal"
    case (.fruity, .less): "less fruity"
    case (.fruity, .more): "fruitier"
    }
  }
}

public enum TasteDirection: String, Codable, Hashable, Sendable {
  case less, more
}

/// A taste on the six axes, each 0…1: a drink's, or a palate's. Never shown as a number; the UI
/// draws it as bars and says it in words (`headline`, `difference(from:)`).
public struct Taste: Hashable, Codable, Sendable {
  private var values: [Double]

  public init(_ values: [TasteAxis: Double] = [:]) {
    self.values = TasteAxis.allCases.map { min(max(values[$0] ?? 0, 0), 1) }
  }

  public subscript(axis: TasteAxis) -> Double {
    get { values[Self.index(axis)] }
    set { values[Self.index(axis)] = min(max(newValue, 0), 1) }
  }

  private static func index(_ axis: TasteAxis) -> Int {
    TasteAxis.allCases.firstIndex(of: axis)!
  }

  /// How far apart two tastes are. Strength counts double: it's what people notice first.
  public func distance(to other: Taste) -> Double {
    distance(to: other, ignoring: [])
  }

  public func distance(to other: Taste, ignoring axes: Set<TasteAxis>) -> Double {
    TasteAxis.allCases.reduce(0.0) { total, axis in
      guard !axes.contains(axis) else { return total }
      let d = self[axis] - other[axis]
      return total + d * d * (axis == .boozy ? 2 : 1)
    }.squareRoot()
  }

  /// The axes that stand out, strongest first: at most two at or above `threshold`, or the single
  /// strongest flavour when none does. "Bitter · Boozy" in a list row.
  ///
  /// Nearly every cocktail is somewhat sweet, so sweetness says the least: it ranks behind the
  /// other axes unless it leads them by `sweetMargin`, and ties go to the other axis. A Gin &
  /// Tonic reads "Bitter", an Americano "Bitter · Sweet". Strength alone never stands in for a
  /// flavour: a mild highball reads by its flavour, not "Boozy".
  public func headline(threshold: Double = 0.45, sweetMargin: Double = 0.15) -> [TasteAxis] {
    func rank(_ axis: TasteAxis) -> Double { self[axis] - (axis == .sweet ? sweetMargin : 0) }
    let sorted = TasteAxis.allCases.sorted { rank($0) > rank($1) }
    let strong = sorted.filter { self[$0] >= threshold }.prefix(2)
    if !strong.isEmpty { return Array(strong) }
    return Array(sorted.filter { $0 != .boozy }.prefix(1))
  }

  /// The one axis where this taste differs most from `other`, if it clearly does: "lighter" for a
  /// Spritz next to a Negroni.
  public func difference(from other: Taste, threshold: Double = 0.15)
    -> (axis: TasteAxis, direction: TasteDirection)?
  {
    let (axis, delta) = TasteAxis.allCases.map { ($0, self[$0] - other[$0]) }
      .max { abs($0.1) < abs($1.1) }!
    guard abs(delta) >= threshold else { return nil }
    return (axis, delta < 0 ? .less : .more)
  }

  /// The weighted mean of `tastes`; weights at or below zero are left out.
  public static func mean(_ tastes: [(taste: Taste, weight: Double)]) -> Taste? {
    let positive = tastes.filter { $0.weight > 0 }
    let total = positive.reduce(0) { $0 + $1.weight }
    guard total > 0 else { return nil }
    var mean = Taste()
    for axis in TasteAxis.allCases {
      mean[axis] = positive.reduce(0) { $0 + $1.taste[axis] * $1.weight } / total
    }
    return mean
  }
}

/// What one ingredient brings to a drink: its alcohol, and its flavour per millilitre at full
/// strength (0…1 on every axis but boozy, which comes from `abv`).
public struct IngredientTaste: Hashable, Codable, Sendable {
  /// Percent alcohol by volume.
  public var abv: Double
  public var sweet: Double
  public var sour: Double
  public var bitter: Double
  public var herbal: Double
  public var fruity: Double

  public init(
    abv: Double = 0, sweet: Double = 0, sour: Double = 0, bitter: Double = 0, herbal: Double = 0,
    fruity: Double = 0
  ) {
    self.abv = abv
    self.sweet = sweet
    self.sour = sour
    self.bitter = bitter
    self.herbal = herbal
    self.fruity = fruity
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    func value(_ key: CodingKeys) throws -> Double {
      try c.decodeIfPresent(Double.self, forKey: key) ?? 0
    }
    self.init(
      abv: try value(.abv), sweet: try value(.sweet), sour: try value(.sour),
      bitter: try value(.bitter), herbal: try value(.herbal), fruity: try value(.fruity))
  }

  func flavour(_ axis: TasteAxis) -> Double {
    switch axis {
    case .sweet: sweet
    case .sour: sour
    case .bitter: bitter
    case .herbal: herbal
    case .fruity: fruity
    case .boozy: 0
    }
  }
}

/// Every catalog ingredient's taste (`taste.json`), and how a drink's ingredients blend.
public struct TasteTable: Sendable {
  public struct File: Codable, Sendable {
    public var schemaVersion: Int
    public var revision: Int
    public var ingredients: [IngredientKey: IngredientTaste]

    private enum CodingKeys: String, CodingKey { case schemaVersion, revision, ingredients }

    public init(from decoder: any Decoder) throws {
      let c = try decoder.container(keyedBy: CodingKeys.self)
      schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
      revision = try c.decode(Int.self, forKey: .revision)
      // Keyed by raw strings in JSON; `IngredientKey` isn't a `CodingKeyRepresentable`.
      ingredients = Dictionary(
        uniqueKeysWithValues: try c.decode([String: IngredientTaste].self, forKey: .ingredients)
          .map { (IngredientKey($0.key), $0.value) })
    }

    public func encode(to encoder: any Encoder) throws {
      var c = encoder.container(keyedBy: CodingKeys.self)
      try c.encode(schemaVersion, forKey: .schemaVersion)
      try c.encode(revision, forKey: .revision)
      try c.encode(
        Dictionary(uniqueKeysWithValues: ingredients.map { ($0.key.rawValue, $0.value) }),
        forKey: .ingredients)
    }
  }

  public enum LoadError: Error, Equatable {
    case missingResource
    case unsupportedSchema(Int)
  }

  public static let supportedSchemaVersion = 1

  public let file: File

  public init(_ file: File) { self.file = file }

  public static let bundled: TasteTable = {
    do {
      return try TasteTable.load()
    } catch {
      fatalError("Bundled taste.json failed to load: \(error)")
    }
  }()

  public static func load() throws -> TasteTable {
    guard let url = Bundle.module.url(forResource: "taste", withExtension: "json") else {
      throw LoadError.missingResource
    }
    return try decode(Data(contentsOf: url))
  }

  public static func decode(_ data: Data) throws -> TasteTable {
    let file = try JSONDecoder().decode(File.self, from: data)
    guard file.schemaVersion == supportedSchemaVersion else {
      throw LoadError.unsupportedSchema(file.schemaVersion)
    }
    return TasteTable(file)
  }

  public subscript(key: IngredientKey) -> IngredientTaste? { file.ingredients[key] }

  /// One measured part of a drink: what it is, and about how much of it goes in.
  public struct Pour: Hashable, Sendable {
    /// Any of these (an "or" line): their tastes are averaged.
    public var keys: [IngredientKey]
    public var millilitres: Double

    public init(_ keys: [IngredientKey], millilitres: Double) {
      self.keys = keys
      self.millilitres = millilitres
    }
  }

  /// How much a technique waters a drink down: melted ice as a share of what was poured.
  public static func dilution(_ technique: String) -> Double {
    switch technique {
    case "build": 0.15
    case "stir": 0.25
    case "shake", "muddle", "swizzle": 0.35
    case "blend": 0.6
    default: 0.25
    }
  }

  /// Where each axis reads "full": a blend's per-millilitre flavour at this level, or this ABV,
  /// counts as 1. About the 95th percentile of the bundled drinks, so only the strongest few on
  /// each axis reach the top.
  static let fullScale: [TasteAxis: Double] = [
    .sweet: 0.31, .sour: 0.24, .bitter: 0.26, .herbal: 0.32, .fruity: 0.37, .boozy: 30,
  ]

  /// A drink's taste: its pours blended by volume, watered down by its technique. Unknown
  /// ingredients count as water. `nil` when nothing measurable goes in.
  public func taste(of pours: [Pour], technique: String) -> Taste? {
    let total = pours.reduce(0) { $0 + $1.millilitres }
    guard total > 0 else { return nil }
    let diluted = total * (1 + Self.dilution(technique))
    var sums: [TasteAxis: Double] = [:]
    var alcohol = 0.0
    for pour in pours {
      let tastes = pour.keys.compactMap { self[$0] }
      guard !tastes.isEmpty else { continue }
      let n = Double(tastes.count)
      for axis in TasteAxis.allCases where axis != .boozy {
        sums[axis, default: 0] += tastes.reduce(0) { $0 + $1.flavour(axis) } / n * pour.millilitres
      }
      alcohol += tastes.reduce(0) { $0 + $1.abv } / n * pour.millilitres
    }
    var values = sums.mapValues { $0 / diluted }
    values[.boozy] = alcohol / diluted
    return Taste(
      Dictionary(uniqueKeysWithValues: values.map { ($0.key, $0.value / Self.fullScale[$0.key]!) }))
  }
}
