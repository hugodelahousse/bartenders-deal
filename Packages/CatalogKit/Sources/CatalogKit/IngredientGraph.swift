import Foundation

/// The bar vocabulary and its relationships, compiled for matching: what a bar can make, how
/// each recipe line is covered, and what an ingredient would unlock.
///
/// Built once (`bundled`) and immutable. Known keys are interned to integers; for each one the
/// graph precomputes every way to satisfy a recipe asking for it, best first:
///
/// 1. the key itself (score 1);
/// 2. its kinds, down the hierarchy (`KindOf.asParent`, multiplied along the chain);
/// 3. its parents, up the hierarchy (`KindOf.asKind`, multiplied);
/// 4. substitutes for it, and substitutes for its kinds (a sub for white rum also serves "Rum").
///
/// Substitutes never chain (a substitute's substitute doesn't count) and parents' substitutes
/// don't count, so quality can't drift through long paths. Options under `Fit.minimumScore` are
/// dropped.
///
/// What a bar has (`Availability`) is computed once per bar: owned keys and staples at 1, then
/// every derivation whose inputs are all available, in dependency order, at the derivation's
/// score times its weakest input. A line's score is the option's score times the availability of
/// the key it uses.
public struct IngredientGraph: Sendable {
  public let vocabulary: IngredientVocabulary
  public let relationships: Relationships

  /// Known keys, in vocabulary order; their position is their index.
  let keys: [IngredientKey]
  let index: [IngredientKey: Int]
  let stapleIndices: [Int]
  /// In dependency order: a derivation comes after every derivation yielding one of its inputs.
  let derivationOrder: [CompiledDerivation]
  /// Per key index: the ways to satisfy a recipe asking for it, best first.
  let options: [[Option]]
  /// Per key index: the derivations that take it as an input.
  let derivationsUsing: [[Derivation]]
  /// Per key index: directed substitutions where it's the replacement.
  let substitutionsUsing: [[Substitution]]
  /// Per key index: the listed key to buy for it (itself when listed).
  let purchaseKeys: [Int]

  struct CompiledDerivation: Sendable {
    let derivation: Derivation
    let inputs: [Int]
    let output: Int
  }

  struct Option: Sendable {
    let key: Int
    let score: Double
    let relation: Relation
  }

  public enum BuildError: Error, Equatable {
    case unknownKey(IngredientKey, in: String)
    case derivationCycle([IngredientKey])
  }

  /// The bundled vocabulary and relationships. The data is validated by CatalogKit's tests, so a
  /// failure here is a build error, not a runtime condition.
  public static let bundled: IngredientGraph = {
    do {
      return try IngredientGraph(
        vocabulary: .bundled(), relationships: .bundled())
    } catch {
      fatalError("Bundled ingredient data is invalid: \(error)")
    }
  }()

  public init(vocabulary: IngredientVocabulary, relationships: Relationships) throws {
    self.vocabulary = vocabulary
    self.relationships = relationships
    let keys = vocabulary.ingredients.map(\.id)
    let index = Dictionary(uniqueKeysWithValues: keys.enumerated().map { ($1, $0) })
    self.keys = keys
    self.index = index
    stapleIndices = vocabulary.ingredients.indices.filter { vocabulary.ingredients[$0].staple }

    func resolve(_ key: IngredientKey, _ context: String) throws -> Int {
      guard let i = index[key] else { throw BuildError.unknownKey(key, in: context) }
      return i
    }

    // Derivations, in dependency order (Kahn's algorithm on "yields feeds an input").
    let compiled = try relationships.derivations.map { derivation in
      let context = "derivation of \(derivation.yields)"
      return CompiledDerivation(
        derivation: derivation,
        inputs: try derivation.from.map { try resolve($0, context) },
        output: try resolve(derivation.yields, context))
    }
    derivationOrder = try Self.dependencyOrder(compiled, keys: keys)
    var derivationsUsing = Array(repeating: [Derivation](), count: keys.count)
    for d in compiled {
      for input in Set(d.inputs) { derivationsUsing[input].append(d.derivation) }
    }
    self.derivationsUsing = derivationsUsing

    // Hierarchy, both directions.
    var children = Array(repeating: [(Int, KindOf)](), count: keys.count)
    var parents = Array(repeating: [(Int, KindOf)](), count: keys.count)
    for kind in relationships.kinds {
      let context = "kind \(kind.kind) of \(kind.parent)"
      let k = try resolve(kind.kind, context)
      let p = try resolve(kind.parent, context)
      children[p].append((k, kind))
      parents[k].append((p, kind))
    }

    var substitutesFor = Array(repeating: [(Int, Substitution)](), count: keys.count)
    var substitutionsUsing = Array(repeating: [Substitution](), count: keys.count)
    for substitution in relationships.substitutions.flatMap(\.directed) {
      let context = "substitution of \(substitution.replacement) for \(substitution.target)"
      let r = try resolve(substitution.replacement, context)
      let t = try resolve(substitution.target, context)
      substitutesFor[t].append((r, substitution))
      substitutionsUsing[r].append(substitution)
    }
    self.substitutionsUsing = substitutionsUsing

    options = keys.indices.map { target in
      var best: [Int: Option] = [:]
      func offer(_ key: Int, _ score: Double, _ relation: Relation) {
        guard score >= Fit.minimumScore else { return }
        if let current = best[key],
          current.score > score
            || (current.score == score && current.relation.rank <= relation.rank)
        {
          return
        }
        best[key] = Option(key: key, score: score, relation: relation)
      }
      offer(target, 1, .exact)
      let descendants = Self.walk(from: target, along: children) { $0.asParent.defaultScore }
      for (kind, score) in descendants {
        offer(kind, score, .kind(of: keys[target]))
      }
      for (parent, score) in Self.walk(
        from: target, along: parents, score: { $0.asKind.defaultScore })
      {
        offer(parent, score, .parent(of: keys[target]))
      }
      for (member, memberScore) in [(target, 1.0)] + descendants {
        for (replacement, substitution) in substitutesFor[member] {
          offer(replacement, memberScore * substitution.effectiveScore, .substitute(substitution))
        }
      }
      return best.values.sorted {
        $0.score != $1.score
          ? $0.score > $1.score
          : $0.relation.rank != $1.relation.rank
            ? $0.relation.rank < $1.relation.rank : $0.key < $1.key
      }
    }

    // What to buy for a key you can't buy: the listed input of a derivation that yields it, or
    // else its first listed kind (generic "Rum" → white rum).
    let listed = vocabulary.ingredients.map(\.listed)
    let staple = vocabulary.ingredients.map(\.staple)
    purchaseKeys = keys.indices.map { key in
      if listed[key] { return key }
      for d in compiled where d.output == key {
        let needed = d.inputs.filter { !staple[$0] }
        if needed.count == 1, listed[needed[0]] { return needed[0] }
      }
      if let kind = children[key].first(where: { listed[$0.0] }) { return kind.0 }
      return key
    }
  }

  /// Every node reachable from `start` along `edges`, with the best product of edge scores.
  private static func walk(
    from start: Int, along edges: [[(Int, KindOf)]], score: (KindOf) -> Double
  ) -> [(Int, Double)] {
    var best: [Int: Double] = [:]
    var queue = [(start, 1.0)]
    while let (node, value) = queue.popLast() {
      for (next, edge) in edges[node] where next != start {
        let s = value * score(edge)
        if s > (best[next] ?? 0) {
          best[next] = s
          queue.append((next, s))
        }
      }
    }
    return best.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
  }

  /// Derivations ordered so every producer of a key comes before every derivation that takes it
  /// as an input (Kahn's algorithm). Throws on a cycle.
  private static func dependencyOrder(_ derivations: [CompiledDerivation], keys: [IngredientKey])
    throws -> [CompiledDerivation]
  {
    let n = derivations.count
    var successors = Array(repeating: [Int](), count: n)
    var indegree = Array(repeating: 0, count: n)
    for i in 0..<n {
      for j in 0..<n where derivations[j].inputs.contains(derivations[i].output) {
        successors[i].append(j)
        indegree[j] += 1
      }
    }
    var ready = (0..<n).filter { indegree[$0] == 0 }
    var order: [Int] = []
    while !ready.isEmpty {
      let i = ready.removeFirst()
      order.append(i)
      for j in successors[i] {
        indegree[j] -= 1
        if indegree[j] == 0 { ready.append(j) }
      }
    }
    guard order.count == n else {
      let stuck = (0..<n).filter { !order.contains($0) }
      throw BuildError.derivationCycle(stuck.map { keys[derivations[$0].output] })
    }
    return order.map { derivations[$0] }
  }

  // MARK: Lookups

  /// Whether the vocabulary lists `key`.
  public func knows(_ key: IngredientKey) -> Bool { index[key] != nil }

  /// The derivations that take `key` as an input ("Limes make lime juice").
  public func derivations(using key: IngredientKey) -> [Derivation] {
    index[key].map { derivationsUsing[$0] } ?? []
  }

  /// The derivations that make `key`.
  public func derivations(yielding key: IngredientKey) -> [Derivation] {
    derivationOrder.map(\.derivation).filter { $0.yields == key }
  }

  /// Directed substitutions where `key` stands in for something, best first.
  public func substitutions(using key: IngredientKey) -> [Substitution] {
    (index[key].map { substitutionsUsing[$0] } ?? [])
      .sorted { $0.effectiveScore > $1.effectiveScore }
  }

  /// Every way to satisfy a recipe asking for `key`, best first. Unknown keys: only themselves.
  public func options(for key: IngredientKey) -> [(
    key: IngredientKey, score: Double, relation: Relation
  )] {
    guard let i = index[key] else { return [(key, 1, .exact)] }
    return options[i].map { (keys[$0.key], $0.score, $0.relation) }
  }

  /// The listed key to put in a bar for `key`: itself when listed, the fruit for its juice
  /// (`lemon-juice` → `lemon`), a kind for a generic (`rum` → `white-rum`).
  public func purchaseKey(for key: IngredientKey) -> IngredientKey {
    index[key].map { keys[purchaseKeys[$0]] } ?? key
  }
}

/// How the key a line uses relates to the key the recipe asked for.
public enum Relation: Hashable, Sendable {
  case exact
  /// The used key is a kind of the wanted one (white rum for "Rum").
  case kind(of: IngredientKey)
  /// The used key is the generic parent of the wanted kind (your gin for "Old Tom gin").
  case parent(of: IngredientKey)
  /// A curated substitute. `target` may be a kind of the wanted key.
  case substitute(Substitution)

  /// Tie-break between options of equal score: exact first, substitutes last.
  var rank: Int {
    switch self {
    case .exact: 0
    case .kind: 1
    case .parent: 2
    case .substitute: 3
    }
  }

  public var isExact: Bool { self == .exact }
}

/// How a key is at hand in a bar.
public enum Source: Hashable, Sendable {
  case owned
  /// Always at hand (water).
  case staple
  /// Made from other available keys.
  case derived(Derivation)
}

/// What one bar has: its keys, staples, and everything derivable from them, each with a score
/// and where it comes from. Compute it once per bar (`IngredientGraph.availability(of:)`) and
/// match every recipe against it.
public struct Availability: Sendable {
  /// The keys the bar holds.
  public let bar: Set<IngredientKey>
  /// Per known key index; 0 when not available.
  let scores: [Double]
  let sources: [Source?]

  /// How `key` is available, or `nil`.
  public func source(of key: IngredientKey, in graph: IngredientGraph) -> Source? {
    guard let i = graph.index[key] else { return bar.contains(key) ? .owned : nil }
    return sources[i]
  }

  /// 1 for owned keys and staples, lower for approximations; 0 when not available.
  public func score(of key: IngredientKey, in graph: IngredientGraph) -> Double {
    guard let i = graph.index[key] else { return bar.contains(key) ? 1 : 0 }
    return scores[i]
  }
}

extension IngredientGraph {
  /// Everything `bar` has, directly or by derivation. Linear in the number of keys and
  /// derivations.
  public func availability(of bar: Set<IngredientKey>) -> Availability {
    var scores = Array(repeating: 0.0, count: keys.count)
    var sources = Array(repeating: Source?.none, count: keys.count)
    for i in stapleIndices {
      scores[i] = 1
      sources[i] = .staple
    }
    for key in bar {
      guard let i = index[key] else { continue }
      scores[i] = 1
      sources[i] = .owned
    }
    for d in derivationOrder {
      var weakest = 1.0
      for input in d.inputs { weakest = min(weakest, scores[input]) }
      guard weakest > 0 else { continue }
      let score = weakest * d.derivation.effectiveScore
      if score > scores[d.output] {
        scores[d.output] = score
        sources[d.output] = .derived(d.derivation)
      }
    }
    return Availability(bar: bar, scores: scores, sources: sources)
  }
}
