import Testing

@testable import AppFeatures

@Suite struct SpokenRecipeTests {
  @Test func transcriptInputIsCappedBeforeFallbackParsing() {
    let transcript =
      "Name: Known. "
      + String(repeating: "x", count: RecipeTranscriptLimits.inputLength)
      + ". Ingredients: 30 ml gin."
    #expect(RecipeTranscriptLimits.input(transcript).unicodeScalars.count == 4_000)
    let result = DeterministicRecipeTranscriptParser.extract(transcript)
    #expect(result.name == "Known")
    #expect(result.ingredients.isEmpty)
  }

  @Test func draftApplicationCapsGeneratedStringsAndRowCounts() {
    let longName = String(repeating: "g", count: 500)
    let longNote = String(repeating: "n", count: 900)
    let longStep = String(repeating: "s", count: 700)
    let ingredient = SpokenRecipe.Ingredient(
      name: longName, quantity: String(repeating: "1", count: 33), unit: "ml")
    let recipe = SpokenRecipe(
      name: longName, notes: longNote,
      ingredients: Array(repeating: ingredient, count: 40),
      garnishes: Array(repeating: longName, count: 40),
      steps: Array(repeating: longStep, count: 40))
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.apply(recipe)
    #expect(draft.name.count == 120)
    #expect(draft.summary.count == 600)
    #expect(draft.ingredients.count == 24)
    #expect(draft.ingredients.allSatisfy { $0.name.count == 120 && $0.unit == .none })
    #expect(draft.garnishes.count == 8)
    #expect(draft.garnishes.allSatisfy { $0.name.count == 120 })
    #expect(draft.steps.count == 24)
    #expect(draft.steps.allSatisfy { $0.text.count == 400 })
  }

  @Test func fallbackFillsAReviewableRecipeFromNarration() async {
    let spoken = await DeterministicRecipeTranscriptParser().parse(
      """
      This is called Orange Negroni. Notes: Bright and bittersweet.
      Stir 30 milliliters each of gin, Campari, and sweet vermouth with ice.
      Strain into a rocks glass over an ice cube. Garnish with an orange twist.
      """)
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.apply(spoken)
    #expect(draft.name == "Orange Negroni")
    #expect(draft.summary == "Bright and bittersweet")
    #expect(draft.technique == .stir)
    #expect(draft.glass == .rocks)
    #expect(draft.ice == .cubes)
    #expect(draft.ingredients.map(\.name) == ["gin", "Campari", "sweet vermouth"])
    #expect(draft.ingredients.map(\.quantity) == ["30", "30", "30"])
    #expect(draft.ingredients.allSatisfy { $0.unit == .measure(.ml) })
    #expect(draft.garnishes.map(\.name) == ["orange twist"])
    #expect(
      draft.steps.map(\.text) == [
        "Stir 30 milliliters each of gin, Campari, and sweet vermouth with ice",
        "Strain into a rocks glass over an ice cube",
        "Garnish with an orange twist",
      ])
    #expect(draft.canSave)
  }

  @Test func fallbackUnderstandsLabelsAndSpokenAmountsWithoutGuessingMissingDetails() {
    let spoken = DeterministicRecipeTranscriptParser.extract(
      """
      Ingredients: one and a half ounces of gin, 22.5 ml lime juice and two dashes of bitters,
      soda water. Method: Shake with ice. Serve in a coupe.
      """)
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.apply(spoken)
    #expect(draft.name.isEmpty)
    #expect(spoken.ice == nil)
    #expect(draft.technique == .shake)
    #expect(draft.glass == .cocktail)
    #expect(draft.ingredients.map(\.name) == ["gin", "lime juice", "bitters", "soda water"])
    #expect(draft.ingredients.map(\.quantity) == ["1 1/2", "22.5", "2", ""])
    #expect(
      draft.ingredients.map(\.unit) == [.measure(.oz), .measure(.ml), .measure(.dash), .none])
    #expect(draft.steps.map(\.text) == ["Shake with ice", "Serve in a coupe"])
    #expect(!draft.canSave)
  }

  @Test func unrecognizedSpeechLeavesTheDraftAlone() {
    var draft = RecipeDraft.new(id: "user.spoken")
    let initial = draft
    draft.apply(DeterministicRecipeTranscriptParser.extract("Let me think for a moment."))
    #expect(draft == initial)
  }

  @Test func mapsStructuredModelShapeIntoExistingDraftAndSaveModel() throws {
    let result = SpokenRecipe(
      name: " Garden Collins ", notes: "Dry finish", technique: "Built",
      glass: "Collins glass", ice: "crushed ice",
      ingredients: [
        .init(name: "gin", quantity: "1 1/2", unit: "ounces"),
        .init(name: "soda water", quantity: "some", unit: "bottles"),
        .init(name: " ", quantity: "2", unit: "oz"),
      ],
      garnishes: ["lemon wheel"], steps: ["Build in the glass.", ""])
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.apply(result)
    let recipe = draft.recipe()
    #expect(recipe.name == "Garden Collins")
    #expect(recipe.summary == "Dry finish")
    #expect(recipe.technique == .build)
    #expect(recipe.glass == .highball)
    #expect(recipe.ice == .crushed)
    #expect(recipe.mixIngredients.map(\.name) == ["gin", "soda water"])
    let amount = try #require(recipe.mixIngredients.first?.amount)
    #expect(amount == .measured(.init(1.5, .oz)))
    #expect(recipe.mixIngredients.last?.amount == nil)
    #expect(recipe.garnishes.map(\.name) == ["lemon wheel"])
    #expect(recipe.plainTextSteps == ["Build in the glass."])
  }

  @Test func mergeKeepsTypedSectionsAndServingSelectionsEvenWhenAtDefaults() {
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.name = "My cocktail"
    draft.summary = "My note"
    draft.ingredients[0].quantity = "45"
    draft.garnishes = [.init(name: "lime")]
    draft.steps[0].text = "Build over ice."
    let initial = draft
    let result = SpokenRecipe(
      name: "Other cocktail", notes: "Other note", technique: "stir", glass: "rocks", ice: "cubes",
      ingredients: [.init(name: "rum", quantity: "30", unit: "ml")],
      garnishes: ["lemon"], steps: ["Stir and strain."])
    draft.apply(result, keeping: [.technique, .glass, .ice])
    #expect(draft == initial)
  }

  @MainActor @Test func neverAppliesSpeechToExistingRecipeModes() {
    for draft in [
      RecipeDraft.edit(Fixtures.recipe("iba.negroni")),
      RecipeDraft.remix(of: Fixtures.recipe("iba.negroni"), id: "user.remix"),
    ] {
      var result = draft
      result.apply(SpokenRecipe(name: "From speech", notes: "From speech", ice: "cubes"))
      #expect(result == draft)
    }
  }
}
