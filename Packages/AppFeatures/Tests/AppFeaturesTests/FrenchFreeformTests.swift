import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// Recipes typed or pasted in French (#247): the same deterministic reader as English, giving the
/// English names recipes store.
@MainActor
struct FrenchFreeformTests {
  let parser = RecipeDraftParser.heuristicOnly()

  /// One French line → (amount, name after catalog matching).
  nonisolated static let lines: [(String, Amount?, String)] = [
    ("4,5 cl de gin", .ml(45), "Gin"),
    ("1,5 cl de sirop de sucre", .ml(15), "Simple syrup"),
    ("2 cl de jus de citron vert", .ml(20), "Lime juice"),
    ("2 cl de citron vert", .ml(20), "Lime juice"),
    ("3 cl de vermouth rouge", .ml(30), "Sweet vermouth"),
    ("2 traits d'Angostura", .measured(Measure(2, .dash)), "Angostura bitters"),
    ("un trait de bitters orange", .measured(Measure(1, .dash)), "Orange bitters"),
    ("1 cuillère de bar de sirop de sucre", .measured(Measure(1, .barSpoon)), "Simple syrup"),
    ("une cuillère à café de sucre", .measured(Measure(1, .teaspoon)), "Sugar"),
    ("quelques gouttes d'Angostura", .approximate(.few, unit: .drop), "Angostura bitters"),
    ("1 pincée de sel", .measured(Measure(1, .pinch)), "Salt"),
    ("6 feuilles de menthe", .measured(Measure(6, .leaf)), "Mint"),
    ("6 à 8 feuilles de menthe", .measured(Measure(6, upTo: 8, .leaf)), "Mint"),
    ("1 brin de menthe", .measured(Measure(1, .sprig)), "Mint"),
    ("1 rondelle d'orange", .measured(Measure(1, .slice)), "Orange"),
    ("1 quartier de citron vert", .measured(Measure(1, .wedge)), "Lime"),
    ("1 morceau de sucre", .measured(Measure(1, .cube)), "Sugar"),
    ("top eau gazeuse", .approximate(.topUp), "Soda water"),
    ("compléter à l'eau gazeuse", .approximate(.topUp), "Soda water"),
    ("Compléter de ginger beer", .approximate(.topUp), "Ginger beer"),
    ("eau gazeuse pour compléter", .approximate(.topUp), "Soda water"),
    ("1 blanc d'œuf", .measured(Measure(1, .piece)), "Egg white"),
    ("2 cl et demi de Campari", .ml(25), "Campari"),
  ]

  @Test(arguments: lines.indices)
  func readsLine(_ index: Int) throws {
    let (text, amount, name) = Self.lines[index]
    let parsed = parser.parseWithoutModel(text)
    let ingredient = try #require(parsed.ingredients.first, "\(text)")
    #expect(ingredient.amount == amount, "\(text): \(String(describing: ingredient.amount))")
    #expect(ingredient.name == name, "\(text): \(ingredient.name)")
  }

  @Test func theNameKeepsNoArticleOrDecimal() {
    #expect(LineAmount("4,5 cl de gin").name == "gin")
    #expect(LineAmount("2 traits d'Angostura").name == "angostura")
    #expect(LineAmount("1 cuillère de bar de sirop").name == "sirop")
    #expect(LineAmount("1,5 cl de jus d'ananas").name == "jus d'ananas")
    #expect(LineAmount("twist d'orange").name == "twist d'orange")
    #expect(LineAmount("2 cl de sirop (facultatif)").isOptional)
    #expect(LineAmount("sel selon votre goût").amount == .approximate(.toTaste, nil))
  }

  @Test func garnishes() {
    let parsed = parser.parseWithoutModel(
      "4,5 cl de gin\n2 cl de jus de citron\ndécorer d'un zeste de citron")
    #expect(parsed.garnishes.map(\.name) == ["Lemon zest"])
    let twist = parser.parseWithoutModel("6 cl de gin, 1 cl de vermouth sec, twist d'orange")
    #expect(twist.garnishes.map(\.name) == ["Orange twist"])
  }

  @Test func aWholeFrenchRecipe() {
    let parsed = parser.parseWithoutModel(
      """
      Negroni
      3 cl de gin
      3 cl de Campari
      3 cl de vermouth rouge
      Remuer au verre à mélange, servir sur glace dans un verre old fashioned, rondelle d'orange
      """)
    #expect(parsed.name == "Negroni")
    #expect(parsed.ingredients.map(\.name) == ["Gin", "Campari", "Sweet vermouth"])
    #expect(parsed.ingredients.map(\.amount) == [.ml(30), .ml(30), .ml(30)])
    #expect(parsed.technique == .stir)
    #expect(parsed.glass == .rocks)
    #expect(parsed.ice == .cubes)
    #expect(parsed.garnishes.map(\.name) == ["Orange slice"])
  }

  @Test func aMojitoWithItsSteps() {
    let parsed = parser.parseWithoutModel(
      """
      Mojito : 6 feuilles de menthe, 4,5 cl de rhum blanc, 2,5 cl de jus de citron vert, \
      2 cuillères de bar de sucre, compléter à l'eau gazeuse. Piler la menthe avec le sucre. \
      Servir sur glace pilée.
      """)
    #expect(parsed.name == "Mojito")
    #expect(
      parsed.ingredients.map(\.name) == ["Mint", "White rum", "Lime juice", "Sugar", "Soda water"])
    #expect(parsed.ingredients[1].amount == .ml(45))
    #expect(parsed.ingredients[2].amount == .ml(25))
    #expect(parsed.ingredients[3].amount == .measured(Measure(2, .barSpoon)))
    #expect(parsed.technique == .muddle)
    #expect(parsed.ice == .crushed)
    // "Servir sur glace pilée" only says the ice, like "served over crushed ice".
    #expect(parsed.steps == ["Piler la menthe avec le sucre."])
  }

  @Test(arguments: [
    ("Frapper avec de la glace, filtrer dans une coupe", Technique.shake, Glass.cocktail),
    ("Secouez puis double filtrer dans un verre à cocktail", .shake, .cocktail),
    ("Construire au verre, verre haut", .build, .highball),
    ("Mixer avec de la glace pilée, verre tiki", .blend, .tiki),
  ])
  func methodAndGlass(_ method: String, technique: Technique, glass: Glass) {
    let parsed = parser.parseWithoutModel(
      "4,5 cl de rhum blanc, 2 cl de jus de citron vert. \(method)")
    #expect(KeywordReader.technique(in: method) == technique, "\(method)")
    #expect(parsed.technique == technique, "\(method)")
    #expect(parsed.glass == glass, "\(method)")
  }

  @Test func cutIsNotACoupe() {
    #expect(KeywordReader.glass(in: "1 citron vert coupé en quartiers") == nil)
    #expect(KeywordReader.glass(in: "servir dans une coupe") == .cocktail)
  }

  @Test func iceInFrench() {
    #expect(KeywordReader.ice(in: "servir sur glace") == .cubes)
    #expect(KeywordReader.ice(in: "sur de la glace pilée") == .crushed)
    #expect(KeywordReader.ice(in: "un gros glaçon") == .cubes)
    #expect(KeywordReader.ice(in: "servir sans glace") == Ice.none)
  }

  @Test func frenchNamesGiveEnglishNames() {
    let matcher = IngredientMatcher(catalog: Fixtures.catalog)
    #expect(matcher.match("citron vert")?.name == "Lime")
    #expect(matcher.match("jus de citron vert")?.name == "Lime juice")
    #expect(matcher.match("vermouth sec")?.name == "Dry vermouth")
    #expect(matcher.match("blanc d'oeuf")?.name == "Egg white")
    #expect(matcher.match("zeste de citron")?.name == "Lemon zest")
    // English is unchanged.
    #expect(matcher.match("lime juice")?.name == "Lime juice")
    #expect(matcher.match("rye")?.name == "Rye whiskey")
  }
}
