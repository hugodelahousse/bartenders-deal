import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// The app's use of CatalogKit's ingredient graph: buckets, captions and unlocks.
@MainActor
struct IngredientRelationshipTests {
  let matcher = BarMatcher()

  @Test func substitutesGetTheirOwnBucket() throws {
    let results = matcher.results(
      for: Fixtures.substitutesRecipes, bar: Fixtures.substitutesDemoBar)
    let subs = results.withSubstitutes.map(\.recipe.id)
    #expect(subs.contains("iba.manhattan") && subs.contains("iba.negroni"))
    #expect(results.canMake.map(\.recipe.id).contains("iba.whiskey-sour"))
    // Best first.
    let scores = results.withSubstitutes.map(\.score)
    #expect(scores == scores.sorted(by: >))
    let manhattan = try #require(results.withSubstitutes.first { $0.id == "iba.manhattan" })
    let swaps = CoverageText.swaps(in: manhattan)
    #expect(swaps.map(\.use) == ["Bourbon"] && swaps.map(\.replaces) == ["Rye whiskey"])
    #expect(CoverageText.spokenSwaps(swaps) == "Bourbon instead of Rye whiskey")
    #expect(CoverageText.swapsLine(swaps) == "Bourbon for rye whiskey")
    #expect(results.all.count == Fixtures.substitutesRecipes.count)
  }

  @Test func swapsReadAsASentence() {
    let swaps = [
      ("Lemon juice", "Lime juice"), ("Ginger ale", "Ginger beer"), ("Aperol", "Campari"),
    ]
    .map { (use: $0.0, replaces: $0.1) }
    #expect(
      CoverageText.swapsLine(swaps)
        == "Lemon juice for lime juice, ginger ale for ginger beer, Aperol for Campari")
    #expect(CoverageText.midSentence("Old Tom gin") == "Old Tom gin")
  }

  @Test func derivedIngredientsCountAsOwned() {
    // Limes and sugar: lime juice and simple syrup come from them.
    let match = matcher.match(Fixtures.recipe("iba.daiquiri"), bar: ["white-rum", "lime", "sugar"])
    #expect(match.canMake)
  }

  @Test func captionsAreInPlainWords() throws {
    let sour = matcher.match(Fixtures.recipe("iba.whiskey-sour"), bar: Fixtures.substitutesDemoBar)
    let captions = Dictionary(
      sour.lines.map { ($0.line.name, CoverageText.caption(for: $0)) }
    ) { a, _ in a }
    #expect(captions["Fresh lemon juice"]??.text == "Squeeze the lemons")
    let daiquiri = matcher.match(Fixtures.recipe("iba.daiquiri"), bar: Fixtures.substitutesDemoBar)
    let lime = try #require(daiquiri.lines.first { $0.line.name == "Fresh lime juice" })
    let sub = try #require(CoverageText.caption(for: lime))
    #expect(sub.symbol == CoverageText.swapSymbol && sub.text.hasPrefix("Lemon juice · "))
    #expect(sub.spoken.hasPrefix("Use Lemon juice instead, "))
    for line in sour.lines + daiquiri.lines {
      let text = CoverageText.caption(for: line)?.text ?? ""
      #expect(!text.contains("%"), "\(line.line.name): \(text)")
    }
    var highball = Fixtures.recipe("common.gin-and-tonic")
    highball.ingredients = [RecipeIngredient(name: "Soda water")]
    let soda = matcher.match(highball, bar: ["tonic-water"])
    let pinch = try #require(CoverageText.caption(for: soda.lines[0]))
    #expect(pinch.text.hasPrefix("Tonic water · in a pinch"))
    #expect(pinch.spoken.hasPrefix("In a pinch, use Tonic water"))
  }

  @Test func unlocksFollowDerivations() {
    let index = matcher.index(Fixtures.library.recipes)
    let improvements = index.improvements(adding: ["lime"], to: Fixtures.limelessBar)
    let made = improvements.filter(\.after.canMakeWithSubstitutes).map(\.id)
    #expect(made.contains("iba.daiquiri") && made.contains("iba.mojito"))
    let summary = CatalogItemDetailView.unlockSummary(
      improvements.filter(\.after.canMakeWithSubstitutes), closer: 3)
    #expect(summary.hasPrefix("Adding it lets you make") && summary.hasSuffix("3 more get closer."))
  }

  @Test func upgradesAreNotNewDrinks() {
    let index = matcher.index(Fixtures.substitutesRecipes)
    let improvements = index.improvements(adding: ["rye"], to: Fixtures.substitutesDemoBar)
    #expect(improvements.map(\.id).contains("iba.manhattan"))
    // The singular comes from the app's String Catalog, which only a test run hosted in the app
    // loads (simless); unhosted simulator runs read the plural key as written.
    if Bundle.main.url(forResource: "Localizable", withExtension: "stringsdict") != nil {
      #expect(
        CatalogItemDetailView.unlockSummary(improvements, closer: 0)
          == "Adding it means 1 drink no longer needs a substitute.")
    }
    #expect(CatalogItemDetailView.unlockDetail(improvements[0]) == "No substitute needed")
  }

  /// A bar row opens the item named like its key (the fruit, not the purée); brands show only where the bottle matters.
  @Test func barRowsOpenTheirItem() throws {
    let model = MyBarModel(recipes: Fixtures.library.recipes)
    #expect(model.item(for: "passion-fruit")?.id == "cat.passion-fruit")
    #expect(model.item(for: "sweet-vermouth")?.id == "cat.vermouth.sweet")
    #expect(model.item(for: "lime")?.id == "cat.lime")
    let catalog = try #require(Fixtures.catalog)
    func brands(_ id: CatalogItemID) throws -> [String] {
      CatalogItemDetailView(item: try #require(catalog.item(id)), catalog: catalog, recipes: [])
        .brands
    }
    #expect(try brands("cat.vermouth.sweet").contains("Carpano Antica Formula"))
    #expect(try brands("cat.lime").isEmpty)
    #expect(try brands("cat.campari").isEmpty, "Campari is the brand")
  }
}
