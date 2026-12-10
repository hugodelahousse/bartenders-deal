import Foundation
import MakeItKit
import RecipeKit
import Testing

@testable import AppFeatures

@Suite struct MakeItSessionTests {
  @Test func advancesThroughStepsInOrder() {
    var changed: Bool
    var session = MakeItSession(recipeID: "iba.negroni", stepCount: 3)
    #expect(session.currentStep == 0)
    changed = session.complete()
    #expect(changed)
    changed = session.complete(step: 1)
    #expect(changed)
    #expect(session.currentStep == 2)
    #expect(!session.isFinished)
  }

  @Test func staleStepIsIgnored() {
    var changed: Bool
    var session = MakeItSession(recipeID: "iba.negroni", stepCount: 3, completedSteps: 1)
    // A second tap on a button that was showing step 0.
    changed = session.complete(step: 0)
    #expect(!changed)
    changed = session.complete(step: 2)
    #expect(!changed)
    #expect(session.completedSteps == 1)
  }

  @Test func undoGoesBackOneStep() {
    var changed: Bool
    var session = MakeItSession(recipeID: "iba.negroni", stepCount: 3, completedSteps: 2)
    changed = session.undo(from: 2)
    #expect(changed)
    #expect(session.currentStep == 1)
    changed = session.undo(from: 2)
    #expect(!changed)  // stale
    changed = session.undo()
    #expect(changed)
    changed = session.undo()
    #expect(!changed)  // already at the first step
    #expect(session.completedSteps == 0)
  }

  @Test func completingTheLastStepFinishes() {
    var changed: Bool
    var session = MakeItSession(recipeID: "iba.negroni", stepCount: 2, completedSteps: 1)
    changed = session.apply(.complete(step: 1))
    #expect(changed)
    #expect(session.isFinished)
    #expect(session.currentStep == nil)
    changed = session.complete()
    #expect(!changed)
    #expect(session.completedSteps == 2)
  }

  @Test func clampsProgressToTheSteps() {
    #expect(MakeItSession(recipeID: "x", stepCount: 2, completedSteps: 9).completedSteps == 2)
    #expect(MakeItSession(recipeID: "x", stepCount: 2, completedSteps: -1).completedSteps == 0)
  }
}

/// Records what `MakeItCenter` asks of the Live Activity.
@MainActor
final class FakeActivityClient: MakeItActivityClient {
  enum Call: Equatable {
    case start(String, Int), update(String, Int), finish(String, Int, TimeInterval), endAll
  }

  var calls: [Call] = []
  var running: (MakeItActivityAttributes, MakeItActivityAttributes.ContentState)?

  func start(_ attributes: MakeItActivityAttributes, state: MakeItActivityAttributes.ContentState)
    async
  {
    calls.append(.start(attributes.recipeID, state.completedSteps))
    running = (attributes, state)
  }

  func update(recipeID: String, state: MakeItActivityAttributes.ContentState) async {
    calls.append(.update(recipeID, state.completedSteps))
  }

  func finish(
    recipeID: String, state: MakeItActivityAttributes.ContentState, after delay: TimeInterval
  ) async {
    calls.append(.finish(recipeID, state.completedSteps, delay))
  }

  func endAll() async {
    calls.append(.endAll)
    running = nil
  }

  func current() -> (MakeItActivityAttributes, MakeItActivityAttributes.ContentState)? { running }
}

@MainActor
@Suite struct MakeItCenterTests {
  let negroni = MakeItActivityAttributes(recipe: Fixtures.recipe("iba.negroni"))
  let mojito = MakeItActivityAttributes(recipe: Fixtures.recipe("iba.mojito"))

  @Test func startEndsAnyOtherActivityThenStartsAtStepOne() async {
    let client = FakeActivityClient()
    let center = MakeItCenter(client: client)
    center.start(negroni)
    await center.settle()
    #expect(center.session?.completedSteps == 0)
    #expect(client.calls == [.endAll, .start("iba.negroni", 0)])
  }

  @Test func stepsInTheAppUpdateTheActivity() async {
    let client = FakeActivityClient()
    let center = MakeItCenter(client: client)
    center.start(negroni)
    center.completeCurrentStep()
    center.completeCurrentStep()
    center.back()
    await center.settle()
    #expect(center.session?.completedSteps == 1)
    #expect(
      client.calls.dropFirst(2) == [
        .update("iba.negroni", 1), .update("iba.negroni", 2), .update("iba.negroni", 1),
      ])
  }

  @Test func lastStepEndsTheActivityWithCheers() async {
    let client = FakeActivityClient()
    let center = MakeItCenter(client: client)
    center.start(negroni)
    for _ in negroni.steps { center.completeCurrentStep() }
    await center.settle()
    let count = negroni.steps.count
    #expect(center.session?.isFinished == true)
    #expect(client.calls.last == .finish("iba.negroni", count, MakeItCenter.cheersDuration))
    // Finished: further taps do nothing.
    center.back()
    center.completeCurrentStep()
    await center.settle()
    #expect(client.calls.last == .finish("iba.negroni", count, MakeItCenter.cheersDuration))
  }

  @Test func endStopsTheActivity() async {
    let client = FakeActivityClient()
    let center = MakeItCenter(client: client)
    center.start(negroni)
    center.end()
    await center.settle()
    #expect(center.session == nil)
    #expect(client.calls.last == .endAll)
  }

  @Test func newDrinkReplacesThePreviousOne() async {
    let client = FakeActivityClient()
    let center = MakeItCenter(client: client)
    center.start(negroni)
    center.completeCurrentStep()
    center.start(mojito)
    await center.settle()
    #expect(center.session?.recipeID == "iba.mojito")
    #expect(center.session?.completedSteps == 0)
    #expect(client.calls.suffix(2) == [.endAll, .start("iba.mojito", 0)])
    // A late tap on the Negroni's Lock Screen button changes nothing.
    center.perform(.complete(step: 1), recipeID: "iba.negroni")
    #expect(center.session?.recipeID == "iba.mojito")
    #expect(center.session?.completedSteps == 0)
  }

  @Test func reopeningTheSameDrinkKeepsProgress() async {
    let center = MakeItCenter(client: FakeActivityClient())
    center.start(negroni)
    center.completeCurrentStep()
    center.start(negroni)
    #expect(center.session?.completedSteps == 1)
  }

  @Test func changingServingsKeepsProgressAndRestartsTheActivity() async {
    let client = FakeActivityClient()
    let center = MakeItCenter(client: client)
    center.start(negroni)
    center.completeCurrentStep()
    let double = MakeItActivityAttributes(
      recipe: Fixtures.recipe("iba.negroni"), servings: 2, volumeUnit: .oz)
    center.change(double)
    await center.settle()
    #expect(center.session?.completedSteps == 1)
    #expect(center.attributes == double)
    #expect(client.calls.suffix(2) == [.endAll, .start("iba.negroni", 1)])
    // The same attributes again: nothing to do.
    center.change(double)
    await center.settle()
    #expect(client.calls.suffix(2) == [.endAll, .start("iba.negroni", 1)])
  }

  @Test func reopeningAtOtherServingsKeepsProgress() async {
    let center = MakeItCenter(client: FakeActivityClient())
    center.start(negroni)
    center.completeCurrentStep()
    center.start(.init(recipe: Fixtures.recipe("iba.negroni"), servings: 2))
    #expect(center.session?.completedSteps == 1)
  }

  @Test func previewIgnoresStart() {
    let center = MakeItCenter.preview(negroni, completedSteps: 4)
    center.start(negroni)
    #expect(center.session?.isFinished == true)
  }
}

@MainActor
@Suite struct MakeItIntentTests {
  let negroni = MakeItActivityAttributes(recipe: Fixtures.recipe("iba.negroni"))

  @Test func doneButtonCompletesTheStepItShowed() async {
    let client = FakeActivityClient()
    let center = MakeItCenter(client: client)
    center.start(negroni)
    await CompleteMakeItStepIntent.handle(recipeID: "iba.negroni", step: 0, in: center)
    #expect(center.session?.completedSteps == 1)
    #expect(client.calls.last == .update("iba.negroni", 1))
    // Double tap: the second intent still carries step 0.
    await CompleteMakeItStepIntent.handle(recipeID: "iba.negroni", step: 0, in: center)
    #expect(center.session?.completedSteps == 1)
  }

  @Test func backButtonUnchecksThePreviousStep() async {
    let center = MakeItCenter(client: FakeActivityClient())
    center.start(negroni)
    center.completeCurrentStep()
    await PreviousMakeItStepIntent.handle(recipeID: "iba.negroni", step: 1, in: center)
    #expect(center.session?.completedSteps == 0)
  }

  /// The app was relaunched in the background to run the intent: the session comes back from
  /// the running activity.
  @Test func intentRestoresTheSessionFromTheRunningActivity() async {
    let client = FakeActivityClient()
    client.running = (negroni, .init(completedSteps: 2))
    let center = MakeItCenter(client: client)
    await CompleteMakeItStepIntent.handle(recipeID: "iba.negroni", step: 2, in: center)
    #expect(center.session?.completedSteps == 3)
    #expect(center.attributes == negroni)
    #expect(client.calls == [.update("iba.negroni", 3)])
  }

  @Test func intentWithNoActivityDoesNothing() async {
    let client = FakeActivityClient()
    let center = MakeItCenter(client: client)
    await CompleteMakeItStepIntent.handle(recipeID: "iba.negroni", step: 0, in: center)
    #expect(center.session == nil)
    #expect(client.calls.isEmpty)
  }
}

@Suite struct MakeItIntentAuthenticationTests {
  /// Lock Screen buttons must work without Face ID or the passcode.
  @Test func liveActivityButtonsRunWhileLocked() {
    #expect(CompleteMakeItStepIntent.authenticationPolicy == .alwaysAllowed)
    #expect(PreviousMakeItStepIntent.authenticationPolicy == .alwaysAllowed)
  }
}

@MainActor
@Suite struct MakeItRecipeTests {
  @Test func activityAttributesFitAndCarryNoMarkup() throws {
    for recipe in Fixtures.library.recipes {
      let attributes = MakeItActivityAttributes(recipe: recipe, servings: 8, volumeUnit: .oz)
      #expect(attributes.steps.count == recipe.steps.count)
      #expect(!attributes.steps.contains { $0.plain.contains("{") || $0.plain.contains("}") })
      // ActivityKit caps attributes + content state at 4 KB.
      let size = try JSONEncoder().encode(attributes).count
      #expect(size < 3000, "\(recipe.id) is \(size) bytes")
    }
  }

  /// The Lock Screen reads like the app: quantities inline, scaled and converted.
  @Test func activityStepsCarryTheirQuantitiesInline() {
    let negroni = Fixtures.recipe("iba.negroni")
    let steps = MakeItActivityAttributes(recipe: negroni).steps
    #expect(steps[1].plain == "Pour in the 30 ml gin, 30 ml Campari and 30 ml vermouth.")
    #expect(steps[1].pour == .init(quantity: "30", unit: "ml", times: 3))
    #expect(steps[0].pour == nil)
    let doubled = MakeItActivityAttributes(recipe: negroni, servings: 2, volumeUnit: .oz).steps
    #expect(doubled[1].plain == "Pour in the 2 oz gin, 2 oz Campari and 2 oz vermouth.")
    #expect(doubled[1].pour == .init(quantity: "2", unit: "oz", times: 3))
  }

  /// Past three pours the app lists them, so the Lock Screen keeps the sentence short.
  @Test func longPourStepsDropInlineQuantities() {
    let zombie = MakeItActivityAttributes(recipe: Fixtures.recipe("iba.zombie")).steps[0]
    #expect(!zombie.runs.contains { $0.quantity != nil })
    #expect(zombie.pour == nil)
  }

  @Test func pourSummaries() {
    #expect(MakeItActivityStep.pour([]) == nil)
    #expect(MakeItActivityStep.pour([("45", "ml")]) == .init(quantity: "45", unit: "ml"))
    #expect(MakeItActivityStep.pour([("45", "ml"), ("15", "ml")]) == nil)
  }

  @Test func activityStepsRoundTrip() throws {
    let attributes = MakeItActivityAttributes(recipe: Fixtures.recipe("iba.mojito"))
    let data = try JSONEncoder().encode(attributes)
    #expect(try JSONDecoder().decode(MakeItActivityAttributes.self, from: data) == attributes)
  }

  @Test func everythingMeansEveryMeasuredIngredient() {
    let alexander = Fixtures.recipe("iba.alexander")
    #expect(
      StepIngredients.indices(in: alexander.steps[0], of: alexander) == [0, 1, 2])
  }

  @Test func sharedWordsDontMatch() {
    // "juice" is in both juices: only the gin and honey syrup are named here.
    let beesKnees = Fixtures.recipe("iba.bees-knees")
    let names = { (step: String) in
      StepIngredients.indices(in: step, of: beesKnees).map { beesKnees.ingredients[$0].name }
    }
    #expect(names("Add the gin and ice and shake hard.") == ["Dry gin"])
    #expect(names("Stir the honey syrup into the citrus juices.") == ["Honey syrup"])
  }

  @Test func taggedStepsUseTheirTags() {
    let negroni = Fixtures.recipe("iba.negroni")
    #expect(
      StepIngredients.indices(in: "Stir {0:it} with {2:the red one}", of: negroni) == [0, 2])
    // Every seed step is tagged now: the Negroni's pour step names all three.
    #expect(StepIngredients.indices(in: negroni.steps[1], of: negroni) == [0, 1, 2])
    // Garnish tags (no amount) are left out.
    #expect(StepIngredients.indices(in: "Garnish with {3:orange}", of: negroni) == [])
  }

  /// User recipes (#49) go through the same path: their own ID, plain steps, their quantities.
  @Test func userRecipesCanBeMade() async throws {
    let mezcal = try #require(Fixtures.myLibrary.recipe(id: "user.sample"))
    let attributes = MakeItActivityAttributes(recipe: mezcal)
    #expect(attributes.recipeID == "user.sample")
    #expect(!attributes.steps.contains { $0.plain.contains("{") || $0.plain.contains("}") })
    // Remixes keep plain-text steps, so ingredients are matched by name: the step still says
    // "gin", which isn't in this recipe, so only what it names gets a quantity, on its own line.
    #expect(attributes.steps[1].plain.hasSuffix("\n30 ml Campari · 30 ml Sweet vermouth"))
    let client = FakeActivityClient()
    let center = MakeItCenter(client: client)
    center.start(attributes)
    await CompleteMakeItStepIntent.handle(recipeID: "user.sample", step: 0, in: center)
    #expect(center.session?.completedSteps == 1)
    #expect(client.calls.last == .update("user.sample", 1))
  }

  @Test func glyphFollowsTheGlass() {
    #expect(DrinkGlyph(recipe: Fixtures.recipe("iba.negroni")).vessel == .tumbler)
    #expect(DrinkGlyph(recipe: Fixtures.recipe("iba.mojito")).vessel == .tall)
    #expect(DrinkGlyph(recipe: Fixtures.recipe("iba.mai-tai")).vessel == .tumbler)
  }

  @Test func liveActivityTokensMatchThePalette() {
    #expect(MakeItStyle.ink == Palette.ink.hex)
    #expect(MakeItStyle.text == Palette.text.hex)
    #expect(MakeItStyle.tungsten == Palette.tungsten.hex)
    #expect(MakeItStyle.ember == Palette.ember.hex)
    #expect(MakeItStyle.char == Palette.char.hex)
  }
}
