import CatalogKit
import CoreGraphics
import Foundation

/// A line of text read from a photo, and where it was: normalized to the image, origin at the
/// bottom left (Vision's convention).
struct ScanText: Equatable, Sendable {
  var text: String
  var box: CGRect

  init(_ text: String, _ box: CGRect) {
    self.text = text
    self.box = box
  }
}

/// The text on one bottle: lines read close together, top to bottom.
struct ScanLabel: Equatable, Sendable, Identifiable {
  var id: Int
  var lines: [String]

  var text: String { lines.joined(separator: " ") }

  /// Groups lines into labels: lines that overlap horizontally and sit close together vertically
  /// belong to the same bottle; bottles side by side (or on another shelf) don't.
  static func group(_ texts: [ScanText]) -> [ScanLabel] {
    let texts = texts.filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
    var parent = Array(texts.indices)
    func root(_ i: Int) -> Int {
      var i = i
      while parent[i] != i { i = parent[i] }
      return i
    }
    for a in texts.indices {
      for b in texts.indices where b > a && belongTogether(texts[a].box, texts[b].box) {
        parent[root(b)] = root(a)
      }
    }
    let groups = Dictionary(grouping: texts.indices, by: root)
    let labels = groups.values.map { indices in
      indices.map { texts[$0] }.sorted { $0.box.midY > $1.box.midY }
    }
    // Left to right, then top to bottom: the order you'd read a shelf in.
    return
      labels
      .sorted { a, b in
        let ax = a.map(\.box.minX).min()!, bx = b.map(\.box.minX).min()!
        if abs(ax - bx) > 0.02 { return ax < bx }
        return a[0].box.midY > b[0].box.midY
      }
      .enumerated()
      .map { ScanLabel(id: $0.offset, lines: $0.element.map(\.text)) }
  }

  private static func belongTogether(_ a: CGRect, _ b: CGRect) -> Bool {
    let overlap = min(a.maxX, b.maxX) - max(a.minX, b.minX)
    guard overlap > 0.5 * min(a.width, b.width) else { return false }
    let gap = max(a.minY, b.minY) - min(a.maxY, b.maxY)
    return gap < 1.5 * max(a.height, b.height)
  }
}

/// Matches the text on bottle labels to CatalogKit items, and items to the bar's
/// `IngredientKey`s. Deterministic; the on-device model only helps with labels this can't place
/// (`BottleGuesser`), and its answer comes back through `finding(forKind:in:)`.
///
/// A label matches the longest known phrase it contains, word for word: an item's name
/// ("London dry gin"), a recipe line it covers ("Dry gin"), or a product it lists ("Tanqueray",
/// "Martini Rosso"). A brand's first word alone ("Rittenhouse") counts as a guess when only one
/// item lists it. Produce and pantry staples are left out: a label saying "with cucumber" or
/// "contains sugar" isn't a bottle of either.
struct BarScanMatcher: Sendable {
  struct Finding: Identifiable, Equatable, Sendable {
    enum Source: Equatable, Sendable {
      /// The label says it outright.
      case read
      /// A partial brand match or the on-device model's guess: check it.
      case guess
    }

    var item: CatalogItem
    /// What it adds to the bar.
    var key: IngredientKey
    /// The label's text that led to it.
    var evidence: String
    var source: Source

    var id: IngredientKey { key }
  }

  struct Result: Equatable, Sendable {
    /// One per bar key, in the order the labels were read.
    var findings: [Finding] = []
    /// Labels nothing matched.
    var unrecognized: [ScanLabel] = []
  }

  private enum Kind: Int, Comparable {
    case brandPrefix, reference, line, name
    static func < (a: Kind, b: Kind) -> Bool { a.rawValue < b.rawValue }
  }

  private struct Candidate: Sendable {
    var words: [String]
    var itemID: CatalogItemID
    var isPrefix: Bool
    /// A product, or a word only one item uses ("Campari", not "gin"): a strong match on its
    /// own.
    var isDistinctive: Bool

    var score: Int {
      if isPrefix { return 8 }
      return words.count * 10 + (isDistinctive ? 5 : 0)
    }
  }

  private let candidates: [Candidate]
  private let items: [CatalogItemID: CatalogItem]
  private let keys: [CatalogItemID: IngredientKey]

  /// Items a photo of a shelf can't tell you about.
  static let skipped: Set<CatalogItemID> = [
    "cat.water", "cat.egg", "cat.cream", "cat.sugar", "cat.salt", "cat.spices", "cat.coffee",
    "cat.honey",
  ]

  /// Generic kinds the model may answer with that no item lists by that name.
  static let kinds: [String: CatalogItemID] = [
    "orange liqueur": "cat.triple-sec",
    "bitters": "cat.bitters.aromatic",
    "whiskey": "cat.whiskey.bourbon",
    "bourbon": "cat.whiskey.bourbon",
    "scotch": "cat.whisky.scotch",
    "brandy": "cat.cognac",
    "vermouth rosso": "cat.vermouth.sweet",
    "red vermouth": "cat.vermouth.sweet",
    "sparkling wine": "cat.champagne",
    "maraschino": "cat.maraschino",
  ]

  init(catalog: Catalog, ingredients: some IngredientCatalog = BundledIngredientCatalog.shared) {
    let items = catalog.items.filter {
      $0.category != .produce && !Self.skipped.contains($0.id)
    }
    var keys: [CatalogItemID: IngredientKey] = [:]
    for item in items {
      if let key = Self.key(for: item, ingredients: ingredients) { keys[item.id] = key }
    }
    let kept = items.filter { keys[$0.id] != nil }

    // Each phrase goes to one item: its own name beats a recipe line beats a product reference.
    var phrases: [String: (itemID: CatalogItemID, kind: Kind)] = [:]
    func add(_ phrase: String, _ id: CatalogItemID, _ kind: Kind) {
      let words = Self.words(phrase)
      guard !words.isEmpty, !phrase.lowercased().contains(" or ") else { return }
      let key = words.joined(separator: " ")
      if let existing = phrases[key], existing.kind >= kind { return }
      phrases[key] = (id, kind)
    }
    for item in kept {
      add(item.name, item.id, .name)
      for line in item.ingredients { add(line, item.id, .line) }
      for reference in item.references { add(reference, item.id, .reference) }
    }
    for (kind, id) in Self.kinds where keys[id] != nil { add(kind, id, .line) }

    // "Rittenhouse" alone for "Rittenhouse Rye": a brand's first distinctive word, when only one
    // item lists it.
    let vocabulary = Set(
      kept.flatMap { [$0.name] + $0.ingredients }.flatMap(Self.words) + Self.stopWords)
    var prefixes: [String: Set<CatalogItemID>] = [:]
    for item in kept {
      for reference in item.references {
        guard let first = Self.words(reference).first(where: { !vocabulary.contains($0) }),
          first.count >= 5, first.allSatisfy(\.isLetter), phrases[first] == nil
        else { continue }
        prefixes[first, default: []].insert(item.id)
      }
    }

    var itemsUsing: [String: Int] = [:]
    for item in kept {
      for word in Set(([item.name] + item.ingredients).flatMap(Self.words)) {
        itemsUsing[word, default: 0] += 1
      }
    }
    var candidates = phrases.map { phrase, value in
      let words = phrase.split(separator: " ").map(String.init)
      return Candidate(
        words: words, itemID: value.itemID, isPrefix: false,
        isDistinctive: value.kind == .reference
          || words.contains { (itemsUsing[$0] ?? 0) == 1 && $0.count >= 4 })
    }
    for (prefix, ids) in prefixes where ids.count == 1 {
      candidates.append(
        Candidate(words: [prefix], itemID: ids.first!, isPrefix: true, isDistinctive: true))
    }
    // Stable order, so ties always break the same way.
    self.candidates = candidates.sorted {
      $0.score != $1.score ? $0.score > $1.score : $0.words.lexicographicallyPrecedes($1.words)
    }
    self.items = Dictionary(uniqueKeysWithValues: kept.map { ($0.id, $0) })
    self.keys = keys
  }

  /// The bar key an item stocks: the key most of its recipe lines map to.
  static func key(for item: CatalogItem, ingredients: some IngredientCatalog) -> IngredientKey? {
    var counts: [IngredientKey: Int] = [:]
    var order: [IngredientKey] = []
    for line in item.ingredients where !line.lowercased().contains(" or ") {
      // A bottle of lemon juice stocks lemons: bars hold what the picker offers.
      for key in ingredients.keys(forIngredient: line).map(ingredients.purchaseKey)
      where !ingredients.isStaple(key) {
        if counts[key] == nil { order.append(key) }
        counts[key, default: 0] += 1
      }
    }
    let most = counts.values.max()
    return order.first { counts[$0] == most }
  }

  /// Every catalog item a scan can find. For tests.
  var itemIDs: Set<CatalogItemID> { Set(items.keys) }

  func key(for itemID: CatalogItemID) -> IngredientKey? { keys[itemID] }

  /// Matches every label; one finding per bar key (the first label that names it wins, a read
  /// beats a guess).
  func read(_ labels: [ScanLabel]) -> Result {
    var result = Result()
    for label in labels {
      let found = matches(in: label.text)
      if found.isEmpty {
        result.unrecognized.append(label)
      }
      for (candidate, evidence) in found {
        guard let item = items[candidate.itemID], let key = keys[candidate.itemID] else { continue }
        let finding = Finding(
          item: item, key: key, evidence: evidence, source: candidate.isPrefix ? .guess : .read)
        result.insert(finding)
      }
    }
    return result
  }

  /// A finding for the model's answer about a label ("London dry gin"), if it names an item.
  func finding(forKind kind: String, in label: ScanLabel) -> Finding? {
    guard let (candidate, _) = matches(in: kind).first,
      let item = items[candidate.itemID], let key = keys[candidate.itemID]
    else { return nil }
    return Finding(item: item, key: key, evidence: label.text, source: .guess)
  }

  /// The best match in `text`, then any other strong ones (a brand or a several-word name) in
  /// what's left: two bottles read as one label still give two findings.
  private func matches(in text: String) -> [(Candidate, String)] {
    var words = Self.words(text).map(Optional.some)
    var found: [(Candidate, String)] = []
    while true {
      guard
        let (candidate, range) = best(in: words, minimumScore: found.isEmpty ? 0 : 15)
      else { break }
      found.append((candidate, Self.evidence(text)))
      for index in range { words[index] = nil }
    }
    return found
  }

  private func best(in words: [String?], minimumScore: Int) -> (Candidate, Range<Int>)? {
    for candidate in candidates where candidate.score >= minimumScore {
      let n = candidate.words.count
      guard n <= words.count else { continue }
      for start in 0...(words.count - n) {
        let window = words[start..<(start + n)]
        if zip(window, candidate.words).allSatisfy({ word, target in
          word.map { Self.same($0, target) } ?? false
        }) {
          return (candidate, start..<(start + n))
        }
      }
    }
    return nil
  }

  /// The label's text, as read, to show next to a finding.
  private static func evidence(_ text: String) -> String {
    text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  private static let stopWords = [
    "the", "de", "di", "du", "del", "la", "le", "st", "no", "of", "and", "year", "old",
  ]

  static func words(_ text: String) -> [String] {
    IngredientMatcher.words(text)
  }

  private static func same(_ a: String, _ b: String) -> Bool {
    a == b || singular(a) == singular(b)
  }

  private static func singular(_ word: String) -> String {
    if word.hasSuffix("ies") { return String(word.dropLast(3)) + "y" }
    if word.hasSuffix("s"), !word.hasSuffix("ss"), word.count > 3 { return String(word.dropLast()) }
    return word
  }
}

extension BarScanMatcher.Result {
  /// Adds a finding unless its key is already found; a read replaces a guess.
  mutating func insert(_ finding: BarScanMatcher.Finding) {
    if let index = findings.firstIndex(where: { $0.key == finding.key }) {
      if findings[index].source == .guess, finding.source == .read { findings[index] = finding }
    } else {
      findings.append(finding)
    }
  }

  /// Takes the model's answers for unrecognized labels: labels it placed move to `findings`.
  mutating func apply(guesses: [(label: ScanLabel, finding: BarScanMatcher.Finding)]) {
    for (label, finding) in guesses {
      insert(finding)
      unrecognized.removeAll { $0.id == label.id }
    }
  }
}
