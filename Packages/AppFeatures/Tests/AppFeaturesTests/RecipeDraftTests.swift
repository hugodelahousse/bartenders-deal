import CatalogKit
import Foundation
import RecipeKit
import Testing

@testable import AppFeatures

@MainActor
struct RecipeDraftTests {
  @Test(
    arguments: [
      ("30", 30.0, nil), ("22.5", 22.5, nil), ("22,5", 22.5, nil), ("1/2", 0.5, nil),
      ("½", 0.5, nil), ("1 1/2", 1.5, nil), ("1½", 1.5, nil), ("6-8", 6, 8), ("6 – 8", 6, 8),
    ] as [(String, Double, Double?)])
  func parsesQuantities(_ text: String, value: Double, upTo: Double?) throws {
    let parsed = try #require(QuantityText.parse(text))
    #expect(parsed.value == value)
    #expect(parsed.upTo == upTo)
  }

  @Test(arguments: ["", "abc", "0", "8-6", "1/0", "1-2-3"])
  func rejectsBadQuantities(_ text: String) {
    #expect(QuantityText.parse(text) == nil)
  }

  @Test func newLinesStartInTheUnitYouUse() {
    var draft = RecipeDraft.new(id: "user.x")
    draft.startLines(in: .oz)
    #expect(draft.newLineUnit == .oz)
    #expect(draft.ingredients.map(\.unit) == [.measure(.oz)])
    // Still blank, so "describe it" may fill it.
    #expect(draft.ingredients.allSatisfy(draft.isUntouched))

    // A recipe's own lines stay as written.
    var remix = RecipeDraft.remix(of: Fixtures.recipe("iba.negroni"), id: "user.remix")
    remix.startLines(in: .oz)
    #expect(remix.ingredients.allSatisfy { $0.unit == .measure(.ml) })
    #expect(remix.newLineUnit == .oz)
  }

  @Test func onlyVolumesSwitchUnit() {
    func switches(_ name: String, _ amount: Amount?) -> Bool {
      RecipeIngredient(name: name, amount: amount).followsVolumeUnit
    }
    #expect(switches("Gin", .measured(Measure(30, .ml))))
    #expect(switches("Gin", .measured(Measure(1, .oz))))
    #expect(!switches("Angostura bitters", .measured(Measure(2, .dash))))
    #expect(!switches("Soda water", .approximate(.topUp, unit: nil)))
    #expect(!switches("Orange peel", nil))
  }

  @Test func remixDraftRoundTripsTheRecipe() {
    let negroni = Fixtures.recipe("iba.negroni")
    let draft = RecipeDraft.remix(of: negroni, id: "user.remix")
    let recipe = draft.recipe()
    #expect(recipe.id == "user.remix")
    #expect(recipe.remixedFrom == "iba.negroni")
    #expect(recipe.ingredients == negroni.ingredients)
    #expect(recipe.steps == negroni.plainTextSteps)
    #expect(recipe.tags == negroni.tags)
    #expect(draft.canSave)
  }

  @Test func aRemixKeepsItsParentsTaste() {
    let tonic = Fixtures.recipe("common.gin-and-tonic")
    let draft = RecipeDraft.remix(of: tonic, id: "user.remix")
    #expect(draft.taste == tonic.taste)
    #expect(draft.recipe().taste == tonic.taste)
  }

  /// The guess is a suggestion: saved only once the user takes it or changes it.
  @Test func theGuessIsNeverSavedUnasked() {
    var draft = RecipeDraft.new(id: "user.new")
    draft.name = "House Tonic"
    draft.ingredients = [
      .init(name: "Gin", quantity: "50"), .init(name: "Tonic water", quantity: "150"),
    ]
    #expect(draft.suggestedTaste?[.bitter] ?? 0 > 0)
    #expect(draft.recipe().taste == nil)

    draft.taste = draft.suggestedTaste
    draft.taste?[.sweet] = 2
    #expect(draft.recipe().taste?[.sweet] == 2)

    draft.taste = RecipeTaste()
    #expect(draft.recipe().taste == nil)  // cleared all: back to guessing
  }

  @Test func everySeedRecipeRoundTripsThroughTheEditor() {
    for recipe in Fixtures.library.recipes {
      let edited = RecipeDraft.remix(of: recipe, id: "user.x").recipe()
      #expect(edited.ingredients == recipe.ingredients, "\(recipe.id)")
    }
  }

  @Test func newDraftBuildsAUserRecipe() {
    var draft = RecipeDraft.new(id: "user.new")
    #expect(!draft.canSave)
    draft.name = "  Gin Basil Smash "
    #expect(!draft.canSave)  // no ingredient yet
    draft.ingredients[0].name = "Gin"
    draft.ingredients[0].quantity = "60"
    draft.ingredients.append(.init(name: "Lemon juice", quantity: "¾", unit: .measure(.oz)))
    draft.ingredients.append(.init(name: "Soda water", unit: .approximate(.topUp, nil)))
    draft.ingredients.append(.init(name: "  "))  // blank lines are dropped
    draft.garnishes = [.init(name: "Basil leaf", unit: .none)]
    draft.steps = [.init(text: "Muddle basil."), .init(text: " ")]
    #expect(draft.canSave)

    let recipe = draft.recipe()
    #expect(recipe.name == "Gin Basil Smash")
    #expect(recipe.source == .user)
    #expect(recipe.remixedFrom == nil)
    #expect(
      recipe.ingredients == [
        RecipeIngredient(name: "Gin", amount: .ml(60)),
        RecipeIngredient(name: "Lemon juice", amount: .measured(Measure(0.75, .oz))),
        RecipeIngredient(name: "Soda water", amount: .approximate(.topUp)),
        RecipeIngredient(name: "Basil leaf", isGarnish: true),
      ])
    #expect(recipe.steps == ["Muddle basil."])
    #expect(recipe.tags.baseSpirits == [.gin])
  }

  @Test func detectsBaseSpirits() {
    #expect(BaseSpirit.detect(in: ["Ginger beer", "Vodka"]) == [.vodka])
    #expect(
      BaseSpirit.detect(in: ["Mezcal", "Campari", "Sweet vermouth"]) == [.mezcal, .bitterOrLiqueur])
    #expect(BaseSpirit.detect(in: ["Rye whiskey", "Bourbon"]) == [.whiskey])
    #expect(BaseSpirit.detect(in: ["Aged rum", "Rhum agricole"]) == [.rum, .rhumAgricole])
    #expect(BaseSpirit.detect(in: ["London dry gin"]) == [.gin])
  }

  @Test func remixSwapsSpiritsWhenIngredientsChange() {
    var draft = RecipeDraft.remix(of: Fixtures.recipe("iba.negroni"), id: "user.remix")
    draft.ingredients[0].name = "Mezcal"
    #expect(draft.recipe().tags.baseSpirits.first == .mezcal)
  }

  @Test func ingredientPickerOffersMyBarShelves() {
    let shelves = IngredientPicker.shelves(recipes: Fixtures.library.recipes, search: "")
    #expect(shelves.first?.title == "Spirits")
    #expect(shelves.flatMap(\.names).contains("Campari"))
    let lime = IngredientPicker.shelves(recipes: Fixtures.library.recipes, search: "lim")
    #expect(lime.flatMap(\.names).allSatisfy { $0.lowercased().contains("lim") })
    #expect(!lime.isEmpty)
  }

  /// Each ingredient once; while searching, recipes' wordings of it sit under it (#192).
  @Test func ingredientPickerListsWordingsUnderTheirIngredient() {
    func rows(_ search: String) -> [IngredientPicker.Row] {
      IngredientPicker.shelves(recipes: Fixtures.library.recipes, search: search)
        .flatMap(\.rows)
    }
    let limes = rows("lime").first { $0.name == "Limes" }
    #expect(limes?.forms == ["Fresh lime juice", "Lime slice", "Lime twist", "Lime wedge"])
    #expect(rows("lime").filter { $0.name == "Limes" }.count == 1)
    #expect(rows("mint").map(\.name) == ["Mint"])
    #expect(rows("mint").first?.forms == ["Mint sprig"])
    // A wording that matches finds its ingredient even when the name doesn't.
    #expect(rows("twist").contains { $0.name == "Lemons" && $0.forms == ["Lemon twist"] })
    #expect(rows("").allSatisfy { $0.forms.isEmpty })
    #expect(rows("cherry").contains { $0.name == "Cocktail cherries" && $0.forms.isEmpty })
    let names = rows("").map(\.name)
    #expect(names.count == Set(names).count)
  }
}

@MainActor
struct BrowseMineTests {
  @Test func mineFilterShowsOnlyUserRecipes() {
    let model = BrowseModel(recipes: Fixtures.myLibrary.recipes, query: .init(onlyMine: true))
    #expect(model.hasMine)
    #expect(model.results.map(\.id) == ["user.garden-collins", "user.sample"])
    model.query.clearFilters()
    #expect(model.results.count == Fixtures.myLibrary.recipes.count)
  }

  @Test func searchCoversUserRecipes() {
    let model = BrowseModel(
      recipes: Fixtures.myLibrary.recipes, query: .init(text: "mezcal negroni"))
    #expect(model.results.first?.id == "user.sample")
  }

  @Test func browseUpdatesWhenTheLibraryChanges() throws {
    let library = RecipeLibrary.inMemory()
    let model = BrowseModel(recipes: library.recipes)
    let seeded = model.items.count
    #expect(!model.hasMine)
    var recipe = Recipe.newUserRecipe()
    recipe.name = "Zzz Nightcap"
    recipe.ingredients = [RecipeIngredient(name: "Cognac", amount: .ml(50))]
    try library.save(recipe)
    model.update(recipes: library.recipes)
    #expect(model.hasMine)
    #expect(model.items.count == seeded + 1)
    model.query.text = "nightcap"
    #expect(model.results.map(\.recipe.name) == ["Zzz Nightcap"])
  }
}
