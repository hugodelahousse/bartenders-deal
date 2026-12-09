import Testing

@testable import AppFeatures

struct BookPageStateTests {
  @Test func emptyBookStaysClosed() {
    var state = BookPageState(recipeIDs: [], start: .firstPage)
    state.open()
    state.turn(.next)

    #expect(!state.isOpen)
    #expect(state.currentID == nil)
    #expect(state.neighbor(.next) == nil)
    #expect(!state.shouldSnap(.next, progress: 1))
  }

  @Test func openAtRecipeWithFirstPageFallback() {
    let recipes = ["iba.negroni", "iba.mai-tai", "iba.mojito"]
    let state = BookPageState(recipeIDs: recipes, start: .recipe("iba.mai-tai"))

    #expect(state.isOpen)
    #expect(state.currentID == "iba.mai-tai")
    #expect(state.neighbor(.previous) == "iba.negroni")
    #expect(state.neighbor(.next) == "iba.mojito")
    #expect(BookPageState(recipeIDs: recipes, start: .recipe("unknown")).currentID == recipes[0])
  }

  @Test func turnsClampToAvailablePagesAndCheckSnapThreshold() {
    var state = BookPageState(recipeIDs: ["iba.negroni", "iba.mai-tai"])

    #expect(!state.shouldSnap(.next, progress: 1))
    state.open()
    state.turn(.previous)
    #expect(state.index == 0)
    #expect(!state.shouldSnap(.previous, progress: 1))
    #expect(!state.shouldSnap(.next, progress: 0.34))
    #expect(state.shouldSnap(.next, progress: 0.35))

    state.turn(.next)
    state.turn(.next)
    #expect(state.index == 1)
    #expect(!state.shouldSnap(.next, progress: 1))
    #expect(state.shouldSnap(.previous, progress: 0.35))

    state.turn(.previous)
    #expect(state.index == 0)
  }

  @Test func recipeUpdatesPreserveCurrentPageOrClampToLastPage() {
    var state = BookPageState(
      recipeIDs: ["iba.negroni", "iba.mai-tai", "iba.mojito"],
      start: .recipe("iba.mai-tai"))

    state.updateRecipes(["iba.negroni", "iba.mojito", "iba.mai-tai"])
    #expect(state.index == 2)
    #expect(state.currentID == "iba.mai-tai")

    state.updateRecipes(["iba.negroni", "iba.mojito"])
    #expect(state.index == 1)
    #expect(state.currentID == "iba.mojito")

    state.updateRecipes([])
    #expect(state.index == 0)
    #expect(!state.isOpen)
  }
}
