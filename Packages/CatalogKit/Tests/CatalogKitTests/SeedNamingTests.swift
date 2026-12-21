import Foundation
import Testing

@testable import CatalogKit

/// The bundled seeds name each ingredient one way (#192), so aggregate lists don't show "Mint",
/// "Fresh mint" and "Mint leaves" side by side.
///
/// House style: a mixing line uses the ingredient's name and puts the form in its amount or note
/// ("Mint", 6 sprigs; "Sugar", superfine). Squeezed juices are "Fresh … juice". Garnish cuts keep
/// the cut in the name, because the drink art reads it: twist (never zest or peel), slice (never
/// wheel), wedge, sprig.
@Suite("Seed ingredient names")
struct SeedNamingTests {
  let vocabulary = try! IngredientVocabulary.bundled()

  /// Ingredients the seeds name in several ways on purpose: a different style, part or cut, which
  /// a recipe needs to say. A new spelling of one of these, or a second spelling of any other
  /// ingredient, fails until it's listed here or renamed to the existing one.
  static let variants: [IngredientKey: Set<String>] = [
    "gin": ["Gin", "London dry gin"],
    "cognac": ["Cognac", "Brandy", "Cognac or brandy"],
    "white-rum": [
      "White rum", "White Cuban rum", "Cuban rum", "Cuban aguardiente",
      "Jamaican overproof white rum",
    ],
    "dark-rum": [
      "Aged rum", "Blended aged rum", "Dark rum", "Jamaican rum", "Jamaican dark rum",
      "Amber Jamaican rum", "Gold Jamaican rum", "Gold Puerto Rican rum", "Demerara rum",
      "Blackstrap rum", "Navy rum", "Martinique molasses rum", "Gosling's Black Seal rum",
    ],
    "orange-liqueur": ["Triple sec", "Cointreau", "Orange curaçao", "Grand Marnier"],
    "peach-liqueur": ["Peach brandy", "Peach schnapps"],
    "creme-de-cacao": ["Crème de cacao", "White crème de cacao"],
    "creme-de-menthe": ["Green crème de menthe", "White crème de menthe"],
    "sparkling-wine": ["Champagne", "Prosecco", "Brut Champagne or Prosecco", "Sparkling wine"],
    "angostura": ["Angostura bitters", "Amargo bitters"],
    "sugar": ["Sugar", "Sugar rim"],
    "salt": ["Salt", "Salt rim"],
    "eggs": ["Egg white", "Egg yolk"],
    "coffee": ["Espresso", "Hot coffee", "Coffee beans"],
    "olives": ["Green olive", "Olive brine"],
    "passion-fruit": ["Passion fruit", "Passion fruit purée"],
    "ginger": ["Ginger", "Candied ginger"],
    "chili": ["Red chili pepper", "Jalapeño"],
    "berries": ["Berries", "Blackberries", "Raspberries", "Strawberries"],
    "mint": ["Mint", "Mint sprig"],
    "lemon": ["Lemon", "Lemon twist", "Lemon slice", "Lemon wedge"],
    "lime": ["Lime", "Lime twist", "Lime slice", "Lime wedge"],
    "orange": ["Orange", "Orange twist", "Orange slice", "Orange wedge"],
    "grapefruit": ["Grapefruit twist", "Grapefruit wedge"],
    "pineapple": ["Pineapple", "Pineapple slice", "Pineapple wedge"],
  ]

  private func seedNames() throws -> Set<String> {
    Set(try SeedData.library().flatMap { $0.ingredients.map(\.name) })
  }

  @Test func everyNameIsInTheVocabulary() throws {
    for name in try seedNames() {
      #expect(vocabulary.knows(name), "\(name) isn't a wording in ingredients.json")
    }
  }

  @Test func eachIngredientHasOneSpellingUnlessListed() throws {
    let byKeys = Dictionary(grouping: try seedNames()) { vocabulary.keys(forIngredient: $0) }
    for (keys, names) in byKeys where keys.count == 1 {
      let key = keys[0]
      if let allowed = Self.variants[key] {
        #expect(Set(names) == allowed, "\(key): seeds say \(names.sorted())")
      } else {
        #expect(names.count == 1, "\(key) is spelled \(names.sorted()): pick one")
      }
    }
  }

  @Test func cutsUseTheHouseWords() throws {
    for name in try seedNames() {
      let words = Set(name.lowercased().split(separator: " "))
      #expect(
        words.isDisjoint(with: ["zest", "peel", "wheel", "leaf", "leaves"]),
        "\(name): use twist, slice, or the amount (6 leaves)")
      #expect(
        !name.lowercased().hasPrefix("fresh ") || name.lowercased().hasSuffix(" juice"),
        "\(name): only squeezed juices say Fresh")
    }
  }
}
