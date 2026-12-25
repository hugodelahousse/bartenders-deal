import Foundation

/// A plain-language taste search, Explore's search field (journey 6): "something like a Negroni
/// but lighter", "bitter and boozy", "like a daiquiri, less sour", and the same in French (#247):
/// "comme un Negroni mais plus léger", "amer et corsé", "moins sucré". Read with a small fixed
/// vocabulary, so it works offline, instantly and the same every time; text it doesn't
/// understand is left to the name search.
public struct TasteQuery: Hashable, Sendable {
  /// The drink it's like, by ID.
  public var anchor: String?
  /// How it should differ from the anchor: "lighter" is `.boozy: .less`.
  public var shifts: [TasteAxis: TasteDirection]
  /// Axes it should be strong on, without an anchor: "bitter and boozy".
  public var wants: Set<TasteAxis>

  public init(
    anchor: String? = nil, shifts: [TasteAxis: TasteDirection] = [:], wants: Set<TasteAxis> = []
  ) {
    self.anchor = anchor
    self.shifts = shifts
    self.wants = wants
  }

  /// Reads `text`, finding drink names among `names` (ID → every name it goes by). `nil` when it says nothing
  /// about taste, so a plain "negroni" stays a name search.
  public static func parse(_ text: String, names: [String: [String]]) -> TasteQuery? {
    let words = normalize(text)
    var query = TasteQuery()
    var rest = " \(words.joined(separator: " ")) "

    // "like a negroni", "comme un negroni": the longest drink name after "like".
    if let range = rest.range(of: " like ") ?? rest.range(of: " comme ")
      ?? rest.range(of: " genre ") ?? rest.range(of: " facon ")
    {
      let after = " " + rest[range.upperBound...]
      var match: (id: String, name: String)?
      for (id, name) in names.lazy.flatMap({ id, all in all.lazy.map { (id, $0) } }) {
        let padded = " " + normalize(name).joined(separator: " ") + " "
        guard after.contains(padded) else { continue }
        if let best = match,
          best.name.count > padded.count || (best.name.count == padded.count && best.id < id)
        {
          continue
        }
        match = (id, padded)
      }
      if let (id, name) = match {
        query.anchor = id
        rest = rest.replacingOccurrences(of: name, with: " ")
      }
    }

    for (phrase, axis, direction) in shiftPhrases where rest.contains(" \(phrase) ") {
      query.shifts[axis] = direction
      rest = rest.replacingOccurrences(of: " \(phrase) ", with: " ")
    }
    if query.anchor == nil {
      // No drink to compare with: "lighter" means light, "less sweet" means not sweet. Keep the
      // shifts as constraints, and read plain taste words as wants.
      for (word, axis) in wantWords where rest.contains(" \(word) ") { query.wants.insert(axis) }
    }
    return query.anchor == nil && query.shifts.isEmpty && query.wants.isEmpty ? nil : query
  }

  /// Phrases for a shift, longest first so "less sweet" wins over "sweet".
  static let shiftPhrases: [(String, TasteAxis, TasteDirection)] = [
    ("less boozy", .boozy, .less), ("lower abv", .boozy, .less), ("less strong", .boozy, .less),
    ("more boozy", .boozy, .more), ("less sweet", .sweet, .less), ("more sweet", .sweet, .more),
    ("less sour", .sour, .less), ("more sour", .sour, .more), ("less tart", .sour, .less),
    ("more tart", .sour, .more), ("less bitter", .bitter, .less), ("more bitter", .bitter, .more),
    ("less herbal", .herbal, .less), ("more herbal", .herbal, .more),
    ("less fruity", .fruity, .less), ("more fruity", .fruity, .more),
    ("lighter", .boozy, .less), ("weaker", .boozy, .less), ("softer", .boozy, .less),
    ("stronger", .boozy, .more), ("boozier", .boozy, .more), ("sweeter", .sweet, .more),
    ("drier", .sweet, .less), ("sourer", .sour, .more), ("tarter", .sour, .more),
    ("fruitier", .fruity, .more),
    // French, folded, the comparative before the plain word ("plus leger" before "leger")
    ("moins alcoolise", .boozy, .less), ("moins alcoolisee", .boozy, .less),
    ("moins fort", .boozy, .less), ("moins forte", .boozy, .less), ("moins corse", .boozy, .less),
    ("plus alcoolise", .boozy, .more), ("plus fort", .boozy, .more), ("plus forte", .boozy, .more),
    ("plus corse", .boozy, .more), ("plus leger", .boozy, .less), ("plus legere", .boozy, .less),
    ("moins sucre", .sweet, .less), ("moins sucree", .sweet, .less), ("plus sucre", .sweet, .more),
    ("plus sucree", .sweet, .more), ("plus sec", .sweet, .less), ("plus seche", .sweet, .less),
    ("moins acide", .sour, .less), ("plus acide", .sour, .more), ("moins acidule", .sour, .less),
    ("plus acidule", .sour, .more), ("moins amer", .bitter, .less), ("moins amere", .bitter, .less),
    ("plus amer", .bitter, .more), ("plus amere", .bitter, .more),
    ("moins herbace", .herbal, .less), ("plus herbace", .herbal, .more),
    ("moins fruite", .fruity, .less), ("plus fruite", .fruity, .more),
    ("sans alcool", .boozy, .less), ("peu alcoolise", .boozy, .less), ("leger", .boozy, .less),
    ("legere", .boozy, .less),
  ]

  static let wantWords: [(String, TasteAxis)] = [
    ("sweet", .sweet), ("sour", .sour), ("tart", .sour), ("citrusy", .sour), ("bitter", .bitter),
    ("boozy", .boozy), ("strong", .boozy), ("spirit forward", .boozy), ("herbal", .herbal),
    ("fruity", .fruity), ("tropical", .fruity),
    // French, folded
    ("sucre", .sweet), ("sucree", .sweet), ("acide", .sour), ("acidule", .sour),
    ("acidulee", .sour), ("amer", .bitter), ("amere", .bitter), ("corse", .boozy),
    ("corsee", .boozy), ("fort", .boozy), ("forte", .boozy), ("herbace", .herbal),
    ("herbacee", .herbal), ("fruite", .fruity), ("fruitee", .fruity), ("exotique", .fruity),
  ]

  /// Drinks that answer the query, best first: near the anchor on every axis it doesn't shift and
  /// clearly shifted on those it does, or strongest on what it wants.
  ///
  /// - Parameter kinship: how much each drink is made like the anchor, 0 to 1 (shared bottles and
  ///   their families). It counts alongside taste, so "like a Negroni but lighter" leads with the
  ///   Campari family, not every bitter highball. Ignored without an anchor.
  public func rank(
    _ tastes: [String: Taste], kinship: [String: Double] = [:], limit: Int = 10
  ) -> [String] {
    let anchorTaste = anchor.flatMap { tastes[$0] }
    let scored: [(String, Double)] = tastes.compactMap { id, taste in
      guard id != anchor else { return nil }
      for (axis, direction) in shifts {
        let reference = anchorTaste?[axis] ?? 0.5
        let delta = taste[axis] - reference
        guard direction == .less ? delta <= -Self.margin : delta >= Self.margin else {
          return nil
        }
      }
      if let anchorTaste {
        let distance = taste.distance(to: anchorTaste, ignoring: Set(shifts.keys))
        return (id, -distance + Self.kinshipWeight * (kinship[id] ?? 0))
      }
      let score = wants.reduce(0) { $0 + taste[$1] }
      guard wants.isEmpty || wants.allSatisfy({ taste[$0] >= 0.4 }) else { return nil }
      return (id, score)
    }
    return scored.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }.prefix(limit).map(\.0)
  }

  /// How much a fully shared make-up is worth against taste distance (which runs about 0 to 1.5).
  static let kinshipWeight = 1.5

  /// How much a shifted axis must move to count: a noticeable difference, not a rounding one.
  static let margin = 0.1

  /// Lowercased, accents folded, punctuation dropped, "something"/"a"/"but" kept (harmless).
  static func normalize(_ text: String) -> [String] {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
      .replacingOccurrences(of: "-", with: " ")
      .split { !$0.isLetter && !$0.isNumber && $0 != "'" }
      .map(String.init)
  }
}
