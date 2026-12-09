import Testing

@testable import AppFeatures

@MainActor
struct BookPageTextTests {
  @Test func onlyTaggedWordsGlow() {
    var recipe = Fixtures.recipe("iba.negroni")
    recipe.steps = ["Stir the {0:gin}, {1:Campari} and {2:vermouth}; not {99:ice}."]

    #expect(
      BookPageText(recipe).steps == [
        [
          .init(text: "Stir the ", glows: false),
          .init(text: "gin", glows: true),
          .init(text: ", ", glows: false),
          .init(text: "Campari", glows: true),
          .init(text: " and ", glows: false),
          .init(text: "vermouth", glows: true),
          .init(text: "; not ice.", glows: false),
        ]
      ])
  }

  @Test func ingredientLineFormatsMeasuredApproximateAndUnmeasuredAmounts() {
    let recipe = Fixtures.recipe("iba.mojito")
    let text = BookPageText(recipe)

    #expect(
      text.ingredients == [
        "45 ml White Cuban rum", "20 ml Fresh lime juice", "6 sprigs Fresh mint",
        "2 tsp White cane sugar", "Top up Soda water", "Mint sprig", "Lime slice",
      ])
    #expect(text.steps.map { $0.map(\.text).joined() } == recipe.plainTextSteps)
  }
}
