import Foundation

/// One line of a recipe, as the matcher sees it. CatalogKit doesn't know RecipeKit; callers map
/// their recipe lines to these.
public struct IngredientLine: Hashable, Sendable {
  public var name: String
  /// Can be left out: never blocks, never lowers the score.
  public var isOptional: Bool
  /// Garnishes count like optional lines: hints, never blockers.
  public var isGarnish: Bool

  public init(_ name: String, isOptional: Bool = false, isGarnish: Bool = false) {
    self.name = name
    self.isOptional = isOptional
    self.isGarnish = isGarnish
  }

  /// Required lines decide whether a drink can be made and how good it will be.
  public var isRequired: Bool { !isOptional && !isGarnish }
}

/// What a recipe line asks for: any one of `keys` ("Bourbon or rye whiskey" → bourbon, rye),
/// with every way to satisfy it precomputed. Equal when the keys are.
public struct Requirement: Hashable, Sendable {
  /// Never empty.
  public let keys: [IngredientKey]
  /// For "Missing: …": the name of the key to buy ("Limes" for lime juice), or the recipe's
  /// wording when several keys would do ("Bourbon or rye whiskey").
  public let name: String
  /// The recipe's own wording (of the first line that asked for it), for garnish hints ("No
  /// orange slice").
  public let line: String
  /// What to put in the bar to satisfy it (`IngredientGraph.purchaseKey(for:)` of the first key).
  public let purchaseKey: IngredientKey
  /// Every key is a staple: never asked for.
  public let isStaple: Bool
  /// Known options, best first.
  let options: [IngredientGraph.Option]
  /// Wordings the vocabulary doesn't list: satisfied only by owning them.
  let unknownKeys: [IngredientKey]

  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.keys == rhs.keys }
  public func hash(into hasher: inout Hasher) { hasher.combine(keys) }
}

/// How a bar covers one requirement.
public struct Coverage: Hashable, Sendable {
  /// The key the drink will use.
  public let key: IngredientKey
  /// The key the recipe asked for that `key` stands for (one of the requirement's keys).
  public let wanted: IngredientKey
  /// How `key` is in the bar.
  public let source: Source
  /// How `key` relates to `wanted`.
  public let relation: Relation
  /// 1 for a perfect match; the relationship's score times the derivation's otherwise.
  public let score: Double

  public var fit: Fit { Fit(score: score) }
  /// Owned or staple, exactly what the recipe asks for.
  public var isDirect: Bool {
    guard relation.isExact else { return false }
    if case .derived = source { return false }
    return true
  }
  public var isSubstitute: Bool { !relation.isExact }
}

/// Which substitutes a caller accepts.
public struct MatchPolicy: Hashable, Sendable {
  /// Options and derivations scoring under this don't count.
  public var minimumScore: Double

  public init(minimumScore: Double = Fit.minimumScore) {
    self.minimumScore = minimumScore
  }

  /// Every curated substitute, down to last resorts.
  public static let standard = MatchPolicy()
  /// Perfect fits only: owned or derived keys, kinds and swaps scoring "equivalent".
  public static let exact = MatchPolicy(minimumScore: Fit.equivalent.band.lowerBound)
}

/// Where a recipe stands against a bar, best first.
public enum MatchTier: Hashable, Comparable, Sendable {
  /// Every required line is covered at an equivalent fit (owned, derived, or a perfect swap).
  case makeable
  /// Every required line is covered; the worst one at this fit.
  case substitutes(Fit)
  /// This many required lines can't be covered (≥ 1).
  case missing(Int)

  public static func < (lhs: Self, rhs: Self) -> Bool { lhs.order < rhs.order }

  private var order: (Int, Int) {
    switch self {
    case .makeable: (0, 0)
    case .substitutes(let fit): (1, Fit.allCases.firstIndex(of: fit)!)
    case .missing(let n): (2, n)
    }
  }

  public var isMakeable: Bool { self == .makeable }
  /// Makeable, with or without substitutes.
  public var canMake: Bool {
    if case .missing = self { return false }
    return true
  }
}

/// A recipe resolved against the vocabulary once, ready to match against any bar.
public struct PreparedRecipe: Hashable, Sendable {
  public let id: String
  public let lines: [IngredientLine]
  /// Per line: its index in `requirements`.
  let lineRequirement: [Int]
  /// Unique requirements, in first-appearance order.
  public let requirements: [Requirement]
  /// Indices into `requirements`: required lines, deduplicated, staples skipped.
  let required: [Int]
  /// Indices into `requirements`: garnishes and optional lines, deduplicated, staples skipped,
  /// without any that share a key or a purchase key with a required line (lime juice + lime
  /// wedge count once).
  let extras: [Int]

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.id == rhs.id && lhs.lines == rhs.lines
  }
  public func hash(into hasher: inout Hasher) { hasher.combine(id) }

  /// Every key any option of any requirement uses: the recipe can only change when one of these
  /// becomes available.
  var touchedKeys: (known: Set<Int>, unknown: Set<IngredientKey>) {
    var known = Set<Int>()
    var unknown = Set<IngredientKey>()
    for i in required + extras {
      for option in requirements[i].options { known.insert(option.key) }
      unknown.formUnion(requirements[i].unknownKeys)
    }
    return (known, unknown)
  }
}

/// How a bar covers one recipe line.
public struct LineMatch: Hashable, Sendable {
  public let line: IngredientLine
  public let requirement: Requirement
  /// `nil` when the bar can't cover it.
  public let coverage: Coverage?

  public var isMissing: Bool { coverage == nil && !requirement.isStaple }
}

/// How a recipe stands against a bar.
public struct RecipeMatch: Hashable, Sendable {
  public let recipe: PreparedRecipe
  /// Per unique requirement (parallel to `recipe.requirements`).
  let coverages: [Coverage?]
  /// Product of the required lines' scores; 0 if any is missing.
  public let score: Double
  public let tier: MatchTier

  public var id: String { recipe.id }

  /// Every line in recipe order, with its coverage. Staple lines are covered by `.staple`.
  public var lines: [LineMatch] {
    recipe.lines.indices.map { i in
      let r = recipe.lineRequirement[i]
      return LineMatch(
        line: recipe.lines[i], requirement: recipe.requirements[r], coverage: coverages[r])
    }
  }

  /// Required ingredients (deduplicated, staples skipped) with their coverage.
  public var required: [(requirement: Requirement, coverage: Coverage?)] {
    recipe.required.map { (recipe.requirements[$0], coverages[$0]) }
  }

  /// Garnishes and optional lines (deduplicated) with their coverage.
  public var extras: [(requirement: Requirement, coverage: Coverage?)] {
    recipe.extras.map { (recipe.requirements[$0], coverages[$0]) }
  }

  /// Required ingredients the bar can't cover, in recipe order.
  public var missing: [Requirement] { required.filter { $0.coverage == nil }.map(\.requirement) }
  /// Garnishes and optional lines the bar can't cover: hints, never blockers.
  public var missingExtras: [Requirement] {
    extras.filter { $0.coverage == nil }.map(\.requirement)
  }
  /// Required lines covered by a substitute (kind, parent or curated sub), worst first.
  public var substitutes: [(requirement: Requirement, coverage: Coverage)] {
    required.compactMap { r in r.coverage.flatMap { $0.isSubstitute ? (r.requirement, $0) : nil } }
      .sorted { $0.coverage.score < $1.coverage.score }
  }

  public var canMake: Bool { tier.canMake }

  /// Whether `self` is a better result than `other` (fewer missing, then higher score).
  public func isBetter(than other: RecipeMatch) -> Bool {
    tier != other.tier ? tier < other.tier : score > other.score + 1e-9
  }
}

extension IngredientGraph {
  /// Resolves a recipe line's wording to its requirement.
  public func requirement(for name: String) -> Requirement {
    let keys = vocabulary.keys(forIngredient: name)
    var best: [Int: Option] = [:]
    var unknown: [IngredientKey] = []
    for key in keys {
      guard let i = index[key] else {
        unknown.append(key)
        continue
      }
      for option in options[i] where (best[option.key]?.score ?? -1) < option.score {
        best[option.key] = option
      }
    }
    let merged =
      keys.count == 1 && unknown.isEmpty
      ? options[index[keys[0]]!]
      : best.values.sorted {
        $0.score != $1.score ? $0.score > $1.score : $0.relation.rank < $1.relation.rank
      }
    let purchase = purchaseKey(for: keys[0])
    return Requirement(
      keys: keys,
      name: keys.count == 1 ? vocabulary.displayName(of: purchase) : name,
      line: name,
      purchaseKey: purchase,
      isStaple: keys.allSatisfy(vocabulary.isStaple),
      options: merged, unknownKeys: unknown)
  }

  /// Resolves every line once. Lines that resolve to the same keys share a requirement.
  public func prepare(id: String, lines: [IngredientLine]) -> PreparedRecipe {
    var requirements: [Requirement] = []
    var positions: [[IngredientKey]: Int] = [:]
    var lineRequirement: [Int] = []
    var required: [Int] = []
    var extras: [Int] = []
    for line in lines {
      let requirement = requirement(for: line.name)
      let r: Int
      if let existing = positions[requirement.keys] {
        r = existing
      } else {
        r = requirements.count
        positions[requirement.keys] = r
        requirements.append(requirement)
      }
      lineRequirement.append(r)
      guard !requirement.isStaple else { continue }
      if line.isRequired {
        if !required.contains(r) { required.append(r) }
      } else if !extras.contains(r) {
        extras.append(r)
      }
    }
    // A garnish that comes from something required (lime juice + lime wedge: both limes) is
    // reported once.
    func bought(_ r: Int) -> Set<IngredientKey> {
      Set(requirements[r].keys + requirements[r].keys.map(purchaseKey))
    }
    let requiredKeys = required.reduce(into: Set<IngredientKey>()) { $0.formUnion(bought($1)) }
    extras.removeAll { required.contains($0) || !requiredKeys.isDisjoint(with: bought($0)) }
    return PreparedRecipe(
      id: id, lines: lines, lineRequirement: lineRequirement, requirements: requirements,
      required: required, extras: extras)
  }

  /// The best way `availability` covers `requirement`, or `nil`.
  public func coverage(
    of requirement: Requirement, in availability: Availability, policy: MatchPolicy = .standard
  ) -> Coverage? {
    var best: Coverage?
    for option in requirement.options {
      // Options are sorted by score; availability can only lower it.
      if let best, best.score >= option.score { break }
      let available = availability.scores[option.key]
      guard available > 0, let source = availability.sources[option.key] else { continue }
      let score = option.score * available
      guard score >= policy.minimumScore, score > (best?.score ?? 0) else { continue }
      best = Coverage(
        key: keys[option.key], wanted: wanted(for: option, in: requirement), source: source,
        relation: option.relation, score: score)
    }
    if best == nil || best!.score < 1 {
      for key in requirement.unknownKeys where availability.bar.contains(key) {
        return Coverage(key: key, wanted: key, source: .owned, relation: .exact, score: 1)
      }
    }
    return best
  }

  private func wanted(for option: Option, in requirement: Requirement) -> IngredientKey {
    guard requirement.keys.count > 1 else { return requirement.keys[0] }
    let key = keys[option.key]
    if requirement.keys.contains(key) { return key }
    // An "or" line: the first wanted key that offers this option.
    return requirement.keys.first { wanted in
      index[wanted].map { options[$0].contains { $0.key == option.key } } ?? false
    } ?? requirement.keys[0]
  }

  /// How `availability` stands against a prepared recipe.
  public func match(
    _ recipe: PreparedRecipe, in availability: Availability, policy: MatchPolicy = .standard
  ) -> RecipeMatch {
    var coverages = Array(repeating: Coverage?.none, count: recipe.requirements.count)
    for (i, requirement) in recipe.requirements.enumerated() {
      if requirement.isStaple {
        coverages[i] = Coverage(
          key: requirement.keys[0], wanted: requirement.keys[0], source: .staple, relation: .exact,
          score: 1)
      } else {
        coverages[i] = coverage(of: requirement, in: availability, policy: policy)
      }
    }
    var score = 1.0
    var missing = 0
    var worst = 1.0
    for i in recipe.required {
      guard let coverage = coverages[i] else {
        missing += 1
        continue
      }
      score *= coverage.score
      worst = min(worst, coverage.score)
    }
    let tier: MatchTier =
      missing > 0
      ? .missing(missing)
      : Fit(score: worst) == .equivalent ? .makeable : .substitutes(Fit(score: worst))
    return RecipeMatch(
      recipe: recipe, coverages: coverages, score: missing > 0 ? 0 : score, tier: tier)
  }

  /// Convenience for one-off matches: prepares and matches in one go.
  public func match(
    id: String, lines: [IngredientLine], bar: Set<IngredientKey>, policy: MatchPolicy = .standard
  ) -> RecipeMatch {
    match(prepare(id: id, lines: lines), in: availability(of: bar), policy: policy)
  }
}

/// A library prepared for matching: every recipe resolved once, plus a reverse index from keys
/// to the recipes they can affect, so "what does this unlock" only re-matches those.
public struct RecipeIndex: Sendable {
  public let graph: IngredientGraph
  public let recipes: [PreparedRecipe]
  private let postings: [Int: [Int]]
  private let unknownPostings: [IngredientKey: [Int]]

  public init(graph: IngredientGraph, recipes: [PreparedRecipe]) {
    self.graph = graph
    self.recipes = recipes
    var postings: [Int: [Int]] = [:]
    var unknownPostings: [IngredientKey: [Int]] = [:]
    for (r, recipe) in recipes.enumerated() {
      let touched = recipe.touchedKeys
      for key in touched.known { postings[key, default: []].append(r) }
      for key in touched.unknown { unknownPostings[key, default: []].append(r) }
    }
    self.postings = postings
    self.unknownPostings = unknownPostings
  }

  /// Every recipe against `bar`, in library order.
  public func matches(for bar: Set<IngredientKey>, policy: MatchPolicy = .standard)
    -> [RecipeMatch]
  {
    let availability = graph.availability(of: bar)
    return recipes.map { graph.match($0, in: availability, policy: policy) }
  }

  /// How many recipes `bar` can make, with or without substitutes.
  public func makeableCount(for bar: Set<IngredientKey>, policy: MatchPolicy = .standard) -> Int {
    let availability = graph.availability(of: bar)
    return recipes.count { graph.match($0, in: availability, policy: policy).canMake }
  }

  /// A recipe whose result improves when a key is added to a bar.
  public struct Improvement: Sendable {
    public let before: RecipeMatch
    public let after: RecipeMatch
  }

  /// The recipes that get better if `key` joins `bar`, best result first: newly makeable, then
  /// newly makeable with substitutes, then fewer missing. Empty if the bar already holds it.
  /// Only recipes whose requirements can use something `key` makes available are re-matched.
  public func improvements(
    adding key: IngredientKey, to bar: Set<IngredientKey>, policy: MatchPolicy = .standard
  ) -> [Improvement] {
    improvements(adding: [key], to: bar, policy: policy)
  }

  /// The recipes that get better if all of `keys` join `bar` (a catalog item that stands for
  /// several keys).
  public func improvements(
    adding keys: Set<IngredientKey>, to bar: Set<IngredientKey>, policy: MatchPolicy = .standard
  ) -> [Improvement] {
    let added = keys.subtracting(bar)
    guard !added.isEmpty else { return [] }
    let before = graph.availability(of: bar)
    let after = graph.availability(of: bar.union(added))
    var candidates = Set(added.flatMap { unknownPostings[$0] ?? [] })
    for i in after.scores.indices where after.scores[i] > before.scores[i] {
      candidates.formUnion(postings[i] ?? [])
    }
    return candidates.sorted().compactMap { r -> Improvement? in
      let old = graph.match(recipes[r], in: before, policy: policy)
      let new = graph.match(recipes[r], in: after, policy: policy)
      return new.isBetter(than: old) ? Improvement(before: old, after: new) : nil
    }
    .sorted { a, b in
      a.after.tier != b.after.tier
        ? a.after.tier < b.after.tier
        : a.after.score != b.after.score ? a.after.score > b.after.score : a.after.id < b.after.id
    }
  }
}
