import CocktailPlates
import RecipeKit
import SwiftUI
import Testing

@testable import AppFeatures

@MainActor
@Suite struct PreparationTests {
  @Test(arguments: PlateArtStyle.allCases)
  func paraphrasingEveryStepPreservesThePreparation(style: PlateArtStyle) throws {
    let original = Fixtures.wholeShebang
    var draft = RecipeDraft.remix(of: original)
    draft.name = "A different highball"
    draft.steps = [
      "First, preheat your mixing glass with hot water and tip it out.",
      "Dissolve honey in black tea, stirring gently.",
      "Blitz in the pineapple juice.",
      "Stir with nugget ice for 10 sec.",
      "Double-strain the tea into your tin.",
      "Discard the spent ice from the mixing glass.",
      "Coat one side of the highball’s lip in salt using lime.",
      "Bruise the mint gently in your tin.",
      "In go the rum and lime juice.",
      "Follow with two dashes of Angostura.",
      "Give it a good SHAKE with pebble ice for 10s!",
      "Pass through a fine sieve into a tall glass filled with pebble ice.",
      "Add ginger beer and give it a quick stir.",
      "Let the grenadine settle to the bottom.",
      "Heap an extra scoop of nugget ice on top.",
      "Float a dollop of coconut froth over it.",
      "Drip orange bitters across the top.",
      "Tuck in a mint sprig, lime wedge and a straw. Offer sparkling water alongside.",
    ].map { .init(text: $0) }
    let saved = try RecipeLibrary.inMemory().save(draft.recipe())
    #expect(!saved.steps.joined().contains("{"))
    for i in saved.steps.indices {
      let a = DrinkStep(original, index: i, style: style)
      let b = DrinkStep(saved, index: i, style: style)
      let note = Comment(rawValue: saved.steps[i])
      #expect(b.hasAction, note)
      #expect(a.pours.map(\.fill) == b.pours.map(\.fill), note)
      #expect(
        a.pours.filter { !$0.transfer }.map(\.name) == b.pours.filter { !$0.transfer }.map(\.name),
        note)
      #expect(
        a.shake == b.shake && a.stir == b.stir && a.blend == b.blend && a.muddle == b.muddle, note)
      #expect(a.rim == b.rim && a.warm == b.warm && a.empty == b.empty, note)
      #expect(
        a.loadShaker == b.loadShaker && a.mixingGlass == b.mixingGlass && a.transfer == b.transfer,
        note)
      #expect(
        a.dropIce == b.dropIce && a.iceMound == b.iceMound && a.addMixingIce == b.addMixingIce, note
      )
      #expect(a.spoonFoam == b.spoonFoam && a.foamBitters == b.foamBitters, note)
      #expect(
        a.garnish == b.garnish && a.straws == b.straws
          && (a.sidePour == nil) == (b.sidePour == nil), note)
    }
    #expect(StepTimer.seconds(saved, step: 10) == 10)
    let request = RecipePlates.request(
      RecipePlates.spec(saved), slot: .centered, style: style, size: MakeItScene.plateSize, scale: 1
    )
    let art = try #require(DrinkPreparation(request))
    #expect(art.halfRim && art.foamDots.count == 3 && art.foamCap != nil && !art.iceChips.isEmpty)
  }

  @Test func negationAndToolNamesAreNotActions() {
    let stir = PreparationInstruction("Don't shake, give it a stir instead.")
    #expect(stir.stir && !stir.shake)
    let shake = PreparationInstruction("Shake vigorously without any ice. Do not stir.")
    #expect(shake.shake && !shake.stir && !shake.ice)
    #expect(!PreparationInstruction("Swirl the shaker without shaking it.").shake)
    #expect(!PreparationInstruction("Never stir the layers.").stir)
    #expect(!PreparationInstruction("Put sugar in the glass.").rim)
    #expect(!PreparationInstruction("Place a lime wheel on the rim.").rim)
    #expect(!PreparationInstruction("Crush ice in a bag.").muddle)
    #expect(!PreparationInstruction("Pour the gin into the tin.").transferToTin)
    #expect(!PreparationInstruction("Add bitters to the shaker and shake until foamy.").dotBitters)
    #expect(!PreparationInstruction("Pour soda down the side of the glass.").onSide)
  }

  @Test func compactMethodsReserveTheMixerForLater() {
    var drink = RecipeDraft.remix(of: Fixtures.recipe("common.gimlet")).recipe()
    drink.ingredients.append(.init(name: "Soda water", amount: .ml(30)))
    drink.ice = .cubes
    for start in [
      "Shake all except the soda over ice.", "Shake with ice.",
      "Shake everything but soda water with ice.",
    ] {
      drink.steps = [
        start, "Double strain over fresh ice.", "Top with soda.", "Finish with a lime wheel.",
      ]
      let load = DrinkStep(drink, index: 0)
      #expect(load.loadShaker && load.shake && load.addMixingIce)
      #expect(load.pours.map(\.name) == ["Gin", "Fresh lime juice", "Simple syrup"])
      #expect(DrinkStep(drink, index: 1).transfer)
      #expect(DrinkStep(drink, index: 2).pours.first?.bottle != nil)
      #expect(DrinkStep(drink, index: 3).garnish)
    }
  }

  @Test func everyPlainTextRemixKeepsItsActionStepsAndFullDrink() {
    for recipe in Fixtures.library.recipes {
      let plain = RecipeDraft.remix(of: recipe).recipe()
      for i in recipe.steps.indices {
        let original = DrinkStep(recipe, index: i)
        let remix = DrinkStep(plain, index: i)
        #expect(original.hasAction == remix.hasAction, "\(recipe.name) · \(plain.steps[i])")
        if remix.isLast { #expect(abs(remix.endFill - 1) < 0.001, "\(recipe.name)") }
      }
    }
  }

  @Test(arguments: PlateArtStyle.allCases)
  func iceChannelKeepsTheHighballWallsFixedWhileStirring(style: PlateArtStyle) throws {
    let drink = Fixtures.wholeShebang
    let request = RecipePlates.request(
      RecipePlates.spec(drink), slot: .centered, style: style, size: MakeItScene.plateSize, scale: 1
    )
    let art = try #require(DrinkPreparation(request))
    #expect(art.packedIce)
    let step = DrinkStep(drink, index: 12, style: style)
    #expect(step.stir && step.ice && step.iceMound == .reserved)
    let frame = DrinkFrame(
      step: step, art: art, time: step.toolStart + 0.3, timing: false,
      size: CGSize(width: 384, height: 256), scale: 0.76, offset: 27)
    let mask = frame.iceChannel
    for y in [frame.top - 20, frame.top + 2, frame.top + 50] {
      #expect(mask.contains(CGPoint(x: frame.cx, y: y)))
      for sign in [-1.0, 1.0] {
        #expect(!mask.contains(CGPoint(x: frame.cx + sign * (frame.gw / 2 + 1), y: y)))
      }
    }
  }
}

@MainActor @Suite struct CubeDropTests {
  @Test func individualFlightsAccelerateAndSettleInOrder() {
    let target = CGPoint(x: 30, y: 182)
    var previous = 0.0
    for i in 0..<9 {
      func pose(_ time: Double) -> CubeDrop {
        CubeDrop(rank: i, count: 9, time: time, target: target, span: 40, wet: false)
      }
      let hit = pose(0).impact
      #expect(hit > previous)
      previous = hit
      let start = pose(hit - 0.2), middle = pose(hit - 0.1)
      #expect(middle.center.y - start.center.y < target.y - middle.center.y)
      #expect(abs(pose(hit).center.y - target.y) < 0.001)
      #expect(pose(hit + 0.07).center.y < target.y)
      let settled = pose(DrinkStep.cubeDuration)
      #expect(settled.center == target && settled.turn == 0)
    }
  }

  @Test(arguments: PlateArtStyle.allCases)
  func cubesFitTheirGlassAndKeepThePrintedCount(style: PlateArtStyle) throws {
    for r in Fixtures.library.recipes where RecipePlates.spec(r).hasLooseCubes {
      let request = RecipePlates.request(
        RecipePlates.spec(r), slot: .centered, style: style,
        size: MakeItScene.plateSize, scale: 1)
      let art = try #require(DrinkPreparation(request))
      #expect(!art.cubes.isEmpty, Comment(rawValue: r.name))
      #expect(art.cubes.map(\.rank).sorted() == Array(art.cubes.indices))
      for cube in art.cubes {
        #expect(abs(cube.dryCenter.x - art.rim.x) < art.rimWidth / 2)
        #expect(
          cube.dryCenter.y >= art.rim.y && cube.dryCenter.y < art.floorY,
          Comment(rawValue: "\(r.name) · \(cube.dryCenter.y), rim \(art.rim.y)"))
        #expect(!cube.faces(turn: 0).isEmpty)
      }
    }
  }

  @Test func glassIsReadyBeforeThePourAndIceDoesNotDropTwice() {
    let strain = DrinkStep(Fixtures.recipe("iba.jungle-bird"), index: 2)
    #expect(strain.dropCubes && strain.pourStart >= DrinkStep.cubeDuration)
    let mojito = DrinkStep(Fixtures.recipe("iba.mojito"), index: 1)
    #expect(mojito.pourStart == 0 && mojito.iceStart == mojito.pourEnd)
    #expect(mojito.duration > mojito.iceStart + DrinkStep.cubeDuration)
    let margarita = Fixtures.recipe("iba.grand-margarita")
    #expect(DrinkStep(margarita, index: 0).dropCubes)
    #expect(!DrinkStep(margarita, index: 2).dropIce)
    #expect(!DrinkStep(Fixtures.recipe("iba.negroni"), index: 0).dropCubes)
  }
}
