import Foundation

/// The words drinks go by (names, other names, ingredients), to read a misspelled search
/// ("margerita", "dacquiri", "negorni") as the drink it meant. Browse asks only when nothing
/// matches the text as typed, so an exact search never changes.
///
/// How close is close enough:
/// - 5 to 7 letters: one wrong, missing, extra or swapped letter; 8 or more: two.
/// - Shorter words must be right. Four letters may be off by one next to other words ("mai thai").
/// - The first letter must be right, except in long words ("kosmopolitan").
/// - The last word may be unfinished once it has six letters ("marger"), one letter off.
struct SearchSpelling: Sendable {
  private let words: Set<String>
  private let letters: [(word: String, scalars: [Unicode.Scalar])]

  init(_ items: [BrowseItem]) {
    words = items.reduce(into: []) { $0.formUnion($1.searchWords) }
    letters = words.filter { $0.count > 2 }.map { ($0, Array($0.unicodeScalars)) }
  }

  /// What each term may stand for: itself, or the closest known words. `nil` when no term looks
  /// like a misspelling.
  func readings(of terms: [String]) -> [[String]]? {
    let readings = terms.enumerated().map { index, term in
      [term]
        + closest(to: term, mayBeUnfinished: index == terms.count - 1, isAlone: terms.count == 1)
    }
    return readings.contains { $0.count > 1 } ? readings : nil
  }

  private func closest(to term: String, mayBeUnfinished: Bool, isAlone: Bool) -> [String] {
    guard term.count >= (isAlone ? 5 : 4), !words.contains(term) else { return [] }
    let typed = Array(term.unicodeScalars)
    var best = Int.max
    var closest: [String] = []
    for (word, scalars) in letters {
      guard scalars.first == typed.first || typed.count >= 8 else { continue }
      guard let score = score(typed, scalars, mayBeUnfinished: mayBeUnfinished), score <= best
      else { continue }
      if score < best { closest = [] }
      best = score
      closest.append(word)
    }
    return closest
  }

  /// Lower is closer; a whole word beats the start of one at the same distance.
  private func score(
    _ typed: [Unicode.Scalar], _ word: [Unicode.Scalar], mayBeUnfinished: Bool
  ) -> Int? {
    let allowed = max(typed.count, word.count) >= 8 && typed.count >= 7 ? 2 : 1
    let mayBeStart = mayBeUnfinished && typed.count >= 6 && word.count > typed.count
    guard abs(typed.count - word.count) <= allowed || mayBeStart else { return nil }
    let distances = Self.distances(typed, word)
    var score: Int?
    if distances[word.count] <= allowed { score = distances[word.count] * 2 }
    if mayBeStart, let start = distances.min(), start <= 1 { score = min(score ?? .max, 3) }
    return score
  }

  /// Edits (a letter changed, added, dropped, or two neighbors swapped) from `a` to each prefix
  /// of `b`; the last is the whole word's.
  private static func distances(_ a: [Unicode.Scalar], _ b: [Unicode.Scalar]) -> [Int] {
    var beforeLast: [Int] = []
    var last = Array(0...b.count)
    for i in a.indices {
      var row = [i + 1]
      for j in b.indices {
        var edits = min(last[j + 1] + 1, row[j] + 1, last[j] + (a[i] == b[j] ? 0 : 1))
        if i > 0, j > 0, a[i] == b[j - 1], a[i - 1] == b[j] {
          edits = min(edits, beforeLast[j - 1] + 1)
        }
        row.append(edits)
      }
      (beforeLast, last) = (last, row)
    }
    return last
  }
}
