import CocktailPlates
import Foundation
import MakeItKit
import RecipeKit
import SwiftUI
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
    #expect(names("Add the gin and ice and shake hard.") == ["London dry gin"])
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

  /// The glyph takes the plate's drink color; opaque vessels show their own.
  @Test func glyphColorFollowsThePlate() {
    #expect(DrinkGlyph(recipe: Fixtures.recipe("iba.negroni")).color == 0x982425)
    #expect(DrinkGlyph(recipe: Fixtures.recipe("iba.moscow-mule")).color == 0xC8642C)
  }

  @Test func liveActivityTokensMatchThePalette() {
    #expect(MakeItStyle.ink == Palette.ink.hex)
    #expect(MakeItStyle.text == Palette.text.hex)
    #expect(MakeItStyle.tungsten == Palette.tungsten.hex)
    #expect(MakeItStyle.ember == Palette.ember.hex)
    #expect(MakeItStyle.char == Palette.char.hex)
  }
}

@MainActor
@Suite struct MakeItSceneTests {
  @Test(arguments: PlateArtStyle.allCases)
  func aHandwrittenHighballPlaysFromTheSavedRecipe(style: PlateArtStyle) throws {
    let library = RecipeLibrary.inMemory()
    let saved = try library.save(Fixtures.wholeShebang)
    let recipe = try #require(library.recipe(id: saved.id))
    #expect(recipe.isUserRecipe && !recipe.steps.joined().contains("{"))
    let steps = recipe.steps.indices.map { DrinkStep(recipe, index: $0, style: style) }
    for (i, step) in steps.enumerated() {
      #expect(step.hasAction, "\(recipe.steps[i])")
    }
    #expect(steps[0].warm && steps[1].stir && steps[2].blend)
    #expect(steps[0].pours.isEmpty && steps[1].pours.map(\.name) == ["Black tea", "Honey"])
    #expect(steps[3].mixingChip != nil && steps[5].mixingChip != nil && steps[10].mixingChip != nil)
    #expect(!steps[8].sealShaker && !steps[9].sealShaker && steps[10].sealShaker)
    #expect(steps[3].dropIce && steps[3].mixingGlass)
    #expect(steps[4].loadShaker && !steps[4].transfer && steps[4].pours.first?.transfer == true)
    #expect(steps[5].empty && !steps[5].ice)
    #expect(steps[6].rim && !steps[6].ice && steps[6].pours.isEmpty)
    #expect(steps[7].muddle && steps[7].loadShaker)
    #expect(steps[8].pours.map(\.name) == ["Aged rum", "Fresh lime juice"])
    #expect(steps[9].pours.first?.bittersDash == true && steps[9].pours.first?.dashes == 2)
    #expect(steps[10].shake && steps[10].addMixingIce)
    #expect(steps[11].transfer && steps[11].dropIce && !steps[11].pressedMint)
    #expect(steps[12].pours.first?.bottle != nil && steps[12].stir)
    #expect(steps[13].pours.first?.name == "Grenadine" && steps[13].endFill == 1)
    #expect(steps[14].iceMound == .addingPebbles)
    #expect(steps[15].spoonFoam && steps[16].foamBitters && steps[16].pours.isEmpty)
    #expect(
      steps[17].finishedDots && steps[17].garnish && steps[17].straws && steps[17].sidePour != nil)
    let request = RecipePlates.request(
      RecipePlates.spec(recipe), slot: .centered, style: style, size: MakeItScene.plateSize,
      scale: 1)
    let art = try #require(DrinkPreparation(request))
    #expect(art.style == style)
    #expect((art.back != nil) == (style == .engraved))
    #expect(art.halfRim && art.foamCap != nil && art.garnish != nil)
    #expect(art.foamDots.count == 3 && art.foamDots.allSatisfy { $0.midY < art.rim.y })
  }

  @Test func untaggedPiscoRemixKeepsTheDropper() throws {
    let draft = RecipeDraft.remix(of: Fixtures.recipe("iba.pisco-sour"))
    let recipe = draft.recipe()
    let finish = DrinkStep(recipe, index: 3)
    #expect(finish.foamBitters && finish.pours.isEmpty && !finish.garnish)
  }

  @Test(arguments: PlateArtStyle.allCases)
  func shakerClearsTheBackOfTheCoupeThroughoutTheStrain(style: PlateArtStyle) throws {
    let recipe = Fixtures.recipe("common.gimlet")
    let step = DrinkStep(recipe, index: 2, style: style)
    let pour = try #require(step.pours.first)
    let size = MakeItScene.plateSize
    let request = RecipePlates.request(
      RecipePlates.spec(recipe), slot: .centered, style: style, size: size, scale: 1)
    let art = try #require(DrinkPreparation(request))
    let frame = DrinkFrame(
      step: step, art: art, time: 0, timing: false, size: size, scale: 0.76, offset: 27)
    let back = frame.rect.minY + frame.rect.height * art.backRimY
    for tick in 0...100 {
      let motion = PourMotion(progress: Double(tick) / 100)
      let pose = try #require(motion.vessel(pour, shaker: true, backRim: back))
      let angle = CGAffineTransform(rotationAngle: pose.degrees * .pi / 180)
      for part in [style.tools.tin, style.tools.strainer] {
        let bounds = part.frame.offsetBy(dx: -pose.pivot.x, dy: -pose.pivot.y).applying(angle)
        #expect(pose.y + bounds.maxY * pose.scale <= back - 10)
      }
    }
  }

  @Test(arguments: PlateArtStyle.allCases)
  func mixersAndBittersUseTheirOwnBottles(style: PlateArtStyle) throws {
    let mojito = Fixtures.recipe("iba.mojito")
    #expect(DrinkStep(mojito, index: 0, style: style).pressedMint)
    #expect(DrinkStep(mojito, index: 1, style: style).iceAfterPour)
    let splash = try #require(DrinkStep(mojito, index: 1, style: style).pours.first)
    let topUp = DrinkStep(mojito, index: 2, style: style)
    #expect(splash.bottle?.image != nil && splash.dashes == 0)
    #expect(topUp.pours.first?.bottle == nil)
    #expect(topUp.pours.last?.bottle?.image != nil)
    for (id, index, count) in [
      ("iba.old-fashioned", 0, 3), ("iba.manhattan", 0, 1), ("iba.sazerac", 1, 2),
      ("iba.trinidad-sour", 0, 0),
    ] {
      let step = DrinkStep(Fixtures.recipe(id), index: index, style: style)
      let bitters = try #require(step.pours.first { $0.name.lowercased().contains("bitters") })
      #expect(bitters.bottle?.image != nil && bitters.dashes == count, "\(id)")
      #expect(bitters.bittersDash == (count > 0), "\(id)")
    }
  }

  @Test func theSameMixerKeepsSeparatePrintsForEachStyle() throws {
    let recipe = Fixtures.recipe("iba.mojito")
    func soda(_ style: PlateArtStyle) throws -> CGImage {
      let pour = DrinkStep(recipe, index: 2, style: style).pours.last
      return try #require(pour?.bottle?.image)
    }
    let riso = try soda(.riso)
    let engraved = try soda(.engraved)
    #expect(riso !== engraved)
    let replay = try soda(.engraved)
    #expect(replay === engraved)
  }

  @Test(arguments: PlateArtStyle.allCases)
  func foamGetsThreeDistinctMarksWithoutAnotherPour(style: PlateArtStyle) throws {
    let recipe = Fixtures.recipe("iba.pisco-sour")
    let last = DrinkStep(recipe, index: 3, style: style)
    #expect(last.hasAction && last.foamBitters && last.pours.isEmpty)
    #expect(last.startFill == last.endFill && last.endFill == 1)
    #expect(!DrinkStep(recipe, index: 2, style: style).foamBitters)
    let size = MakeItScene.plateSize
    let request = RecipePlates.request(
      RecipePlates.spec(recipe), slot: .centered, style: style, size: size, scale: 1)
    let art = try #require(DrinkPreparation(request))
    let surface = art.surface(at: 1, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    let marks = art.foamDots
    try #require(marks.count == 3)
    #expect(marks.allSatisfy { surface.contains($0) })
    #expect(marks[0].maxX < marks[1].minX && marks[1].maxX < marks[2].minX)
  }

  @Test(arguments: PlateArtStyle.allCases)
  func rimStartsBareAndIceWaitsForTheGlassToTurnUpright(style: PlateArtStyle) throws {
    for id in [
      "iba.margarita", "iba.grand-margarita", "common.michelada", "common.salty-dog",
      "iba.brandy-crusta",
    ] {
      let recipe = Fixtures.recipe(id)
      let step = DrinkStep(recipe, index: 0, style: style)
      #expect(step.rim && step.sugarRim == (id == "iba.brandy-crusta"))
      let request = RecipePlates.request(
        RecipePlates.spec(recipe), slot: .centered, style: style, size: MakeItScene.plateSize,
        scale: 1)
      let art = try #require(DrinkPreparation(request))
      let bare = try #require(art.bareGlass)
      #expect(UIImage(cgImage: bare).pngData() != UIImage(cgImage: art.glass).pngData())
      #expect(art.halfRim == (id == "iba.margarita"))
      if id == "iba.grand-margarita" {
        #expect(step.dropIce && step.iceStart >= DrinkStep.rimDuration)
        #expect(step.duration >= step.iceStart + 1)
      }
    }
  }

  @Test(arguments: PlateArtStyle.allCases)
  func toppingUpKeepsTheOriginalIceInPlace(style: PlateArtStyle) throws {
    for id in ["iba.chartreuse-swizzle", "iba.dons-special-daiquiri", "iba.three-dots-and-a-dash"] {
      let recipe = Fixtures.recipe(id)
      let top = DrinkStep(recipe, index: 2, style: style)
      #expect(DrinkStep(recipe, index: 1, style: style).iceMound == .reserved)
      #expect(top.ice && top.toppingIce && !top.dropIce && top.hasAction)
      #expect(top.iceMound == (id == "iba.chartreuse-swizzle" ? .addingPebbles : .addingCrushed))
      #expect(DrinkStep(recipe, index: 3, style: style).iceMound == .settled)
      let request = RecipePlates.request(
        RecipePlates.spec(recipe), slot: .centered, style: style, size: MakeItScene.plateSize,
        scale: 1)
      let art = try #require(DrinkPreparation(request))
      #expect(!art.iceChips.isEmpty)
      for chip in art.iceChips {
        #expect(chip.rounded == (recipe.ice == .pebble))
        #expect(abs(chip.center.x) + chip.radius <= 0.5)
      }
    }
  }

  @Test func bittersStrikeAndReboundOncePerDash() throws {
    let step = DrinkStep(Fixtures.recipe("iba.old-fashioned"), index: 0)
    let bitters = try #require(step.pours.first)
    #expect(bitters.bittersDash && bitters.dashes == 3)
    #expect(step.pours.last?.bittersDash == false)
    let start = PourMotion(progress: 0)
    for i in 0..<bitters.dashes {
      let beat = start.release(i, bitters)
      if i > 0 {
        let gap = (beat - start.release(i - 1, bitters)) * step.pourDuration
        #expect((0.30...0.35).contains(gap))
      }
      let hit = PourMotion(progress: beat)
      let pose = try #require(hit.vessel(bitters, shaker: false, backRim: 75))
      #expect(pose.degrees == 170 && hit.lift == 0)
      for time in [beat - 0.07, beat + 0.13] {
        let up = PourMotion(progress: time)
        let raised = try #require(up.vessel(bitters, shaker: false, backRim: 75))
        #expect(raised.degrees == 160 && pose.y - raised.y >= 24)
        #expect(raised.y + PourMotion.dasherHeadroom - 75 >= 114)
      }
      #expect(hit.landed(bitters) == Double(i) / 3)
      let settled = PourMotion(progress: beat + hit.flight(bitters) + 0.04)
      #expect(settled.landed(bitters) == Double(i + 1) / 3)
    }
  }

  @Test(arguments: PlateArtStyle.allCases)
  func partialFillFollowsTheGlassProfileAndRimAngle(style: PlateArtStyle) throws {
    let size = MakeItScene.plateSize
    for id in ["iba.mojito", "common.gimlet"] {
      let recipe = Fixtures.recipe(id)
      let request = RecipePlates.request(
        RecipePlates.spec(recipe), slot: .centered, style: style, size: size, scale: 1)
      let art = try #require(DrinkPreparation(request))
      let rect = CGRect(origin: .zero, size: size)
      let low = art.surface(at: 0.2, in: rect)
      let high = art.surface(at: 0.8, in: rect)
      #expect(low.midY > high.midY && low.midX == high.midX)
      #expect(abs(low.height / low.width - 0.16) < 0.001)
      #expect(abs(high.height / high.width - 0.16) < 0.001)
      if id == "iba.mojito" {
        #expect(low.width > 0.95 * high.width)
      } else {
        #expect(low.width < 0.8 * high.width)
      }
    }
  }

  @Test func jiggerPoursFromTheLowEdgeAndLiftsAwayEmpty() {
    for tick in 0...100 {
      let motion = PourMotion(progress: Double(tick) / 100)
      let lip = motion.lowPoint
      let rotation = CGAffineTransform(rotationAngle: motion.angle)
      let rim = (0..<360).map { degree in
        let angle = Double(degree) * .pi / 180
        return CGPoint(x: 19 * cos(angle), y: 19 * 0.145 * sin(angle)).applying(rotation)
      }
      #expect(rim.allSatisfy { $0.y <= lip.y + 0.001 })
      #expect(rim.contains { hypot($0.x - lip.x, $0.y - lip.y) < 0.2 })
      if motion.flow > 0 {
        #expect(motion.depth > 0 && motion.lift == 0 && motion.angle > 0)
      }
      if motion.tail > 0 { #expect(motion.depth == 0 && motion.flow == 0) }
    }
  }

  @Test(arguments: PlateArtStyle.allCases)
  func streamEntersTheTinWithoutRipplesOnTheRim(style: PlateArtStyle) throws {
    let recipe = Fixtures.recipe("common.gimlet")
    let step = DrinkStep(recipe, index: 0, style: style)
    let size = MakeItScene.plateSize
    let request = RecipePlates.request(
      RecipePlates.spec(recipe), slot: .centered, style: style, size: size, scale: 1)
    let art = try #require(DrinkPreparation(request))
    func frame(_ time: Double) throws -> CGImage {
      let canvas = Canvas { context, bounds in
        DrinkFrame(
          step: step, art: art, time: time, timing: false, size: bounds, scale: 0.76, offset: 27
        )
        .paint(&context)
      }.frame(width: size.width, height: size.height)
      return try #require(ImageRenderer(content: canvas).cgImage)
    }
    let empty = try frame(0)
    let pouring = try frame(step.pourDuration * 0.5)
    func changed(_ rect: CGRect) throws -> Bool {
      let before = try #require(empty.cropping(to: rect))
      let after = try #require(pouring.cropping(to: rect))
      return UIImage(cgImage: before).pngData() != UIImage(cgImage: after).pngData()
    }
    // The stream crosses the lower half of the opening. The mouth beside
    // it and the metal below the front lip should look exactly as before.
    let x = size.width / 2 - 5
    #expect(try changed(CGRect(x: x - 1, y: 102, width: 2, height: 2)))
    #expect(try !changed(CGRect(x: x + 4, y: 95, width: 22, height: 9)))
    #expect(try !changed(CGRect(x: x - 4, y: 106, width: 8, height: 36)))
  }

  @Test func negroniBuildsInOrderAndCanResumeOnAnyStep() {
    let recipe = Fixtures.recipe("iba.negroni")
    let ice = DrinkStep(recipe, index: 0)
    #expect(ice.dropIce && ice.endFill == 0)
    let pour = DrinkStep(recipe, index: 1)
    #expect(pour.ice && !pour.dropIce)
    #expect(pour.pours.map(\.name) == ["Gin", "Campari", "Sweet vermouth"])
    #expect(pour.startFill == 0 && pour.endFill == 1)
    let stir = DrinkStep(recipe, index: 2)
    #expect(stir.stir && stir.ice && stir.startFill == 1)
    #expect(stir.pours.isEmpty && !stir.garnish)
    let finish = DrinkStep(recipe, index: 3)
    #expect(finish.garnish && !finish.stir && finish.ice && finish.endFill == 1)
  }

  @Test func gimletLoadsTheTinBeforeShakingAndStrainsOutTheIce() {
    let recipe = Fixtures.recipe("common.gimlet")
    let load = DrinkStep(recipe, index: 0)
    #expect(load.loadShaker && !load.shake && load.addMixingIce)
    #expect(load.pours.map(\.name) == ["Gin", "Fresh lime juice", "Simple syrup"])
    #expect(load.duration > load.pourEnd + 1)
    #expect(StepTimer.seconds(recipe, step: 0) == nil)

    let shake = DrinkStep(recipe, index: 1)
    #expect(shake.shake && !shake.loadShaker)
    #expect(StepTimer.seconds(recipe, step: 1) == 10)

    let strain = DrinkStep(recipe, index: 2)
    #expect(strain.transfer && !strain.loadShaker && !strain.ice)
    let lime = DrinkStep(recipe, index: 3)
    #expect(lime.garnish && !lime.ice && lime.isLast)
  }

  @Test func shakingAndStrainingUseTheServingIce() {
    let recipe = Fixtures.recipe("iba.daiquiri")
    let mix = DrinkStep(recipe, index: 0)
    #expect(mix.stir && !mix.shake)
    #expect(DrinkStep(recipe, index: 1).shake)
    let strain = DrinkStep(recipe, index: 2)
    #expect(!strain.shake && !strain.ice && strain.transfer && strain.isLast)
    #expect(strain.startFill == 0 && strain.endFill == 1)
  }

  @Test func everyCatalogActionHasADemonstration() {
    // These are suggestions or alternative names in the method, with nothing to do.
    let notes: Set<String> = [
      "iba.bellini/3", "iba.caipirinha/2", "iba.john-collins/3", "iba.kir/2",
      "iba.mimosa/2", "iba.pina-colada/2", "iba.spritz/3",
    ]
    for recipe in Fixtures.library.recipes {
      for index in recipe.steps.indices {
        let step = DrinkStep(recipe, index: index)
        let key = "\(recipe.id)/\(index)"
        #expect(step.hasAction == !notes.contains(key), "\(key) \(recipe.plainTextSteps[index])")
        for pour in step.pours where !pour.transfer {
          let name = pour.name.lowercased()
          if [
            "soda", "tonic water", "bitters", "ginger beer", "ginger ale", "prosecco", "champagne",
          ].contains(where: { name.contains($0) }) {
            #expect(pour.bottle?.image != nil, "\(key) \(name)")
          }
        }
        let levels = [step.startFill] + step.pours.map(\.fill)
        #expect(levels == levels.sorted() && levels.allSatisfy { (0...1).contains($0) }, "\(key)")
        if step.isLast { #expect(abs(step.endFill - 1) < 0.001, "\(key)") }
        if StepTimer.seconds(recipe, step: index) != nil {
          #expect(step.shake || step.stir, "\(key)")
        }
      }
    }
  }

  @Test func poursFollowTheMethodAndLeaveSpaceForFinishingIngredients() {
    let negroni = DrinkStep(Fixtures.recipe("iba.negroni"), index: 1)
    #expect(negroni.pours.map { $0.color.hex } == ["#f1eee4", "#c0141f", "#b40e17"])
    #expect(negroni.pours.first?.mixture.color.hex == "#f1eee4")
    #expect(negroni.pours.last?.mixture.color.hex == "#bc1b24")
    let highball = Fixtures.recipe("common.whisky-highball")
    #expect(DrinkStep(highball, index: 0).pours.isEmpty)
    #expect(DrinkStep(highball, index: 2).pours.map(\.name) == ["Soda water"])
    let sour = Fixtures.recipe("iba.new-york-sour")
    let strain = DrinkStep(sour, index: 1)
    let float = DrinkStep(sour, index: 2)
    #expect(strain.endFill < 1 && strain.endFill == float.startFill)
    #expect(float.pours.first?.name == "Red wine" && float.endFill == 1)
    let mojito = Fixtures.recipe("iba.mojito")
    #expect(DrinkStep(mojito, index: 2).pours.map(\.name) == ["White Cuban rum", "Soda water"])
    for (id, index) in [("iba.tequila-sunrise", 1), ("iba.irish-coffee", 2)] {
      let step = DrinkStep(Fixtures.recipe(id), index: index)
      #expect(!step.stir && step.pours.count == 1)
    }
    let fizz = Fixtures.recipe("iba.ramos-fizz")
    #expect(StepTimer.seconds(fizz, step: 0) == 120)
    #expect(StepTimer.seconds(fizz, step: 2) == 60)
    #expect(DrinkStep(fizz, index: 3).pours.map(\.name) == ["Ramos Fizz", "Soda water"])
  }

  @Test func backgroundIsBoundedAndSkipsDuplicatesAndUnknownIngredients() {
    var recipe = Fixtures.recipe("iba.negroni")
    recipe.ingredients.append(RecipeIngredient(name: "Gin"))
    recipe.ingredients.append(RecipeIngredient(name: "House infusion"))
    #expect(
      MakeItShelf.items(for: recipe).map(\.id) == [
        "cat.gin.london-dry", "cat.campari", "cat.vermouth.sweet", "cat.orange",
      ])
    #expect(MakeItShelf.items(for: Fixtures.recipe("iba.zombie")).count == 6)
  }
}
