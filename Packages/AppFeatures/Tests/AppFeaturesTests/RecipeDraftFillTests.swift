import Testing

@testable import AppFeatures

/// The editor's "describe it": free text read into the empty parts of a new recipe.
@MainActor @Suite struct RecipeDraftFillTests {
  @Test func capsGeneratedStringsAndRowCounts() {
    let longName = String(repeating: "g", count: 500)
    let longNote = String(repeating: "n", count: 900)
    let longStep = String(repeating: "s", count: 700)
    let ingredient = ParsedIngredient(name: longName)
    let recipe = ParsedRecipe(
      name: longName, ingredients: Array(repeating: ingredient, count: 40),
      garnishes: Array(repeating: ingredient, count: 40),
      steps: Array(repeating: longStep, count: 40), technique: .stir, glass: .rocks,
      ice: .cubes, notes: [longNote])
    var draft = RecipeDraft.new(id: "user.x")
    draft.fill(fromText: recipe)
    #expect(draft.name.count == 120)
    #expect(draft.pendingNote?.count == 600)
    #expect(draft.ingredients.count == 24)
    #expect(draft.ingredients.allSatisfy { $0.name.count == 120 })
    #expect(draft.garnishes.count == 8)
    #expect(draft.steps.count == 24)
    #expect(draft.steps.allSatisfy { $0.text.count == 400 })
  }

  @Test func fillsABlankRecipe() {
    var draft = RecipeDraft.new(id: "user.x")
    let kept = draft.fill(fromText: result)
    #expect(kept.isEmpty && draft.notice == nil)
    let recipe = draft.recipe()
    #expect(recipe.name == "Garden Collins")
    #expect(recipe.technique == .build)
    #expect(recipe.glass == .highball)
    #expect(recipe.ice == .crushed)
    #expect(recipe.mixIngredients.map(\.name) == ["gin", "soda water"])
    #expect(recipe.mixIngredients.first?.amount == .measured(.init(1.5, .oz)))
    #expect(recipe.garnishes.map(\.name) == ["lemon wheel"])
    #expect(recipe.plainTextSteps == ["Build in the glass."])
    #expect(draft.pendingNote == "Dry finish")
    #expect(draft.summary.isEmpty)
  }

  @Test func fillsTheFreeformSampleWithTheHeuristicReader() {
    var draft = RecipeDraft.new(id: "user.x")
    draft.fill(fromText: RecipeDraftParser.heuristicOnly().parseWithoutModel(FreeformRoute.sample))
    #expect(draft.name == "Manhattan")
    #expect(draft.technique == .stir)
    #expect(draft.ingredients.count == 4)
    #expect(draft.pendingNote?.contains("bourbon") == true)
    #expect(draft.canSave)
  }

  /// Hugo's ask on #146: what you filled in by hand is never silently overwritten.
  @Test func keepsWhatWasFilledInByHandAndSaysSo() {
    var draft = RecipeDraft.new(id: "user.x")
    draft.name = "My cocktail"
    draft.summary = "My description"
    draft.ingredients[0].quantity = "45"
    draft.garnishes = [.init(name: "lime")]
    draft.steps[0].text = "Build over ice."
    draft.glass = .rocks
    let before = draft
    let kept = draft.fill(fromText: result, keeping: [.glass, .ice])
    #expect(kept == [.name, .ingredients, .garnish, .steps, .glass, .ice])
    #expect(draft.name == before.name)
    #expect(draft.summary == before.summary)
    #expect(draft.ingredients == before.ingredients)
    #expect(draft.garnishes == before.garnishes)
    #expect(draft.steps == before.steps)
    #expect(draft.glass == .rocks)
    #expect(draft.ice == before.ice)
    // The method was still the default and not picked: the text fills it.
    #expect(draft.technique == .build)
    #expect(
      draft.notice
        == "Kept what you'd already filled in: name, glass, ice, ingredients, garnish, steps. "
        + "The rest is from your text.")
  }

  @Test func theSameValueIsNotReportedAsKept() {
    var draft = RecipeDraft.new(id: "user.x")
    draft.name = "garden collins"
    draft.glass = .highball
    #expect(draft.fill(fromText: result, keeping: [.glass]).isEmpty)
  }

  @Test func unrecognizedTextLeavesTheDraftAlone() {
    var draft = RecipeDraft.new(id: "user.x")
    let initial = draft
    draft.fill(fromText: RecipeDraftParser.heuristicOnly().parseWithoutModel("Let me think."))
    #expect(draft.ingredients == initial.ingredients)
    #expect(draft.name.isEmpty)
  }

  @Test func neverFillsExistingRecipes() {
    for draft in [
      RecipeDraft.edit(Fixtures.recipe("iba.negroni")),
      RecipeDraft.remix(of: Fixtures.recipe("iba.negroni"), id: "user.remix"),
    ] {
      var edited = draft
      edited.fill(fromText: result)
      #expect(edited == draft)
    }
  }

  @Test func readingTextWithoutIngredientsThrows() async {
    await #expect(throws: RecipeDraftParser.ParseError.nothingFound) {
      try await RecipeDraftParser.heuristicOnly().readForEditor("Let me think.")
    }
  }

  @Test func readingWithoutAppleIntelligenceFallsBackToThePlainReader() async throws {
    let parsed = try await RecipeDraftParser.heuristicOnly(unavailableReason: "No model.")
      .readForEditor(FreeformRoute.sample)
    #expect(parsed.ingredients.count == 4)
  }

  private var result: ParsedRecipe {
    .init(
      name: "Garden Collins",
      ingredients: [
        .init(name: "gin", amount: .measured(.init(1.5, .oz))), .init(name: "soda water"),
      ],
      garnishes: [.init(name: "lemon wheel")], steps: ["Build in the glass."],
      technique: .build, glass: .highball, ice: .crushed, notes: ["Dry finish"])
  }
}
