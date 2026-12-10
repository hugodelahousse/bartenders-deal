import MakeItKit
import RecipeKit
import SwiftUI

/// "Make it" mode: gather the ingredients (at the servings and unit chosen on detail), then one
/// step at a time, each checked off. Step progress lives in `MakeItCenter`, shared with the Live
/// Activity, so checking a step off on the Lock Screen moves this screen along and vice versa.
/// The screen stays awake while it's open.
struct MakeItView: View {
  let recipe: Recipe
  let servings: Int
  let volumeUnit: VolumeUnit
  let center: MakeItCenter
  /// Gather first (a fresh start); `false` when resuming or for step routes.
  @State private var isGathering: Bool
  @State private var gathered: Set<Int> = []
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private let attributes: MakeItActivityAttributes
  private let steps: [String]

  init(
    recipe: Recipe, servings: Int = 1, volumeUnit: VolumeUnit = .ml, center: MakeItCenter,
    gathering: Bool = true
  ) {
    self.recipe = recipe
    self.servings = servings
    self.volumeUnit = volumeUnit
    self.center = center
    attributes = MakeItActivityAttributes(
      recipe: recipe, servings: servings, volumeUnit: volumeUnit)
    steps = attributes.steps
    _isGathering = State(initialValue: gathering)
  }

  /// The session for this drink, if it's the one being made.
  private var session: MakeItSession? {
    center.session.flatMap { $0.recipeID == recipe.id ? $0 : nil }
  }

  var body: some View {
    let session = session ?? attributes.session(.init(completedSteps: 0))
    VStack(spacing: 0) {
      header(session)
      Group {
        if session.isFinished {
          cheers
        } else if isGathering {
          gather
        } else {
          stepList(session)
        }
      }
      .frame(maxHeight: .infinity)
      bottomBar(session)
    }
    .background(Color.dsBackground)
    .onAppear {
      center.start(attributes)
      UIApplication.shared.isIdleTimerDisabled = true
    }
    .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    .sensoryFeedback(.success, trigger: session.isFinished) { _, finished in finished }
    .sensoryFeedback(.selection, trigger: session.completedSteps)
  }

  // MARK: Header

  private func header(_ session: MakeItSession) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      HStack(alignment: .center, spacing: Theme.Space.m) {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
          Text(eyebrow(session))
            .textStyle(.eyebrow)
            .foregroundStyle(.accent)
            .contentTransition(.numericText())
          Text(recipe.name)
            .textStyle(.title2)
            .foregroundStyle(.textPrimary)
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        Spacer(minLength: Theme.Space.s)
        GlassIconButton("Close", systemImage: "xmark") {
          center.end()
          dismiss()
        }
        .accessibilityIdentifier("makeit.close")
      }
      progress(session)
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.s)
    .padding(.bottom, Theme.Space.l)
  }

  private func eyebrow(_ session: MakeItSession) -> String {
    if session.isFinished { return "Made" }
    if isGathering { return "Gather · \(servings == 1 ? "1 drink" : "\(servings) drinks")" }
    return "Step \(session.completedSteps + 1) of \(session.stepCount)"
  }

  private func progress(_ session: MakeItSession) -> some View {
    HStack(spacing: Theme.Space.xs) {
      ForEach(0..<session.stepCount, id: \.self) { index in
        Capsule()
          .fill(
            index < session.completedSteps
              ? Color.accent
              : index == session.completedSteps && !isGathering
                ? Color.accent.opacity(0.45) : Color.hairline
          )
          .frame(height: 4)
      }
    }
    .animation(
      Theme.Motion.resolve(Theme.Motion.snappy, reduceMotion: reduceMotion), value: session
    )
    .accessibilityHidden(true)
  }

  // MARK: Gather

  private var gather: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Text("Get everything out first. Tap each one as it hits the counter.")
          .textStyle(.lede)
          .foregroundStyle(.textSecondary)
          .padding(.bottom, Theme.Space.m)
        ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { index, ingredient in
          gatherRow(index, ingredient, isLast: index == recipe.ingredients.count - 1)
        }
      }
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.bottom, Theme.Space.xl)
    }
    .scrollIndicators(.hidden)
  }

  private func gatherRow(_ index: Int, _ ingredient: RecipeIngredient, isLast: Bool) -> some View {
    let isChecked = gathered.contains(index)
    let quantity = IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
    return Button {
      withAnimation(Theme.Motion.resolve(Theme.Motion.snappy, reduceMotion: reduceMotion)) {
        if isChecked { gathered.remove(index) } else { gathered.insert(index) }
      }
    } label: {
      HStack(alignment: .center, spacing: Theme.Space.m) {
        CheckMark(isOn: isChecked)
        IngredientRow(
          ingredient.name, quantity: quantity.quantity, unit: quantity.unit,
          note: ingredient.isGarnish ? "Garnish" : RecipeDetailText.note(ingredient),
          showsDivider: !isLast
        )
        .opacity(isChecked ? 0.55 : 1)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isChecked ? .isSelected : [])
  }

  // MARK: Steps

  private func stepList(_ session: MakeItSession) -> some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(steps.enumerated()), id: \.offset) { index, text in
            MakeItStepRow(
              number: index + 1, text: text,
              state: index < session.completedSteps
                ? .done : index == session.completedSteps ? .current : .upcoming,
              pours: index == session.completedSteps ? pours(step: index) : [],
              showsDivider: index < steps.count - 1
            )
            .id(index)
          }
        }
        .padding(.horizontal, Theme.Space.textInset)
        .padding(.bottom, Theme.Space.xl)
      }
      .scrollIndicators(.hidden)
      .onAppear { proxy.scrollTo(session.completedSteps, anchor: .center) }
      .onChange(of: session.completedSteps) { _, step in
        withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
          proxy.scrollTo(step, anchor: .center)
        }
      }
    }
  }

  /// The measured ingredients step `index` uses, at the chosen servings and unit.
  private func pours(step index: Int) -> [MakeItStepRow.Pour] {
    StepIngredients.indices(in: recipe.steps[index], of: recipe).map {
      let ingredient = recipe.ingredients[$0]
      let q = IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
      return .init(name: ingredient.name, quantity: q.quantity, unit: q.unit)
    }
  }

  // MARK: Cheers

  private var cheers: some View {
    VStack(spacing: Theme.Space.xl) {
      ArtworkView(.recipeCentered(recipe))
        .frame(width: 260, height: 300)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.heroCard, style: .continuous))
      VStack(spacing: Theme.Space.s) {
        Text("Cheers.")
          .textStyle(.display)
          .foregroundStyle(.accent)
        Text("Your \(recipe.name) is ready.")
          .textStyle(.body)
          .foregroundStyle(.textSecondary)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .transition(.opacity)
  }

  // MARK: Bottom bar

  private func bottomBar(_ session: MakeItSession) -> some View {
    HStack(spacing: Theme.Space.m) {
      if !isGathering && !session.isFinished {
        GlassIconButton("Previous step", systemImage: "chevron.backward", size: 58) {
          withAnimation(animation) {
            if session.completedSteps == 0 { isGathering = true } else { center.back() }
          }
        }
        .accessibilityIdentifier("makeit.back")
      }
      Button {
        withAnimation(animation) { primaryAction(session) }
      } label: {
        Label(primaryTitle(session), systemImage: primaryIcon(session))
      }
      .buttonStyle(.primaryAction)
      .accessibilityIdentifier("makeit.primary")
    }
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.top, Theme.Space.m)
    .padding(.bottom, Theme.Space.s)
  }

  private var animation: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }

  private func primaryTitle(_ session: MakeItSession) -> String {
    if session.isFinished { return "Close" }
    if isGathering { return "Start" }
    return session.completedSteps == session.stepCount - 1 ? "Finish" : "Done"
  }

  private func primaryIcon(_ session: MakeItSession) -> String {
    session.isFinished ? "xmark" : isGathering ? "play" : "checkmark"
  }

  private func primaryAction(_ session: MakeItSession) {
    if session.isFinished {
      center.end()
      dismiss()
    } else if isGathering {
      isGathering = false
    } else {
      center.completeCurrentStep()
    }
  }
}

/// A step in make-it mode. The current one is big and bright; done ones are checked and dimmed;
/// upcoming ones are quiet so the eye lands on the current step from arm's length.
struct MakeItStepRow: View {
  enum State { case done, current, upcoming }

  struct Pour: Hashable {
    var name: String
    var quantity: String
    var unit: String?
  }

  let number: Int
  let text: String
  let state: State
  /// Quantities to show under the step (the current one only).
  var pours: [Pour] = []
  var showsDivider = true

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.l) {
      Group {
        if state == .done {
          Image(systemName: "checkmark")
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(.accent)
        } else {
          Text("\(number)")
            .textStyle(.stepNumber)
            .foregroundStyle(state == .current ? Color.accent : Color.textTertiary)
        }
      }
      .frame(minWidth: 28, alignment: .leading)
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        stepText
        if !pours.isEmpty {
          VStack(alignment: .leading, spacing: Theme.Space.xs) {
            ForEach(pours, id: \.self) { pour in
              HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                  Text(pour.quantity).textStyle(.quantity).foregroundStyle(.accent)
                  if let unit = pour.unit {
                    Text(unit).textStyle(.unit).foregroundStyle(.textTertiary)
                  }
                }
                Text(pour.name).textStyle(.ingredient).foregroundStyle(.textSecondary)
              }
            }
          }
        }
      }
    }
    .padding(.vertical, state == .current ? Theme.Space.xxl : Theme.Space.l)
    .overlay(alignment: .bottom) {
      if showsDivider {
        Rectangle().fill(Color.hairline).frame(height: 0.5)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityText)
  }

  private var accessibilityText: String {
    let status = state == .done ? ", done" : state == .current ? ", current" : ""
    let amounts = pours.map { [$0.quantity, $0.unit ?? "", $0.name].joined(separator: " ") }
    return (["Step \(number)\(status). \(text)"] + amounts).joined(separator: ". ")
  }

  private var stepText: some View {
    Text(text)
      .textStyle(state == .current ? .makeItStep : .step)
      .foregroundStyle(
        state == .current
          ? Color.textPrimary : state == .done ? Color.textTertiary : Color.textSecondary
      )
      .strikethrough(state == .done, color: .textTertiary)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Round check for the gather list.
private struct CheckMark: View {
  let isOn: Bool

  var body: some View {
    ZStack {
      Circle()
        .strokeBorder(isOn ? Color.action : Color.textTertiary, lineWidth: 1.5)
        .background(Circle().fill(isOn ? Color.action : .clear))
      if isOn {
        Image(systemName: "checkmark")
          .font(.system(size: 13, weight: .bold))
          .foregroundStyle(.onAction)
      }
    }
    .frame(width: 26, height: 26)
    .accessibilityHidden(true)
  }
}

extension TextStyle {
  /// The current step in make-it mode: read from across the counter. SF 30 medium.
  static let makeItStep = TextStyle(.sfPro, 30, .medium, relativeTo: .title, lineHeight: 1.25)
}

/// `makeit/*` routes: the screen over a center with no Live Activity, at a given step.
struct MakeItRoute: View {
  let recipe: Recipe
  let center: MakeItCenter
  let gathering: Bool

  init(_ id: RecipeID, completedSteps: Int = 0, gathering: Bool = false) {
    recipe = Fixtures.recipe(id)
    center = .preview(.init(recipe: recipe), completedSteps: completedSteps)
    self.gathering = gathering
  }

  var body: some View {
    MakeItView(recipe: recipe, center: center, gathering: gathering)
  }
}
