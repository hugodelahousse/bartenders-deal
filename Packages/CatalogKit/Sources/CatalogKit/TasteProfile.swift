import Foundation

/// Someone's palate, learned from what they do (journey 6, `docs/user-journeys.md`). Never a
/// questionnaire: every signal is something they already did or tapped once.
///
/// - Day one: the drinks their bar can make and the drinks they saved say something before they've
///   made anything; one tap on a drink they already love says more.
/// - Then: drinks made, and the one-tap feedback after making one ("Again", "Fine", "Not for me").
///
/// Ranking compares a drink with every drink they reacted to, near ones counting most, so liking
/// both Negronis and Piña Coladas doesn't average into liking neither. "Your taste" is the
/// weighted mean of what they like.
public struct TasteProfile: Sendable {
  /// One thing someone did with a drink.
  public enum Signal: Hashable, Sendable {
    /// Tapped in "Tap drinks you already love".
    case loved
    /// Saved to their book.
    case saved
    /// Made, `count` times, without saying how it was.
    case made(count: Int)
    /// The feedback after making it.
    case again, fine, notForMe
    /// Their bar can make it. Weak: having the bottles hints at what they drink.
    case canMake

    /// How much the signal says, and which way. Feedback outweighs what it follows.
    public var weight: Double {
      switch self {
      case .loved: 3
      case .again: 3
      case .fine: 1
      case .notForMe: -3
      case .saved: 1.5
      case .made(let count): min(Double(count), 3)
      case .canMake: 0.25
      }
    }
  }

  /// A drink they reacted to, and how much it counts (negative: they don't like it).
  public struct Point: Hashable, Sendable {
    public var id: String
    public var taste: Taste
    public var weight: Double
  }

  public let points: [Point]
  /// How much of it comes from what they chose (loved, saved, made, feedback), rather than from
  /// their bar alone. Below `confidentWeight`, Explore offers "Tap drinks you already love".
  public let chosenWeight: Double

  /// `signals` per drink ID; drinks without a taste are skipped. Feedback replaces what it's
  /// feedback on: "Not for me" on a made drink isn't also a point in its favour.
  public init(signals: [String: [Signal]], tastes: [String: Taste]) {
    var chosen = 0.0
    points = signals.keys.sorted().compactMap { id in
      guard let taste = tastes[id], let signals = signals[id], !signals.isEmpty else { return nil }
      let feedback = signals.filter { [.again, .fine, .notForMe].contains($0) }
      let counted =
        feedback.isEmpty
        ? signals : signals.filter { if case .made = $0 { false } else { true } }
      let weight =
        feedback.contains(.notForMe)
        ? Signal.notForMe.weight
        : counted.reduce(0) { $0 + $1.weight }
      chosen += counted.filter { $0 != .canMake }.reduce(0) { $0 + abs($1.weight) }
      return weight == 0 ? nil : Point(id: id, taste: taste, weight: weight)
    }
    chosenWeight = chosen
  }

  /// "Your taste": what they like, on the six axes. `nil` with nothing to go on.
  public var taste: Taste? { Taste.mean(points.map { ($0.taste, $0.weight) }) }

  public static let confidentWeight = 3.0

  public var isConfident: Bool { chosenWeight >= Self.confidentWeight }

  /// How near `taste` sits to what they like and away from what they don't. Only for ordering;
  /// never shown.
  public func affinity(_ taste: Taste) -> Double {
    points.reduce(0) { total, point in
      let d = taste.distance(to: point.taste)
      return total + point.weight * exp(-(d * d) / (2 * Self.radius * Self.radius))
    }
  }

  /// How far a reaction reaches: drinks within about this distance count as "like it".
  static let radius = 0.35

  /// Below this a drink is too far from anything they like to suggest: the reach fades, it never
  /// quite reaches zero.
  public static let minimumAffinity = 0.05

  /// The drinks they'd like, best first, excluding those they've reacted to.
  public func suggestions(from tastes: [String: Taste], limit: Int = 10) -> [String] {
    let known = Set(points.map(\.id))
    var scored: [(id: String, affinity: Double)] = []
    for (id, taste) in tastes where !known.contains(id) {
      let affinity = affinity(taste)
      if affinity >= Self.minimumAffinity { scored.append((id, affinity)) }
    }
    scored.sort { $0.affinity != $1.affinity ? $0.affinity > $1.affinity : $0.id < $1.id }
    return scored.prefix(limit).map(\.id)
  }
}
