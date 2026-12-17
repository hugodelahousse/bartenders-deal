import MakeItKit
import RecipeKit
import SwiftUI

/// "Make it" mode, journey 3 in `docs/user-journeys.md`: one step per screen, read from across
/// the counter.
///
/// - Before you start: the glass and ice, then everything to pour, at the chosen servings and
///   unit. Read-only: a glance, then Start.
/// - A step fills the screen with its quantities inline. A step that pours more than three things
///   lists them below the sentence instead. Stirring and shaking steps offer a timer. The next
///   step waits, dimmed, at the bottom.
/// - Next (or a tap on the step) moves on; back is small and to the side. Servings and ml/oz can
///   change mid-way from the top bar.
/// - Finish: the drink, one tap of feedback (`MadeDrinks`), and an optional note on the recipe
///   ("a bit more lime"), saved with Done. Neither is ever required. "Again" also adds the drink
///   to Favorites, and says so; taking "Again" back takes that back too.
///
/// Step progress lives in `MakeItCenter`, shared with the Live Activity, so checking a step off on
/// the Lock Screen moves this screen along and vice versa. "⌄" leaves the screen but keeps the
/// drink going on the Lock Screen; Done (after the last step) ends it. The screen stays awake
/// while it's open.
struct MakeItView: View {
  let recipe: Recipe
  let center: MakeItCenter
  let madeDrinks: MadeDrinks
  @State private var servings: Int
  @State private var volumeUnit: VolumeUnit
  /// Before you start (a fresh start); `false` when resuming or for step routes.
  @State private var isGathering: Bool
  @State private var feedback: MadeDrinks.Feedback?
  /// The note being written on the finish screen; `nil` until "Add a note".
  @State private var note: String?
  @FocusState private var isNoteFocused: Bool
  /// Notes need the library; without one (previews) the finish screen offers none.
  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?
  @Environment(\.recipeBook) private var favorites
  /// "Again" added the drink to Favorites here (it wasn't one), so taking it back removes it.
  @State private var againAddedFavorite = false
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(
    recipe: Recipe, servings: Int = 1, volumeUnit: VolumeUnit = .ml, center: MakeItCenter,
    gathering: Bool = true, madeDrinks: MadeDrinks = .shared
  ) {
    self.recipe = recipe
    self.center = center
    self.madeDrinks = madeDrinks
    _servings = State(initialValue: servings)
    _volumeUnit = State(initialValue: volumeUnit)
    _isGathering = State(initialValue: gathering)
    _feedback = State(initialValue: madeDrinks.entries[recipe.id]?.feedback)
  }

  private var attributes: MakeItActivityAttributes {
    MakeItActivityAttributes(recipe: recipe, servings: servings, volumeUnit: volumeUnit)
  }

  /// The session for this drink, if it's the one being made.
  private var session: MakeItSession {
    center.session.flatMap { $0.recipeID == recipe.id ? $0 : nil }
      ?? attributes.session(.init(completedSteps: 0))
  }

  var body: some View {
    let session = session
    let steps = StepText.parts(recipe, servings: servings, volumeUnit: volumeUnit)
    VStack(spacing: 0) {
      if !session.isFinished { topBar(session) }
      Group {
        if session.isFinished {
          finish
        } else if isGathering {
          beforeYouStart
        } else if let step = session.currentStep {
          MakeItStep(
            recipe: recipe, index: step, parts: steps[step],
            next: steps.indices.contains(step + 1) ? StepText.plain(steps[step + 1]) : nil,
            servings: servings, volumeUnit: volumeUnit
          )
          .id(step)
          .transition(.asymmetric(insertion: .opacity, removal: .opacity))
          .contentShape(.rect)
          .onTapGesture { advance(session) }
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
    .onChange(of: attributes) { _, attributes in center.change(attributes) }
    .onChange(of: session.isFinished) { _, finished in
      if finished { madeDrinks.recordMade(recipe.id) }
    }
    .sensoryFeedback(.success, trigger: session.isFinished) { _, finished in finished }
    .sensoryFeedback(.selection, trigger: session.completedSteps)
  }

  private var animation: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }

  private func advance(_ session: MakeItSession) {
    withAnimation(animation) { center.completeCurrentStep() }
  }

  // MARK: Top bar

  /// Leave, the drink and where you are, servings and unit, then progress.
  private func topBar(_ session: MakeItSession) -> some View {
    VStack(spacing: Theme.Space.m) {
      HStack(spacing: Theme.Space.m) {
        GlassIconButton("Leave", systemImage: "chevron.down") { dismiss() }
          .accessibilityIdentifier("makeit.leave")
        VStack(alignment: .leading, spacing: 1) {
          Text(recipe.name).textStyle(.label).foregroundStyle(.textPrimary).lineLimit(1)
          Text(
            isGathering
              ? "Before you start" : "Step \(session.completedSteps + 1) of \(session.stepCount)"
          )
          .textStyle(.meta).foregroundStyle(.textSecondary)
          .contentTransition(.numericText())
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        Spacer(minLength: Theme.Space.s)
        servingsMenu
      }
      HStack(spacing: 3) {
        ForEach(0..<session.stepCount, id: \.self) { index in
          Capsule()
            .fill(isLit(index, session) ? Color.accent : Color.hairline)
            .frame(height: 3)
        }
      }
      .animation(animation, value: session)
      .accessibilityHidden(true)
    }
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.top, Theme.Space.s)
  }

  /// Steps done and the one on screen; none before you start.
  private func isLit(_ index: Int, _ session: MakeItSession) -> Bool {
    !isGathering && index <= session.completedSteps
  }

  /// "1 drink · ml": change servings or units without leaving.
  private var servingsMenu: some View {
    Menu {
      Picker("Servings", selection: $servings) {
        ForEach(1...8, id: \.self) { count in
          Text(count == 1 ? "1 drink" : "\(count) drinks").tag(count)
        }
      }
      Picker("Units", selection: $volumeUnit) {
        ForEach(VolumeUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
      }
    } label: {
      Text("\(servings == 1 ? "1 drink" : "\(servings) drinks") · \(volumeUnit.rawValue)")
        .textStyle(.label)
        .foregroundStyle(.textPrimary)
        .contentTransition(.numericText())
        .padding(.horizontal, Theme.Space.l)
        .frame(height: Theme.Size.control)
        .glassControl()
    }
    .accessibilityLabel("Servings and units")
    .accessibilityValue("\(servings) \(servings == 1 ? "drink" : "drinks"), \(volumeUnit.rawValue)")
    .accessibilityIdentifier("makeit.servings")
  }

  // MARK: Before you start

  private var beforeYouStart: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xxl) {
        HStack(alignment: .center, spacing: Theme.Space.l) {
          ArtworkView(.recipeCentered(recipe))
            .frame(width: 64, height: 76)
            .clipShape(.rect(cornerRadius: Theme.Space.s))
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(RecipeDetailText.glass(recipe.glass))
              .textStyle(.ingredient).foregroundStyle(.textPrimary)
            Text(RecipeDetailText.ice(recipe.ice))
              .textStyle(.meta).foregroundStyle(.textSecondary)
          }
        }
        group("Pour", recipe.mixIngredients)
        if !recipe.garnishes.isEmpty { group("Garnish", recipe.garnishes) }
      }
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.vertical, Theme.Space.xl)
    }
    .scrollIndicators(.hidden)
  }

  private func group(_ title: String, _ ingredients: [RecipeIngredient]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(title).textStyle(.eyebrow).foregroundStyle(.accent)
        .accessibilityAddTraits(.isHeader)
        .padding(.bottom, Theme.Space.xs)
      ForEach(Array(ingredients.enumerated()), id: \.offset) { index, ingredient in
        let q = IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
        IngredientRow(
          ingredient.name, quantity: q.quantity, unit: q.unit,
          note: RecipeDetailText.note(ingredient), showsDivider: index < ingredients.count - 1)
      }
    }
  }

  // MARK: Finish

  private var finish: some View {
    VStack(spacing: Theme.Space.xl) {
      Spacer(minLength: Theme.Space.l)
      ArtworkView(.recipeCentered(recipe))
        .frame(width: note == nil ? 220 : 110, height: note == nil ? 256 : 128)
        .accessibilityHidden(true)
      VStack(spacing: Theme.Space.s) {
        Text(recipe.name).textStyle(.display).foregroundStyle(.textPrimary)
          .multilineTextAlignment(.center)
        Text("Made. Cheers.").textStyle(.lede).foregroundStyle(.textSecondary)
      }
      .accessibilityElement(children: .combine)
      VStack(spacing: Theme.Space.m) {
        Text("How was it?").textStyle(.eyebrow).foregroundStyle(.textTertiary)
        HStack(spacing: Theme.Space.s) {
          ForEach(MadeDrinks.Feedback.allCases, id: \.self) { option in
            TagChip(option.title, systemImage: option.systemImage, isSelected: feedback == option) {
              choose(feedback == option ? nil : option)
            }
            .accessibilityIdentifier("makeit.feedback.\(option.rawValue)")
          }
        }
        if feedback == .again, favorites?.contains(recipe.id) == true {
          HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
            FavoriteGlyph().accessibilityHidden(true)
            Text("In your favorites").textStyle(.meta).foregroundStyle(.textSecondary)
          }
          .accessibilityElement(children: .combine)
          .transition(.opacity)
          .accessibilityIdentifier("makeit.favorite")
        }
      }
      .padding(.top, Theme.Space.l)
      if note != nil { noteField }
      Spacer(minLength: Theme.Space.l)
    }
    .frame(maxWidth: .infinity)
    .padding(.horizontal, Theme.Space.gutter)
    .sensoryFeedback(.selection, trigger: feedback)
    .transition(.opacity)
  }

  /// Records the feedback; "Again" makes the drink a favorite.
  private func choose(_ option: MadeDrinks.Feedback?) {
    withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
      feedback = option
    }
    madeDrinks.setFeedback(option, for: recipe.id)
    guard let favorites else { return }
    if option == .again, !favorites.contains(recipe.id) {
      favorites.add(recipe.id)
      againAddedFavorite = true
    } else if option != .again, againAddedFavorite {
      favorites.remove(recipe.id)
      againAddedFavorite = false
    }
  }

  private var noteField: some View {
    TextField(
      "A bit more lime…",
      text: Binding {
        note ?? ""
      } set: {
        note = $0
      }, axis: .vertical
    )
    .textStyle(.body)
    .foregroundStyle(.textPrimary)
    .lineLimit(1...4)
    .focused($isNoteFocused)
    .padding(Theme.Space.m)
    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.dsSurface))
    .accessibilityLabel("Note")
    .accessibilityIdentifier("makeit.note-field")
    .onAppear { isNoteFocused = true }
  }

  /// Saves the note, if one was written. Done never waits on it.
  private func saveNote() {
    guard let library, let text = note?.trimmingCharacters(in: .whitespacesAndNewlines),
      !text.isEmpty
    else { return }
    _ = try? library.addNote(text, to: recipe.id)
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
      if session.isFinished && library != nil && note == nil {
        Button("Add a note", systemImage: "square.and.pencil") {
          withAnimation(animation) { note = "" }
        }
        .buttonStyle(.secondaryAction)
        .accessibilityIdentifier("makeit.add-note")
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

  private func primaryTitle(_ session: MakeItSession) -> String {
    if session.isFinished { return "Done" }
    if isGathering { return "Start" }
    return session.completedSteps == session.stepCount - 1 ? "Finish" : "Next"
  }

  private func primaryIcon(_ session: MakeItSession) -> String {
    if session.isFinished { return "checkmark" }
    if isGathering { return "play" }
    return session.completedSteps == session.stepCount - 1 ? "checkmark" : "arrow.right"
  }

  private func primaryAction(_ session: MakeItSession) {
    if session.isFinished {
      saveNote()
      center.end()
      dismiss()
    } else if isGathering {
      isGathering = false
    } else {
      center.completeCurrentStep()
    }
  }
}

/// One step, filling the screen: its number, the sentence with quantities inline (or, past three
/// pours, the sentence and a pour list), a timer where you'd otherwise count, and the next step.
struct MakeItStep: View {
  let recipe: Recipe
  let index: Int
  let parts: [StepText.Part]
  /// The next step in plain words, shown dimmed.
  let next: String?
  let servings: Int
  let volumeUnit: VolumeUnit

  var body: some View {
    ViewThatFits(in: .vertical) {
      content.frame(maxHeight: .infinity)
      ScrollView { content }.scrollIndicators(.hidden)
    }
    .accessibilityElement(children: .contain)
  }

  /// The ingredients this step pours, first mentions only.
  private var pours: [Int] {
    parts.compactMap { if case .ingredient(_, let pour?) = $0 { pour.ingredient } else { nil } }
  }

  /// More than three pours read better as a list than as one long sentence (Zombie, step 1).
  private var listsPours: Bool { pours.count > 3 }

  private var content: some View {
    VStack(alignment: .leading, spacing: 0) {
      Spacer(minLength: Theme.Space.l)
      Text("\(index + 1)")
        .textStyle(.stepNumber)
        .foregroundStyle(.accent)
        .padding(.bottom, Theme.Space.s)
        .accessibilityHidden(true)
      InlineStepText(
        parts: listsPours ? parts.withoutPours : parts,
        size: listsPours ? TextStyle.step.size : textSize
      )
      .foregroundStyle(Color.textPrimary)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityLabel("Step \(index + 1). \(StepText.plain(parts))")
      if listsPours { pourList.padding(.top, Theme.Space.l) }
      if let seconds = StepTimer.seconds(recipe, step: index) {
        StepTimer(seconds: seconds).padding(.top, Theme.Space.xl)
      }
      Spacer(minLength: Theme.Space.xxl)
      if let next {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
          Text("Next").textStyle(.eyebrow).foregroundStyle(.textTertiary)
          Text(next).textStyle(.body).foregroundStyle(.textTertiary).lineLimit(2)
        }
        .accessibilityElement(children: .combine)
        .padding(.bottom, Theme.Space.l)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var pourList: some View {
    VStack(spacing: 0) {
      ForEach(Array(pours.enumerated()), id: \.offset) { n, i in
        let ingredient = recipe.ingredients[i]
        let q = IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
        IngredientRow(
          ingredient.name, quantity: q.quantity, unit: q.unit, showsDivider: n < pours.count - 1)
      }
    }
  }

  /// Short steps get bigger: "Stir gently." fills the space a long step would.
  private var textSize: CGFloat {
    let length = StepText.plain(parts).count
    return length < 40 ? 38 : length < 90 ? 32 : 26
  }
}

extension [StepText.Part] {
  /// The same step with the quantities dropped (they're listed below it instead).
  fileprivate var withoutPours: [StepText.Part] {
    map {
      if case .ingredient(let label, _) = $0 { .ingredient(label, pour: nil) } else { $0 }
    }
  }
}

/// "20 s timer": counts down in place, with a tap at the end. Offered on the steps where you'd
/// otherwise count in your head: stirring a stirred drink, shaking a shaken one.
struct StepTimer: View {
  let seconds: Int
  @State private var end: Date?

  /// The step's own figure ("about 20–30 seconds" → 20), else 20 s for stirring, 12 for shaking.
  static func seconds(_ recipe: Recipe, step: Int) -> Int? {
    let text = recipe.plainTextSteps[step].lowercased()
    let verb: String
    switch recipe.technique {
    case .stir: verb = "stir"
    case .shake: verb = "shake"
    default: return nil
    }
    guard text.contains(verb) else { return nil }
    if let match = text.firstMatch(of: /(\d+)(?:[–-]\d+)? seconds/), let value = Int(match.1) {
      return value
    }
    return recipe.technique == .stir ? 20 : 12
  }

  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { context in
      let remaining = end.map { max(0, Int($0.timeIntervalSince(context.date).rounded(.up))) }
      Button {
        end = end == nil ? .now.addingTimeInterval(TimeInterval(seconds)) : nil
      } label: {
        Label(
          remaining.map { $0 == 0 ? "Done" : "\($0) s" } ?? "\(seconds) s timer",
          systemImage: remaining == 0 ? "checkmark" : "timer"
        )
        .monospacedDigit()
        .contentTransition(.numericText(countsDown: true))
      }
      .buttonStyle(.secondaryAction)
      .sensoryFeedback(.success, trigger: remaining == 0) { _, done in done }
    }
    .accessibilityIdentifier("makeit.timer")
  }
}

/// `makeit/*` routes: the screen over a center with no Live Activity, at a given step.
struct MakeItRoute: View {
  let recipe: Recipe
  let center: MakeItCenter
  let gathering: Bool
  let servings: Int
  let unit: VolumeUnit
  /// Kept with the route, not made in `body`, so a heart survives the view updating.
  @State private var favorites = Fixtures.makeEmptyBook()

  init(
    _ id: RecipeID, completedSteps: Int = 0, gathering: Bool = false, servings: Int = 1,
    unit: VolumeUnit = .ml
  ) {
    recipe = Fixtures.recipe(id)
    center = .preview(.init(recipe: recipe), completedSteps: completedSteps)
    self.gathering = gathering
    self.servings = servings
    self.unit = unit
  }

  var body: some View {
    MakeItView(
      recipe: recipe, servings: servings, volumeUnit: unit, center: center, gathering: gathering,
      madeDrinks: MadeDrinks(defaults: Self.defaults)
    )
    .environment(Fixtures.myLibrary)
    // "Again" adds to Favorites: `scripts/shot makeit/iba.negroni/cheers --do tap:makeit.feedback.again`.
    .environment(\.recipeBook, favorites)
  }

  /// A throwaway store, so routes never read or write the device's history.
  private static var defaults: UserDefaults {
    let name = "routes.madeDrinks"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
  }
}
