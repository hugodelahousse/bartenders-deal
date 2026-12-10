import Foundation
import Testing

@testable import CatalogKit

@Suite("Matching engine")
struct IngredientGraphTests {
  let graph = IngredientGraph.bundled

  func match(_ lines: [IngredientLine], _ bar: Set<IngredientKey>, policy: MatchPolicy = .standard)
    -> RecipeMatch
  {
    graph.match(id: "test", lines: lines, bar: bar, policy: policy)
  }

  func line(_ name: String) -> IngredientLine { IngredientLine(name) }

  // MARK: Derivations

  @Test func fruitGivesItsJuice() throws {
    let result = match([line("Fresh lime juice")], ["lime"])
    #expect(result.tier == .makeable)
    let coverage = try #require(result.required.first?.coverage)
    #expect(coverage.key == "lime-juice")
    #expect(coverage.source == .derived(graph.derivations(yielding: "lime-juice")[0]))
    #expect(coverage.relation == .exact && !coverage.isDirect)
    #expect(graph.derivations(using: "lime").map(\.yields) == ["lime-juice"])
  }

  /// Sugar + water: water is a staple, so sugar alone makes simple syrup. Honey makes honey syrup.
  @Test func twoInputDerivationsUseStaples() {
    #expect(match([line("Simple syrup")], ["sugar"]).tier == .makeable)
    #expect(match([line("Honey syrup")], ["honey"]).tier == .makeable)
    #expect(match([line("Honey syrup")], []).tier == .missing(1))
  }

  /// Every input is needed: berries alone don't make raspberry syrup.
  @Test func everyInputIsNeeded() {
    #expect(match([line("Raspberry syrup")], ["berries"]).tier == .missing(1))
    #expect(match([line("Raspberry syrup")], ["berries", "sugar"]).tier == .substitutes(.close))
  }

  /// Derivations chain: lemons → lemon juice, sugar → simple syrup, then + soda → lemon-lime soda.
  @Test func derivationsChain() throws {
    let result = match([line("Lemon-lime soda")], ["lemon", "sugar", "soda-water"])
    #expect(result.tier == .substitutes(.works))
    let coverage = try #require(result.required.first?.coverage)
    #expect(coverage.key == "lemon-lime-soda" && coverage.score == Fit.works.defaultScore)
  }

  /// An approximation is only as good as its weakest input.
  @Test func derivedScoresMultiply() {
    let availability = graph.availability(of: ["grapefruit", "soda-water", "agave"])
    // grapefruit → juice (1), agave + water → simple syrup (works 0.7), → soda (close 0.9).
    #expect(abs(availability.score(of: "grapefruit-soda", in: graph) - 0.63) < 1e-9)
  }

  /// Owning a key beats deriving it.
  @Test func ownedBeatsDerived() {
    let availability = graph.availability(of: ["lemon", "lemon-juice"])
    #expect(availability.source(of: "lemon-juice", in: graph) == .owned)
  }

  // MARK: Substitutions

  @Test func gradedSubstitutes() throws {
    let rye = match([line("Rye whiskey")], ["bourbon"])
    #expect(rye.tier == .substitutes(.close))
    #expect(abs(rye.score - 0.85) < 1e-9)
    let coverage = try #require(rye.substitutes.first?.coverage)
    #expect(coverage.key == "bourbon" && coverage.wanted == "rye")
    guard case .substitute(let substitution) = coverage.relation else {
      Issue.record("expected a substitute")
      return
    }
    #expect(substitution.note == "rounder, sweeter")
    #expect(Fit.percent(coverage.score) == "~85%")

    #expect(match([line("Campari")], ["aperol"]).tier == .substitutes(.works))
    #expect(match([line("Soda water")], ["tonic-water"]).tier == .substitutes(.lastResort))
    // Soda for tonic is a gin and soda, not a G&T; soda for champagne is no wine at all.
    #expect(match([line("Tonic water")], ["soda-water"]).tier == .missing(1))
    #expect(match([line("Champagne")], ["soda-water"]).tier == .missing(1))
  }

  @Test func symmetricSubstitutesGoBothWays() {
    #expect(match([line("Bourbon whiskey")], ["rye"]).tier == .substitutes(.close))
    #expect(match([line("Ginger ale")], ["ginger-beer"]).tier == .substitutes(.works))
    #expect(match([line("Ginger beer")], ["ginger-ale"]).tier == .substitutes(.works))
  }

  @Test func asymmetricSubstitutesDont() {
    // Simple syrup stands in for sugar, but sugar is only a substitute through a derivation.
    #expect(match([line("Sugar")], ["simple-syrup"]).tier == .substitutes(.close))
    #expect(match([line("Vanilla extract")], ["vanilla-sugar"]).tier == .substitutes(.works))
    #expect(match([line("Vanilla sugar")], ["vanilla-extract"]).tier == .missing(1))
  }

  /// Substitutes don't chain: A for B and B for C don't make A for C.
  @Test func substitutesAreNotTransitive() throws {
    let vocabulary = try IngredientVocabulary(
      .init(
        schemaVersion: 1, alternatives: [:],
        ingredients: ["a", "b", "c"].map {
          IngredientInfo(id: IngredientKey($0), name: $0, shelf: .other)
        }))
    let graph = try IngredientGraph(
      vocabulary: vocabulary,
      relationships: .init(substitutions: [
        .init(use: "a", for: "b", fit: .close), .init(use: "b", for: "c", fit: .close),
      ]))
    #expect(graph.match(id: "x", lines: [line("c")], bar: ["a"]).tier == .missing(1))
    #expect(graph.match(id: "x", lines: [line("c")], bar: ["b"]).tier == .substitutes(.close))
  }

  /// A derived key can stand in: your lemons give lemon juice, which works for lime juice.
  @Test func derivedKeysCanSubstitute() throws {
    let result = match([line("Fresh lime juice")], ["lemon"])
    #expect(result.tier == .substitutes(.works))
    let coverage = try #require(result.required.first?.coverage)
    #expect(coverage.key == "lemon-juice")
    #expect(coverage.source == .derived(graph.derivations(yielding: "lemon-juice")[0]))
  }

  /// The best option wins: a lime is better than a lemon for lime juice.
  @Test func bestOptionWins() throws {
    let coverage = try #require(
      match([line("Fresh lime juice")], ["lemon", "lime"]).required[0].coverage)
    #expect(coverage.key == "lime-juice" && coverage.score == 1)
  }

  @Test func policyExcludesWeakSubstitutes() {
    #expect(match([line("Tonic water")], ["soda-water"], policy: .exact).tier == .missing(1))
    #expect(match([line("Rye whiskey")], ["bourbon"], policy: .exact).tier == .missing(1))
    #expect(
      match([line("Rye whiskey")], ["bourbon"], policy: .init(minimumScore: 0.8)).tier
        == .substitutes(.close))
    #expect(match([line("Fresh lime juice")], ["lime"], policy: .exact).tier == .makeable)
  }

  // MARK: Hierarchy

  /// "Rum" accepts any rum; a recipe naming a kind takes the generic at a lower fit.
  @Test func genericsAcceptTheirKinds() throws {
    #expect(match([line("Rum")], ["white-rum"]).tier == .makeable)
    #expect(match([line("Rum")], ["dark-rum"]).tier == .makeable)
    #expect(match([line("Rum")], ["rhum-agricole"]).tier == .substitutes(.close))
    let coverage = try #require(match([line("Rum")], ["dark-rum"]).required[0].coverage)
    #expect(coverage.relation == .kind(of: "rum"))
  }

  @Test func parentsStandInForKinds() throws {
    let result = match([line("Old Tom gin")], ["gin"])
    #expect(result.tier == .substitutes(.close))
    #expect(result.required[0].coverage?.relation == .parent(of: "old-tom-gin"))
    #expect(match([line("Islay single malt")], ["scotch"]).tier == .substitutes(.works))
    #expect(match([line("Scotch whisky")], ["islay-whisky"]).tier == .substitutes(.close))
  }

  /// A substitute for a kind serves the generic, at the product of both scores: cachaça is close
  /// to rhum agricole (0.9), which is close to "Rum" (0.9).
  @Test func substitutesOfKindsServeTheGeneric() throws {
    let result = match([line("Rum")], ["cachaca"])
    #expect(abs(result.score - 0.81) < 1e-9)
    let coverage = try #require(result.required[0].coverage)
    guard case .substitute(let substitution) = coverage.relation else {
      Issue.record("expected a substitute")
      return
    }
    #expect(substitution.target == "rhum-agricole" && coverage.wanted == "rum")
  }

  @Test func purchaseKeys() {
    #expect(graph.purchaseKey(for: "lemon-juice") == "lemon")
    #expect(graph.purchaseKey(for: "honey-syrup") == "honey")
    #expect(graph.purchaseKey(for: "rum") == "white-rum")
    #expect(graph.purchaseKey(for: "gin") == "gin")
    #expect(graph.purchaseKey(for: "yuzu") == "yuzu")
    #expect(graph.requirement(for: "Fresh lemon juice").name == "Lemons")
    #expect(graph.requirement(for: "Bourbon or rye whiskey").name == "Bourbon or rye whiskey")
  }

  // MARK: Optional ingredients and garnishes

  @Test func optionalAndGarnishNeverBlockOrLowerTheScore() {
    let lines = [
      line("Gin"), IngredientLine("Angostura bitters", isOptional: true),
      IngredientLine("Orange twist", isGarnish: true), IngredientLine("Campari", isGarnish: true),
    ]
    let result = match(lines, ["gin", "aperol"])
    #expect(result.tier == .makeable && result.score == 1)
    #expect(result.missingExtras.map(\.keys) == [["angostura"], ["orange"]])
    // The Aperol garnish stands in for Campari, but doesn't make the drink "with substitutes".
    #expect(result.extras.last?.coverage?.key == "aperol")
  }

  /// Lines that resolve to the same key count once; a garnish that's also required isn't a hint.
  @Test func deduplicatesLines() {
    let lines = [
      line("Fresh lime juice"), line("Lime juice"), IngredientLine("Lime wedge", isGarnish: true),
      IngredientLine("Lime wheel", isGarnish: true),
    ]
    let result = match(lines, [])
    #expect(result.missing.map(\.keys) == [["lime-juice"]])
    // The wedge and wheel are limes, which the juice already needs.
    #expect(result.missingExtras.isEmpty)
    #expect(result.lines.count == 4)
  }

  @Test func staplesAreNeverAskedFor() {
    let result = match([line("Gin"), line("Water")], ["gin"])
    #expect(result.tier == .makeable)
    #expect(result.required.map(\.requirement.keys) == [["gin"]])
    #expect(result.lines[1].coverage?.source == .staple)
  }

  // MARK: Recipe tiers and scores

  @Test func scoreIsTheProductOfRequiredLines() {
    let result = match([line("Rye whiskey"), line("Campari")], ["bourbon", "aperol"])
    #expect(abs(result.score - 0.85 * 0.7) < 1e-9)
    #expect(result.tier == .substitutes(.works))
    #expect(result.substitutes.map(\.coverage.key) == ["aperol", "bourbon"])
  }

  @Test func missingCountsRequiredLinesOnly() {
    let result = match([line("Gin"), line("Campari"), line("Sweet vermouth")], ["aperol"])
    #expect(result.tier == .missing(2))
    #expect(result.score == 0)
    #expect(result.missing.map(\.name) == ["Gin", "Sweet vermouth"])
  }

  @Test func tiersOrder() {
    let tiers: [MatchTier] = [
      .missing(3), .substitutes(.lastResort), .makeable, .missing(1), .substitutes(.close),
    ]
    #expect(
      tiers.sorted() == [
        .makeable, .substitutes(.close), .substitutes(.lastResort), .missing(1), .missing(3),
      ])
  }

  /// "Bourbon or rye": either is exact; reports which one it used.
  @Test func alternativeLines() throws {
    let coverage = try #require(
      match([line("Bourbon or rye whiskey")], ["rye"]).required[0].coverage)
    #expect(coverage.key == "rye" && coverage.wanted == "rye" && coverage.score == 1)
    #expect(match([line("Bourbon or rye whiskey")], ["scotch"]).tier == .missing(1))
  }

  /// Wordings nothing lists match only themselves.
  @Test func unknownWordingsMatchExactly() {
    #expect(match([line("Yuzu juice")], ["yuzu juice"]).tier == .makeable)
    #expect(match([line("Yuzu juice")], ["lemon"]).tier == .missing(1))
  }

  // MARK: Library and unlocks

  @Test func improvementsFindWhatAKeyUnlocks() throws {
    let index = RecipeIndex(graph: graph, recipes: try SeedData.prepared())
    let bar: Set<IngredientKey> = ["gin", "sweet-vermouth", "lemon", "sugar", "soda-water"]
    let improvements = index.improvements(adding: "campari", to: bar)
    let ids = improvements.map(\.after.id)
    #expect(ids.contains("iba.negroni"))
    #expect(improvements.first?.after.tier == .makeable)
    // Every reported recipe really improves, and nothing else does.
    let all = index.matches(for: bar)
    let added = index.matches(for: bar.union(["campari"]))
    let expected = zip(all, added).filter { $1.isBetter(than: $0) }.map(\.0.id)
    #expect(Set(ids) == Set(expected))
    #expect(index.improvements(adding: "gin", to: bar).isEmpty)
  }

  /// Adding a fruit unlocks drinks through its juice, and through substitutes for related juices.
  @Test func improvementsFollowDerivations() throws {
    let index = RecipeIndex(graph: graph, recipes: try SeedData.prepared())
    let bar: Set<IngredientKey> = ["white-rum", "sugar", "mint", "soda-water"]
    let ids = index.improvements(adding: "lime", to: bar).map(\.after.id)
    #expect(ids.contains("iba.mojito") && ids.contains("iba.daiquiri"))
  }

  @Test func makeableCountMatchesMatches() throws {
    let index = RecipeIndex(graph: graph, recipes: try SeedData.prepared())
    let bar: Set<IngredientKey> = ["gin", "lime", "sugar", "campari", "sweet-vermouth"]
    #expect(index.makeableCount(for: bar) == index.matches(for: bar).count(where: \.canMake))
    #expect(
      index.makeableCount(for: bar, policy: .exact)
        <= index.makeableCount(for: bar, policy: .standard))
  }
}
