import SwiftUI
import Testing

@testable import AppFeatures

@MainActor
@Suite struct RecipeVoiceParsingTests {
  @Test func deadlineRestoresSaveBeforeAnUncooperativeParserReturns() async {
    let parsing = RecipeVoiceParsing(timeout: .milliseconds(20))
    let parser = StalledParser()
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.name = "My cocktail"
    draft.ingredients[0].name = "gin"
    let initial = draft
    let pending = parsing.start("Notes: Refilling would be wrong.", using: parser) {
      draft.applyVoice($0)
    }
    #expect(parsing.isRunning)
    await parser.waitUntilStarted()

    let waitLimit = ContinuousClock.now.advanced(by: .seconds(2))
    while parsing.isRunning, ContinuousClock.now < waitLimit {
      try? await Task.sleep(for: .milliseconds(10))
    }
    #expect(draft.canSave && !parsing.isRunning)

    parser.finish(with: result)
    await pending.value
    #expect(parser.wasCancelled)
    #expect(draft == initial)
  }

  @Test(arguments: [true, false])
  func manualBindingCancelsBeforeALateResultCanRefillFields(_ clearsName: Bool) async {
    let parsing = RecipeVoiceParsing()
    let parser = StalledParser()
    var draft = RecipeDraft.new(id: "user.spoken")
    draft.name = "My cocktail"
    draft.ingredients[0].name = "gin"
    let pending = parsing.start("Fill the recipe", using: parser) { draft.applyVoice($0) }
    await parser.waitUntilStarted()

    let manual = parsing.editing(Binding(get: { draft }, set: { draft = $0 }))
    if clearsName {
      manual.name.wrappedValue = ""
    } else {
      manual.wrappedValue.ingredients.removeAll()
    }
    let edited = draft
    #expect(!parsing.isRunning)

    parser.finish(with: result)
    await pending.value
    #expect(parser.wasCancelled)
    #expect(draft == edited)
  }

  private var result: ParsedRecipe {
    .init(
      name: "Late name", ingredients: [.init(name: "rum")], technique: .stir, glass: .rocks,
      ice: .cubes, notes: ["A late result"])
  }

  @MainActor private final class StalledParser: RecipeTranscriptParser {
    private let started = AsyncStream<Void>.makeStream()
    private var continuation: CheckedContinuation<ParsedRecipe, Never>?
    private(set) var wasCancelled = false

    func parseTranscript(_ transcript: String) async -> ParsedRecipe? {
      let recipe = await withCheckedContinuation {
        continuation = $0
        started.continuation.yield(())
      }
      wasCancelled = Task.isCancelled
      return recipe
    }

    func waitUntilStarted() async {
      for await _ in started.stream { return }
    }

    func finish(with recipe: ParsedRecipe) {
      continuation?.resume(returning: recipe)
      continuation = nil
    }
  }
}
