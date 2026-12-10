import CatalogKit
import CoreGraphics
import Foundation
import Testing
import UIKit

@testable import AppFeatures

@MainActor
struct BarScanMatcherTests {
  let matcher = ScanFixtures.matcher

  private func keys(_ texts: [String]) -> [IngredientKey] {
    matcher.read(texts.enumerated().map { ScanLabel(id: $0.offset, lines: [$0.element]) })
      .findings.map(\.key)
  }

  @Test func groupsLinesIntoBottles() {
    let labels = ScanLabel.group(ScanFixtures.texts)
    #expect(labels.map(\.lines) == ScanFixtures.shelf)
  }

  @Test func readsTheFixtureShelf() {
    let result = matcher.read(ScanLabel.group(ScanFixtures.texts))
    #expect(
      result.findings.map(\.key) == [
        "gin", "campari", "sweet-vermouth", "orange-liqueur", "angostura", "rye",
      ])
    #expect(result.findings.map(\.item.id).contains("cat.gin.london-dry"))
    // "Rittenhouse" alone is a brand's first word: a guess.
    #expect(result.findings.first { $0.key == "rye" }?.source == .guess)
    #expect(result.findings.filter { $0.source == .guess }.count == 1)
    #expect(result.unrecognized.map(\.text) == ["HAMILTON 86 DEMERARA", "ESTD 1862 70cl 40% vol"])
  }

  @Test(arguments: [
    ("Tanqueray", "gin"),
    ("BEEFEATER LONDON DRY GIN", "gin"),
    ("Buffalo Trace Kentucky Straight Bourbon Whiskey", "bourbon"),
    ("Noilly Prat Original Dry", "dry-vermouth"),
    ("Aperol aperitivo", "aperol"),
    ("Luxardo Maraschino originale", "maraschino"),
    ("Fever-Tree Indian Tonic", "tonic-water"),
    ("ANGOSTURA ORANGE BITTERS", "orange-bitters"),
    ("Chartreuse Verte", "green-chartreuse"),
    ("KAHLÚA", "coffee-liqueur"),
  ])
  func matchesOneLabel(text: String, key: IngredientKey) {
    #expect(keys([text]) == [key])
  }

  @Test func ignoresLabelNoise() {
    #expect(
      keys([
        "PRODUCT OF FRANCE", "70cl 40% vol", "DISTILLED", "infused with cucumber and rose",
        "contains sugar", "ESTD 1862",
      ]).isEmpty)
  }

  @Test func twoBottlesReadAsOneLabelGiveTwoFindings() {
    #expect(Set(keys(["CAMPARI APEROL"])) == ["campari", "aperol"])
    // A generic second word isn't a second bottle.
    #expect(keys(["Campari bitter orange"]) == ["campari"])
  }

  @Test func theModelsKindMapsToAnItem() {
    let label = ScanLabel(id: 0, lines: ["MONKEY 47"])
    #expect(matcher.finding(forKind: "London dry gin", in: label)?.key == "gin")
    #expect(matcher.finding(forKind: "orange liqueur", in: label)?.key == "orange-liqueur")
    #expect(matcher.finding(forKind: "Demerara rum", in: label)?.source == .guess)
    #expect(matcher.finding(forKind: "something", in: label) == nil)
  }

  @Test func everyBottleInTheCatalogCanBeFound() throws {
    let catalog = try #require(Fixtures.catalog)
    let bottles = catalog.items.filter {
      $0.category != .produce && !BarScanMatcher.skipped.contains($0.id)
    }
    #expect(Set(bottles.map(\.id)) == matcher.itemIDs)
    for item in bottles {
      // Each item's own name finds it (or an item stocking the same bar key).
      let found = keys([item.name])
      #expect(found == [matcher.key(for: item.id)!], "\(item.id)")
    }
  }
}

@MainActor
struct BarScanModelTests {
  @Test func confirmingScanRegroupsRecipesUsingTheSharedBar() async {
    let bars = BarStore(home: [])
    let recipe = Fixtures.recipe("iba.negroni")
    let inventory = MyBarModel(recipes: [recipe], bars: bars)
    let scan = BarScanModel(
      bars: bars, matcher: ScanFixtures.matcher, guesser: nil, isCameraAvailable: false,
      readText: { _ in ScanFixtures.texts })

    #expect(inventory.results.missingThreeOrMore.map(\.id) == [recipe.id])
    await scan.scan(UIImage())
    #expect(inventory.results.missingThreeOrMore.map(\.id) == [recipe.id])
    scan.addSelected()
    #expect(inventory.results.canMake.map(\.id) == [recipe.id])
  }

  @Test func reviewTicksWhatTheBarLacksAndAddsOnlyToTheCurrentBar() async {
    let bars = BarStore.threeBars(current: 2)
    let others = bars.bars.filter { $0.id != bars.currentID }
    let model = BarScanModel(
      bars: bars, matcher: ScanFixtures.matcher,
      guesser: FixedBottleGuesser(answers: ScanFixtures.guesses), isCameraAvailable: false,
      readText: { _ in ScanFixtures.texts })
    #expect(model.phase == .choosing)

    await model.scan(UIImage())
    #expect(model.phase == .review)
    // The model placed Hamilton; the bare "ESTD" label stays unrecognized.
    #expect(model.result.findings.map(\.key).contains("dark-rum"))
    #expect(model.result.unrecognized.map(\.text) == ["ESTD 1862 70cl 40% vol"])
    // Cabin already has orange liqueur: listed, not ticked, listed last.
    #expect(!model.selected.contains("orange-liqueur"))
    #expect(model.findings.last?.key == "orange-liqueur")
    #expect(model.toAdd.count == 6)

    model.toggle(model.result.findings.first { $0.key == "rye" }!)
    #expect(model.addSelected() == 5)
    #expect(bars.currentIngredients.isSuperset(of: ["gin", "campari", "dark-rum"]))
    #expect(!bars.currentIngredients.contains("rye"))
    #expect(bars.bars.filter { $0.id != bars.currentID } == others)
  }

  @Test func nothingIsAddedWithoutConfirmation() async {
    let bars = BarStore(home: ["lime"])
    let model = BarScanModel(
      bars: bars, matcher: ScanFixtures.matcher, guesser: nil, isCameraAvailable: false,
      readText: { _ in ScanFixtures.texts })
    await model.scan(UIImage())
    #expect(bars.currentIngredients == ["lime"])
  }

  @Test func aFailedReadSaysSo() async {
    struct Failure: Error {}
    let model = BarScanModel(
      bars: BarStore(), matcher: ScanFixtures.matcher, guesser: nil, isCameraAvailable: false,
      readText: { _ in throw Failure() })
    await model.scan(UIImage())
    guard case .failed = model.phase else {
      Issue.record("expected .failed, got \(model.phase)")
      return
    }
  }

  /// The real pipeline on a drawn shelf: Vision's text recognition, grouping, matching.
  @Test func visionReadsTheDrawnShelf() async throws {
    let texts = try await LabelReader.read(ScanFixtures.image())
    let found = Set(ScanFixtures.matcher.read(ScanLabel.group(texts)).findings.map(\.key))
    let expected: Set<IngredientKey> = [
      "gin", "campari", "sweet-vermouth", "orange-liqueur", "angostura", "rye",
    ]
    #expect(found.intersection(expected).count >= 5, "read \(texts.map(\.text)), found \(found)")
  }
}
