import CocktailPlates
import RecipeKit
import SwiftUI

struct MakeItScene: View {
  nonisolated static let plateSize = CGSize(width: 220, height: 256)
  let recipe: Recipe
  let index: Int
  let timerEnd: Date?
  let preparation: DrinkPreparation?
  let plan: MakeItPlan?
  /// Drawn this much larger (iPad, an open iPhone Duo): redrawn at that size, not stretched.
  var zoom: CGFloat = 1

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.plateRendersSynchronously) private var synchronous
  @State private var replay = 0

  var body: some View {
    let step = DrinkStep(
      recipe, index: index, preparation: plan?.method,
      style: preparation?.style ?? Appearance.shared.current.plate)
    let still = !step.hasAction || reduceMotion || synchronous || AutomationHarness.isScreenshot
    ZStack(alignment: .top) {
      if let preparation {
        DrinkMotion(
          recipe: recipe, plate: plan?.plate ?? RecipePlates.spec(recipe), step: step,
          art: preparation, timerEnd: timerEnd, still: still, zoom: zoom
        )
        .id(replay)
        .id(plan != nil)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
      }
      if !still && timerEnd == nil && preparation != nil {
        Button {
          replay += 1
        } label: {
          Color.clear.frame(width: 174 * zoom, height: 205 * zoom).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Replay step animation")
        .accessibilityIdentifier("makeit.replay")
        .padding(.top, 35 * zoom)
      }
    }
    .frame(maxWidth: .infinity)
    .frame(height: Self.plateSize.height * zoom)
    .screenshotPending(preparation == nil)
    .clipped()
  }
}

/// Give each new step or replay its own finite animation. A timer extends the
/// demonstration to its deadline. No display link runs while the drink is still.
private struct DrinkMotion: View {
  let recipe: Recipe
  let plate: PlateSpec
  let step: DrinkStep
  let art: DrinkPreparation
  let timerEnd: Date?
  let still: Bool
  let zoom: CGFloat
  @State private var elapsed = 0.0

  var body: some View {
    AnimatedDrink(
      shelf: MakeItShelf(recipe: recipe, zoom: zoom),
      plate: PlateArtView(spec: plate, slot: .centered, style: art.style), step: step,
      art: art, time: still ? step.duration + 0.2 : elapsed, timing: timerEnd != nil && !still,
      zoom: zoom
    )
    .task(id: timerEnd) {
      guard !still else { return }
      if timerEnd == nil && elapsed > 0 {
        // Cancelling the timer also stops the shaker.
        elapsed = step.duration + 0.2
        return
      }
      elapsed = 0
      let duration = max(0, timerEnd?.timeIntervalSinceNow ?? (step.duration + 0.2))
      withAnimation(.linear(duration: duration)) { elapsed = duration }
    }
  }
}

nonisolated private struct AnimatedDrink: View, Animatable {
  let shelf: MakeItShelf
  let plate: PlateArtView
  let step: DrinkStep
  let art: DrinkPreparation
  var time: Double
  let timing: Bool
  let zoom: CGFloat

  var animatableData: Double {
    get { time }
    set { time = newValue }
  }

  var body: some View {
    let elapsed = timing ? time : min(step.duration, max(0, time - 0.2))
    let t = step.isLast && !timing ? min(1, max(0, (elapsed - step.duration + 0.55) / 0.55)) : 0
    let finish = t * t * (3 - 2 * t)
    let scale = 0.76 + 0.24 * finish
    let offset = 27 * (1 - finish)
    let plateSize = MakeItScene.plateSize
    ZStack(alignment: .top) {
      shelf.opacity(1 - finish)
      Canvas { context, size in
        context.scaleBy(x: zoom, y: zoom)
        DrinkFrame(
          step: step, art: art, time: elapsed, timing: timing,
          size: CGSize(width: size.width / zoom, height: size.height / zoom), scale: scale,
          offset: offset
        )
        .paint(&context)
      }
      .opacity(1 - finish)
      if step.isLast {
        plate
          .frame(width: plateSize.width * zoom, height: plateSize.height * zoom)
          .scaleEffect(scale)
          .offset(y: offset * zoom)
          .blendMode(.plusLighter)
          .opacity(finish)
      }
    }
  }
}
