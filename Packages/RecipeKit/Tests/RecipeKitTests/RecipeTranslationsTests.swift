import Foundation
import Testing

@testable import RecipeKit

/// The built-in recipes in French (#247): `recipes.fr.json` must keep up with the English seeds.
@Suite("Recipe translations")
struct RecipeTranslationsTests {
  static let french = RecipeTranslations.load(language: "fr")
  static let seeds: [Recipe] = BundledSeed.allCases.flatMap {
    (try? SeedCatalog.bundled($0).recipes) ?? []
  }

  @Test func loadsFrench() {
    #expect(Self.french.language == "fr")
    #expect(!Self.french.recipes.isEmpty)
    #expect(RecipeTranslations.load(language: "en").language == "en")
    #expect(RecipeTranslations.load(language: "fr-CA").language == "fr")
  }

  /// A translation is of one revision: when the English changes, bump its revision and the
  /// French must be updated (and its `revision` set) in the same change.
  @Test func translationsMatchTheirRecipesRevision() {
    let byID = Dictionary(uniqueKeysWithValues: Self.seeds.map { ($0.id, $0) })
    for (id, entry) in Self.french.recipes {
      guard let recipe = byID[id] else {
        Issue.record("\(id): no such recipe")
        continue
      }
      #expect(
        entry.revision == recipe.revision,
        "\(id): translates revision \(entry.revision), the recipe is at \(recipe.revision)")
    }
  }

  /// Same number of steps, and the same ingredient tags in each, so make mode, its quantities and
  /// the Live Activity line up with the English.
  /// Every built-in drink reads in French: a seed whose revision moves needs its French again.
  @Test func everySeedIsTranslated() {
    let missing = Self.seeds.filter {
      guard let entry = Self.french.recipes[$0.id] else { return true }
      return entry.revision != $0.revision || entry.summary == nil || entry.steps == nil
    }
    #expect(missing.map(\.id) == [])
  }

  @Test func stepsKeepTheirTags() {
    for recipe in Self.seeds {
      guard let steps = Self.french.recipes[recipe.id]?.steps else { continue }
      #expect(steps.count == recipe.steps.count, "\(recipe.id): \(steps.count) steps in French")
      for (english, french) in zip(recipe.steps, steps) {
        #expect(tags(recipe, english) == tags(recipe, french), "\(recipe.id): \(french)")
      }
    }
  }

  @Test func everyIngredientAndNoteIsTranslated() {
    let names = Set(Self.seeds.flatMap { $0.ingredients.map(\.name) })
    let notes = Set(Self.seeds.flatMap { $0.ingredients.compactMap(\.note) })
    #expect(names.filter { Self.french.ingredients[$0.lowercased()] == nil }.sorted() == [])
    #expect(notes.filter { Self.french.notes[$0.lowercased()] == nil }.sorted() == [])
  }

  @Test func showsTheTranslationOnlyForItsRevision() throws {
    var negroni = try #require(Self.seeds.first { $0.id == "iba.negroni" })
    #expect(negroni.shownSummary(Self.french).hasPrefix("Gin, Campari et vermouth rouge"))
    #expect(
      negroni.shownSteps(Self.french)[1] == "Verser {0:le gin}, {1:le Campari} et {2:le vermouth}.")
    #expect(
      negroni.shownPlainTextSteps(Self.french)[1] == "Verser le gin, le Campari et le vermouth.")
    #expect(negroni.ingredients[2].shownName(Self.french) == "Vermouth rouge")
    #expect(negroni.shownSummary(.english) == negroni.summary)

    negroni.revision += 1
    #expect(negroni.shownSummary(Self.french) == negroni.summary)
    #expect(negroni.shownSteps(Self.french) == negroni.steps)
  }

  @Test func unknownIngredientsKeepTheirName() {
    #expect(
      RecipeIngredient(name: "Grandma's cordial").shownName(Self.french) == "Grandma's cordial")
    #expect(RecipeIngredient(name: "lime").shownName(Self.french) == "Citron vert")
  }

  private func tags(_ recipe: Recipe, _ step: String) -> [Int] {
    recipe.stepSegments(step).compactMap {
      if case .ingredient(let index, _) = $0 { index } else { nil }
    }.sorted()
  }

  @Test func frenchAliasesAreSearchNames() throws {
    let recipe = try #require(Self.seeds.first { $0.id == "iba.irish-coffee" })
    let french = RecipeTranslations(
      language: "fr",
      recipes: [recipe.id: .init(revision: recipe.revision, aliases: ["Café irlandais"])],
      ingredients: [:], notes: [:])
    #expect(
      recipe.searchNames(french) == [recipe.name] + (recipe.aliases ?? []) + ["Café irlandais"])
    #expect(recipe.searchNames(.english) == recipe.allNames)
  }

  /// A drink French calls something else shows under that name, and its own still finds it.
  @Test func frenchNameIsShownAndEnglishStillFound() throws {
    let recipe = try #require(Self.seeds.first { $0.id == "common.white-negroni" })
    #expect(recipe.shownName(Self.french) == "Negroni blanc")
    #expect(recipe.searchNames(Self.french).prefix(2) == ["Negroni blanc", "White Negroni"])
    #expect(recipe.shownName(.english) == "White Negroni")
    let negroni = try #require(Self.seeds.first { $0.id == "iba.negroni" })
    #expect(negroni.searchNames(Self.french).filter { $0 == "Negroni" }.count == 1)
  }
}
