import Foundation

/// How a drink tastes, as a person describes it: each profile from 0 (not there) to 3 (a lot).
/// Several can be strong at once: a Gin & Tonic is bitter and sweet.
///
/// Seed recipes are curated (written as a bartender would describe the drink, and checked by a
/// seed test); user recipes get it from the taste input. It's the source of truth: an estimate
/// from the ingredients is only a fallback for recipes without one (shared or older recipes).
///
/// Encoded as a small object without the zeros: `{"bitter": 2, "sweet": 2}`.
public struct RecipeTaste: Codable, Hashable, Sendable {
  public enum Profile: String, Codable, CaseIterable, Sendable {
    case sweet, sour, bitter, boozy, herbal, fruity
  }

  /// 0 none, 1 a little, 2 clearly, 3 a lot.
  public static let levels = 0...3

  private var values: [Profile: Int]

  public init(_ values: [Profile: Int] = [:]) {
    self.values = values.compactMapValues { level in
      let clamped = min(max(level, Self.levels.lowerBound), Self.levels.upperBound)
      return clamped == 0 ? nil : clamped
    }
  }

  public subscript(profile: Profile) -> Int {
    get { values[profile] ?? 0 }
    set { self = RecipeTaste(values.merging([profile: newValue]) { $1 }) }
  }

  /// True when no profile is set.
  public var isEmpty: Bool { values.isEmpty }

  #if !hasFeature(Embedded)  // no Codable in the website's build (Packages/PlateWasm)
  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: Key.self)
    var values: [Profile: Int] = [:]
    for profile in Profile.allCases {
      values[profile] = try container.decodeIfPresent(Int.self, forKey: Key(profile))
    }
    self.init(values)
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: Key.self)
    for profile in Profile.allCases where self[profile] > 0 {
      try container.encode(self[profile], forKey: Key(profile))
    }
  }

  private struct Key: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init(_ profile: Profile) { stringValue = profile.rawValue }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
  }
  #endif
}
