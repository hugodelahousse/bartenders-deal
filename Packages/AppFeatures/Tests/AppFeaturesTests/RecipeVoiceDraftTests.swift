import Testing

@testable import AppFeatures

@MainActor @Suite struct RecipeVoiceDraftTests {
  @Test func transcriptInputIsCappedBeforeFallbackParsing() {
    let transcript = "Name: Known. " + String(repeating: "x", count: 4_000) + ". 30 ml gin."
    #expect(RecipeVoiceDraft.inputs(transcript).recipe.unicodeScalars.count <= 4_000)
    let result = RecipeDraftParser.heuristicOnly().parseTranscriptWithoutModel(transcript)
    #expect(result.name == "Known")
    #expect(result.ingredients.isEmpty)
  }

  @Test func draftApplicationCapsGeneratedStringsAndRowCounts() {
    let longName = String(repeating: "g", count: 500)
    let longNote = String(repeating: "n", count: 900)
    let longStep = String(repeating: "s", count: 700)
    let ingredient = ParsedIngredient(name: longName)
    let recipe = ParsedRecipe(
      name: longName, ingredients: Array(repeating: ingredient, count: 40),
      garnishes: Array(repeating: ingredient, count: 40),
      steps: Array(repeating: longStep, count: 40), technique: .stir, glass: .rocks,
      ice: .cubes, notes: [longNote])
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.applyVoice(recipe)
    #expect(draft.name.count == 120)
    #expect(draft.summary.count == 600)
    #expect(draft.ingredients.count == 24)
    #expect(draft.ingredients.allSatisfy { $0.name.count == 120 })
    #expect(draft.garnishes.count == 8)
    #expect(draft.garnishes.allSatisfy { $0.name.count == 120 })
    #expect(draft.steps.count == 24)
    #expect(draft.steps.allSatisfy { $0.text.count == 400 })
  }

  @Test func sharedFallbackFillsAReviewableRecipeFromNarration() async throws {
    let parsed = try #require(
      await RecipeDraftParser.heuristicOnly().parseTranscript(EditorRoute.sampleTranscript))
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.applyVoice(parsed)
    #expect(draft.name == "Orange Negroni")
    #expect(draft.summary == "Bright and bittersweet")
    #expect(draft.technique == .stir)
    #expect(draft.glass == .rocks)
    #expect(draft.ice == .cubes)
    #expect(draft.ingredients.map(\.quantity) == ["30", "30", "30"])
    #expect(draft.ingredients.allSatisfy { $0.unit == .measure(.ml) })
    #expect(draft.garnishes.map { $0.name.lowercased() } == ["orange twist"])
    #expect(draft.steps.contains { $0.text.hasPrefix("Strain") })
    #expect(draft.canSave)
    #expect(draft.sourceText == nil && draft.pendingNote == nil)
  }

  @Test func fallbackHandlesSpokenAmountsAndDoesNotSaveLeftoverTranscript() {
    let parsed = RecipeDraftParser.heuristicOnly(volumeUnit: .oz).parseTranscriptWithoutModel(
      "One and a half ounces of gin, two dashes of bitters. Shake with ice. Serve in a coupe.")
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.applyVoice(parsed)
    #expect(draft.technique == .shake)
    #expect(draft.glass == .cocktail)
    #expect(draft.ingredients.first?.unit == .measure(.oz))
    #expect(draft.ingredients.last?.unit == .measure(.dash))
    #expect(draft.summary.isEmpty && draft.pendingNote == nil)
  }

  @Test func unrecognizedSpeechLeavesTheDraftAlone() {
    var draft = RecipeDraft.new(id: "user.spoken")
    let initial = draft
    draft.applyVoice(
      RecipeDraftParser.heuristicOnly().parseTranscriptWithoutModel("Let me think for a moment."))
    #expect(draft == initial)
  }

  @Test func mapsStructuredParserOutputIntoExistingDraftAndSaveModel() {
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.applyVoice(result)
    let recipe = draft.recipe()
    #expect(recipe.name == "Garden Collins")
    #expect(recipe.summary == "Dry finish")
    #expect(recipe.technique == .build)
    #expect(recipe.glass == .highball)
    #expect(recipe.ice == .crushed)
    #expect(recipe.mixIngredients.map(\.name) == ["gin", "soda water"])
    #expect(recipe.mixIngredients.first?.amount == .measured(.init(1.5, .oz)))
    #expect(recipe.mixIngredients.last?.amount == nil)
    #expect(recipe.garnishes.map(\.name) == ["lemon wheel"])
    #expect(recipe.plainTextSteps == ["Build in the glass."])
    #expect(draft.sourceText == nil && draft.pendingNote == nil)
  }

  @Test func mergeKeepsTypedSectionsAndServingSelectionsEvenWhenAtDefaults() {
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.name = "My cocktail"
    draft.summary = "My note"
    draft.ingredients[0].quantity = "45"
    draft.garnishes = [.init(name: "lime")]
    draft.steps[0].text = "Build over ice."
    let initial = draft
    draft.applyVoice(result, keeping: [.technique, .glass, .ice])
    #expect(draft == initial)
  }

  @Test func neverAppliesSpeechToExistingRecipeModes() {
    for draft in [
      RecipeDraft.edit(Fixtures.recipe("iba.negroni")),
      RecipeDraft.remix(of: Fixtures.recipe("iba.negroni"), id: "user.remix"),
    ] {
      var edited = draft
      edited.applyVoice(result)
      #expect(edited == draft)
    }
  }

  private var result: ParsedRecipe {
    .init(
      name: "Garden Collins",
      ingredients: [
        .init(name: "gin", amount: .measured(.init(1.5, .oz))), .init(name: "soda water"),
      ],
      garnishes: [.init(name: "lemon wheel")], steps: ["Build in the glass."],
      technique: .build, glass: .highball, ice: .crushed, notes: ["Dry finish"],
      sourceText: "Never attach the raw transcript")
  }
}
