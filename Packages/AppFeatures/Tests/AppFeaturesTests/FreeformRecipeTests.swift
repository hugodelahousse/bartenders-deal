import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

/// The deterministic half of `RecipeDraftParser`: messy text → structured draft, no model.
@MainActor
struct FreeformRecipeTests {
  let parser = RecipeDraftParser.heuristicOnly()

  // MARK: Lines

  /// One ingredient line → (amount in ml unless stated, name after catalog matching).
  nonisolated static let lines: [(String, Amount?, String)] = [
    ("2oz rye", .ml(60), "Rye whiskey"),
    ("3/4 oz sweet vermouth", .ml(22.5), "Sweet vermouth"),
    ("couple dashes angostura", .measured(Measure(2, .dash)), "Angostura bitters"),
    ("¾ oz lime", .ml(22.5), "Lime juice"),
    ("1½ oz gin", .ml(45), "Gin"),
    ("1 1/2 ounces bourbon", .ml(45), "Bourbon"),
    ("half an ounce of simple syrup", .ml(15), "Simple syrup"),
    ("an ounce and a half of tequila", .ml(45), "Tequila"),
    ("45ml vodka", .ml(45), "Vodka"),
    ("4.5 cl Campari", .ml(45), "Campari"),
    ("top with soda", .approximate(.topUp), "Soda water"),
    ("prosecco to top", .approximate(.topUp), "Prosecco"),
    ("a splash of soda water", .approximate(.splash), "Soda water"),
    ("a few dashes orange bitters", .approximate(.few, unit: .dash), "Orange bitters"),
    ("1 barspoon maraschino", .measured(Measure(1, .barSpoon)), "Maraschino liqueur"),
    ("6-8 mint leaves", .measured(Measure(6, upTo: 8, .leaf)), "Mint"),
    ("1 egg white", .measured(Measure(1, .piece)), "Egg white"),
    ("rye, 2 oz", .ml(60), "Rye whiskey"),
    ("two dashes peychaud's", .measured(Measure(2, .dash)), "Peychaud's bitters"),
    ("a dash of absinthe", .measured(Measure(1, .dash)), "Absinthe"),
  ]

  @Test(arguments: lines.indices)
  func readsLine(_ index: Int) throws {
    let (text, amount, name) = Self.lines[index]
    let parsed = parser.parseWithoutModel(text)
    let ingredient = try #require(parsed.ingredients.first, "\(text)")
    #expect(ingredient.amount == amount, "\(text): \(String(describing: ingredient.amount))")
    #expect(ingredient.name == name, "\(text): \(ingredient.name)")
  }

  @Test func bareNumbersTakeTheRecipesUnit() {
    let oz = parser.parseWithoutModel("2 oz gin\n3/4 lemon juice")
    #expect(oz.ingredients.map(\.amount) == [.ml(60), .ml(22.5)])
    #expect(!oz.uncertain.contains(.ingredient(1)))
    let ml = parser.parseWithoutModel("60 ml gin\n20 lemon juice")
    #expect(ml.ingredients.map(\.amount) == [.ml(60), .ml(20)])
    // No unit anywhere: small numbers read as ounces, and it's a guess.
    let none = parser.parseWithoutModel("2 gin, 1 lemon juice")
    #expect(none.ingredients.map(\.amount) == [.ml(60), .ml(30)])
    #expect(none.uncertain.contains(.ingredient(0)))
  }

  @Test func convertsToOuncesWhenAsked() {
    let parser = RecipeDraftParser.heuristicOnly(volumeUnit: .oz)
    let parsed = parser.parseWithoutModel("45 ml gin, 1 oz lime juice")
    #expect(
      parsed.ingredients.map(\.amount) == [
        .measured(Measure(1.5, .oz)), .measured(Measure(1, .oz)),
      ])
  }

  /// The editor's parser: ounces typed by someone who uses ounces stay ounces (#187).
  @Test func theEditorKeepsYourUnit() {
    let text = "2oz rye, 3/4 oz sweet vermouth"
    func amounts(_ unit: VolumeUnit) -> [Amount?] {
      RecipeDraftParser(recipes: [], volumeUnit: unit).parseWithoutModel(text)
        .ingredients.map(\.amount)
    }
    #expect(amounts(.oz) == [.measured(Measure(2, .oz)), .measured(Measure(0.75, .oz))])
    #expect(amounts(.ml) == [.measured(Measure(60, .ml)), .measured(Measure(22.5, .ml))])
  }

  // MARK: Whole recipes

  @Test func manhattanFromTheIssue() {
    let parsed = parser.parseWithoutModel(
      "2oz rye, 3/4 sweet vermouth, couple dashes angostura, stir, coupe, cherry")
    #expect(
      parsed.ingredients.map(\.name) == ["Rye whiskey", "Sweet vermouth", "Angostura bitters"])
    #expect(parsed.ingredients.map(\.amount) == [.ml(60), .ml(22.5), .measured(Measure(2, .dash))])
    #expect(parsed.garnishes.map(\.name) == ["Cherry"])
    #expect(parsed.technique == .stir)
    #expect(parsed.glass == .cocktail)
    #expect(parsed.ice == Ice.none)
    #expect(parsed.notes.isEmpty)
    // Stated: method, glass, ingredients. Guessed: name and steps.
    #expect(parsed.uncertain == [.name, .steps])
    let recipe = parsed.recipe(id: "user.x")
    #expect(recipe.tags.baseSpirits.first == .whiskey)
    #expect(recipe.steps.contains { $0.contains("{3:cherry}") })
  }

  /// Messy inputs → what a person would expect.
  struct Case: Sendable, CustomTestStringConvertible {
    var text: String
    var name = ""
    var ingredients: [String]
    var garnishes: [String] = []
    var technique: Technique? = nil
    var glass: Glass? = nil
    var ice: Ice? = nil
    var hasNotes = false
    var testDescription: String { String(text.prefix(40)) }
  }

  nonisolated static let recipes: [Case] = [
    Case(
      text:
        "Negroni\n1 oz gin\n1 oz campari\n1 oz sweet vermouth\nstir, rocks, big cube, orange peel",
      name: "Negroni", ingredients: ["Gin", "Campari", "Sweet vermouth"],
      garnishes: ["Orange peel"], technique: .stir, glass: .rocks, ice: .cubes),
    Case(
      text:
        "Daiquiri: 2 oz white rum, 1 oz lime, 3/4 oz simple. Shake hard, double strain into a coupe.",
      name: "Daiquiri", ingredients: ["White rum", "Lime juice", "Simple syrup"],
      technique: .shake, glass: .cocktail, ice: Ice.none),
    Case(
      text:
        "- 50ml vodka\n- 25ml coffee liqueur\n- 1 shot espresso\nshake, martini glass, 3 coffee beans",
      ingredients: ["Vodka", "Coffee liqueur", "Espresso"], garnishes: ["Coffee beans"],
      technique: .shake, glass: .cocktail),
    Case(
      text:
        "Mojito. 6-8 mint leaves, 1 oz lime juice, 3/4 oz simple syrup, 2 oz white rum, top with soda. Muddle mint, build over crushed ice in a highball. Mint sprig to garnish.",
      name: "Mojito",
      ingredients: ["Mint", "Lime juice", "Simple syrup", "White rum", "Soda water"],
      garnishes: ["Mint sprig"], technique: .muddle, glass: .highball, ice: .crushed),
    Case(
      text:
        "Aperol spritz\n3 oz prosecco\n2 oz aperol\nsplash of soda\nwine glass over ice, orange slice",
      name: "Aperol Spritz", ingredients: ["Prosecco", "Aperol", "Soda water"],
      garnishes: ["Orange slice"], glass: .wine, ice: .cubes),
    Case(
      text:
        "old fashioned - 2 oz bourbon, 1 sugar cube, 2 dashes angostura, stir over a large cube, orange twist",
      name: "Old Fashioned", ingredients: ["Bourbon", "Sugar", "Angostura bitters"],
      garnishes: ["Orange twist"], technique: .stir, ice: .cubes),
    Case(
      text: "Last Word\n¾ gin\n¾ green chartreuse\n¾ maraschino\n¾ lime\nshaken, served up",
      name: "Last Word",
      ingredients: ["Gin", "Green Chartreuse", "Maraschino liqueur", "Lime juice"],
      technique: .shake, ice: Ice.none),
    Case(
      text:
        "Paloma: 2 oz tequila, 1/2 oz lime juice, pinch of salt, top with grapefruit soda, highball, ice",
      name: "Paloma", ingredients: ["Tequila", "Lime juice", "Salt", "Pink grapefruit soda"],
      glass: .highball),
    Case(
      text:
        "whiskey sour: 60ml bourbon, 30ml lemon juice, 22.5ml simple syrup, 1 egg white. dry shake, then shake with ice. strain into rocks glass over ice. garnish with a few drops of angostura",
      name: "Whiskey Sour",
      ingredients: ["Bourbon", "Lemon juice", "Simple syrup", "Egg white"],
      garnishes: ["Angostura bitters"], technique: .shake, glass: .rocks, ice: .cubes),
    Case(
      text:
        "Gimlet\n2 oz gin\n3/4 oz lime cordial\nshake and strain into a chilled coupe\nlime wheel",
      name: "Gimlet", ingredients: ["Gin", "Lime cordial"], garnishes: ["Lime wheel"],
      technique: .shake, glass: .cocktail, ice: Ice.none),
    Case(
      text:
        "Moscow mule — 2 oz vodka, 1/2 oz lime, ginger beer to top. Build in a copper mug with ice. Lime wedge.",
      name: "Moscow Mule", ingredients: ["Vodka", "Lime juice", "Ginger beer"],
      garnishes: ["Lime wedge"],
      technique: .build, glass: .copperMug, ice: .cubes),
    Case(
      text: "1 oz mezcal\n1 oz aperol\n1 oz yellow chartreuse\n1 oz lemon\nshake, coupe",
      ingredients: ["Mezcal", "Aperol", "Yellow Chartreuse", "Lemon juice"],
      technique: .shake, glass: .cocktail),
    Case(
      text:
        "Hemingway daiquiri\n2 oz rum\n3/4 oz lime\n1/2 oz grapefruit\n1 bsp maraschino\nshaken, up",
      name: "Hemingway Daiquiri",
      ingredients: ["Rum", "Lime juice", "Grapefruit juice", "Maraschino liqueur"],
      technique: .shake, ice: Ice.none),
    Case(
      text:
        "Martini. 2.5 oz gin, .5 oz dry vermouth, dash orange bitters (optional). stirred, martini glass, olive or twist",
      name: "Martini", ingredients: ["Gin", "Dry vermouth", "Orange bitters"],
      garnishes: ["Olive or twist"],
      technique: .stir, glass: .cocktail, ice: Ice.none),
    Case(
      text:
        "French 75\n1 oz gin\n1/2 oz lemon\n1/2 oz simple\nshake, strain into flute, top with champagne\nlemon twist",
      name: "French 75",
      ingredients: ["Gin", "Lemon juice", "Simple syrup", "Champagne"],
      garnishes: ["Lemon twist"], technique: .shake, glass: .flute, ice: Ice.none),
    Case(
      text:
        "Piña colada: 2 oz rum, 1.5 oz coconut cream, 1.5 oz pineapple juice. Blend with crushed ice, hurricane glass, pineapple wedge and a cherry",
      name: "Piña Colada", ingredients: ["Rum", "Coconut cream", "Pineapple juice"],
      garnishes: ["Pineapple wedge", "Cherry"], technique: .blend, glass: .hurricane,
      ice: .crushed),
    Case(
      text:
        "my grandma's thing — 2 parts gin to 1 part elderflower, lots of tonic, over ice. she swears by it",
      name: "My Grandma's Thing", ingredients: ["Gin", "Elderflower cordial", "Tonic water"],
      ice: .cubes, hasNotes: true),
    Case(
      text:
        "Sazerac\n2 oz rye\n1 sugar cube\n3 dashes peychauds\nabsinthe rinse\nstir, rocks glass no ice, lemon peel",
      name: "Sazerac", ingredients: ["Rye whiskey", "Sugar", "Peychaud's bitters"],
      garnishes: ["Lemon peel"], technique: .stir, glass: .rocks, ice: Ice.none, hasNotes: true),
    Case(
      text: "Espresso martini 50ml vodka 30ml espresso 20ml kahlua 10ml sugar syrup shake hard",
      name: "Espresso Martini", ingredients: ["Vodka", "Espresso", "Kahlua", "Sugar syrup"],
      technique: .shake),
  ]

  @Test(arguments: recipes)
  func readsRecipe(_ c: Case) {
    let parsed = parser.parseWithoutModel(c.text)
    #expect(parsed.name == c.name, "name: \(parsed.name)")
    #expect(
      parsed.ingredients.map(\.name) == c.ingredients,
      "ingredients: \(parsed.ingredients.map(\.name))")
    #expect(
      parsed.garnishes.map(\.name) == c.garnishes,
      "garnishes: \(parsed.garnishes.map(\.name)) notes: \(parsed.notes)")
    if let technique = c.technique { #expect(parsed.technique == technique) }
    if let glass = c.glass { #expect(parsed.glass == glass) }
    if let ice = c.ice { #expect(parsed.ice == ice) }
    #expect(parsed.notes.isEmpty != c.hasNotes, "notes: \(parsed.notes)")
  }

  @Test func neverDropsText() {
    let parsed = parser.parseWithoutModel(
      "2 oz gin, 1 oz lime, 3/4 simple, shake. my uncle invented this at a wedding in 1998")
    #expect(parsed.notes.contains { $0.contains("uncle") }, "\(parsed.notes) \(parsed.steps)")
  }

  @Test func unknownIngredientIsKeptAndFlagged() {
    let parsed = parser.parseWithoutModel("2 oz gin\n1 oz zorbleberry shrub")
    #expect(parsed.ingredients.map(\.name) == ["Gin", "Zorbleberry shrub"])
    #expect(parsed.uncertain.contains(.ingredient(1)))
    #expect(!parsed.uncertain.contains(.ingredient(0)))
  }

  @Test func tagsIngredientsInSteps() {
    let steps = StepTagger.tag(
      ["Stir the rye and vermouth with ice.", "Garnish with the cherry."],
      ingredients: [
        .init(name: "Rye whiskey", amount: .ml(60)), .init(name: "Sweet vermouth", amount: .ml(30)),
        .init(name: "Cherry", isGarnish: true),
      ])
    #expect(
      steps == ["Stir the {0:rye} and {1:vermouth} with ice.", "Garnish with the {2:cherry}."])
  }

  /// "Up", "neat" and "no ice" state no ice (`Ice.none`); text that says nothing about ice
  /// gives `nil`, so the assembler picks a default and marks it a guess.
  @Test(arguments: ["shaken, served up", "rocks glass no ice", "pour it neat", "straight up", "up"])
  func noIceIsStated(_ text: String) {
    #expect(KeywordReader.ice(in: text) == Ice.none)
  }

  @Test func silenceOnIceIsNil() {
    #expect(KeywordReader.ice(in: "2 oz gin, stir, lemon twist") == nil)
  }

  @Test func neatInARocksGlassHasNoIce() {
    let parsed = parser.parseWithoutModel(
      "2 oz bourbon, 2 dashes angostura, stir, rocks glass, neat")
    #expect(parsed.glass == .rocks)
    #expect(parsed.ice == Ice.none)
    #expect(!parsed.uncertain.contains(.ice))
  }

  // MARK: Model + fallback

  @Test func modelOutputIsGroundedInTheText() {
    // A model that invented a line and a glass: both flagged, the stated method wins.
    let sketch = RecipeSketch(
      name: "Manhattan",
      ingredients: [
        .init(text: "2oz rye", nameHint: "rye whiskey"),
        .init(text: "1 oz cherry heering", nameHint: "cherry heering"),
      ],
      technique: .shake, glass: .rocks)
    let parsed = RecipeAssembler(matcher: IngredientMatcher(catalog: Fixtures.catalog))
      .assemble(sketch, source: "Manhattan, 2oz rye, stirred")
    #expect(parsed.technique == .stir)
    #expect(parsed.glass == .rocks)
    #expect(parsed.uncertain.isSuperset(of: [.ingredient(1), .glass]))
    #expect(!parsed.uncertain.contains(.ingredient(0)))
    #expect(!parsed.uncertain.contains(.name))
  }

  @Test func aWhollyInventedRecipeIsRefused() async {
    let invented = RecipeSketch(
      name: "Old Fashioned",
      ingredients: [
        .init(text: "2 oz bourbon", nameHint: "bourbon"),
        .init(text: "1 sugar cube", nameHint: "sugar"),
      ])
    #expect(!invented.isGrounded(in: ""))
    #expect(!invented.isGrounded(in: "2 for tonight please"))
    #expect(invented.isGrounded(in: "old fashioned but with BOURBON, a sugar cube"))
    await #expect(throws: RecipeDraftParser.ParseError.nothingFound) {
      try await RecipeDraftParser().parse("  \n")
    }
  }

  @Test func unavailableModelFallsBackToTheTextAsDescription() {
    let draft = RecipeDraft.freeformFallback(text: "2 oz gin and some lime", id: "user.x")
    #expect(draft.summary == "2 oz gin and some lime")
    #expect(draft.mode == .new)
  }

  @Test func parsedDraftCarriesHighlightsAndNotes() {
    let parsed = parser.parseWithoutModel("2 oz gin\n1 oz zorbleberry shrub\nshake\nsee the photo")
    let draft = RecipeDraft(parsed: parsed, id: "user.x")
    #expect(draft.ingredients.map(\.name) == ["Gin", "Zorbleberry shrub"])
    #expect(draft.ingredients[0].quantity == "60")
    #expect(draft.uncertain.contains(.line(draft.ingredients[1].id)))
    #expect(draft.uncertain.contains(.name))
    #expect(draft.pendingNote?.contains("see the photo") == true)
    let recipe = draft.recipe()
    #expect(recipe.ingredients.count == 2)
  }
}
