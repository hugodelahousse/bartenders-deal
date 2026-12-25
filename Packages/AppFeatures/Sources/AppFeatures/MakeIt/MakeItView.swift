import CocktailPlates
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
  @Environment(\.displayScale) private var displayScale
  @Environment(\.horizontalSizeClass) private var widthClass
  @Environment(\.plateRendersSynchronously) private var synchronous
  @Namespace private var serving
  @Environment(\.preparationPlanner) private var planner
  @State private var plan: MakeItPlan?
  @State private var nextPlan: (MakeItPlan, DrinkPreparation)?
  @State private var preparation: DrinkPreparation?
  /// The `artZoom` `preparation` was drawn for.
  @State private var preparedZoom: CGFloat = 0
  @State private var question: MadeDrinks.Question
  /// The running timer and its step. Here, not in the step, so it keeps counting while iPhone Duo
  /// opens or closes and the page is laid out again.
  @State private var timer: (step: Int, end: Date)?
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
  @Environment(\.reviewPrompt) private var reviewPrompt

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
    _question = State(initialValue: madeDrinks.question(for: recipe.id))
  }

  private struct PlanKey: Equatable {
    let recipe: Recipe
    let style: PlateArtStyle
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
    let style = Appearance.shared.current.plate
    let animate = !session.isFinished
    let request =
      animate
      ? RecipePlates.request(
        plan?.plate ?? RecipePlates.spec(recipe), slot: .centered, style: style,
        size: MakeItScene.plateSize, scale: displayScale * artZoom) : nil
    let quantities = RecipeQuantities(recipe, servings: servings, volumeUnit: volumeUnit)
    let steps = StepText.parts(recipe, quantities: quantities)
    let art = synchronous ? request.flatMap(DrinkPreparation.init) : preparation
    GeometryReader { proxy in
      // iPad: read from further away, with room for larger words and a wider page of them.
      let isLarge = min(proxy.pageSize.width, proxy.pageSize.height) >= 800
      // A small page (iPhone Duo closed, on its side) gives the words the larger half.
      let spread = Spread(
        size: proxy.pageSize, crease: proxy.crease,
        // Done has little left to say: the drink takes the room.
        fraction: proxy.size.width < 700 ? 0.4 : session.isFinished && isLarge ? 0.58 : 0.48,
        stacksWhenTall: true)
      // The drink on one page, the words and every control on the other. On an iPhone Duo stood on
      // the counter: the drink on the upright half, Next on the half lying flat.
      SpreadView(spread: spread) {
        stage(session, art: art)
      } second: {
        VStack(spacing: 0) {
          if !session.isFinished { topBar(session) }
          Group {
            if session.isFinished {
              if spread == .single { finish } else { facingPage { verdict(isLarge: isLarge) } }
            } else if isGathering {
              beforeYouStart(quantities, showsDrink: spread == .single)
            } else if let step = session.currentStep {
              MakeItStep(
                recipe: recipe, index: step, parts: steps[step], plan: plan,
                serving: serving, preparation: art,
                next: steps.indices.contains(step + 1) ? StepText.plain(steps[step + 1]) : nil,
                quantities: quantities, timerEnd: timerEnd(step), showsScene: spread == .single
              )
              .id(step)
              .transition(animate ? .identity : .opacity)
              .contentShape(.rect)
              .onTapGesture { advance(session) }
            }
          }
          .frame(maxHeight: .infinity)
          bottomBar(session)
        }
        .dynamicTypeSize((isLarge ? .xxxLarge : .xSmall)...DynamicTypeSize.accessibility5)
        .frame(maxWidth: spread == .single ? .infinity : isLarge ? 800 : Self.pageWidth)
      }
    }
    .background(Color.dsBackground)
    // Prepare once while gathering. Back, replay and step changes reuse the same print.
    .task(id: request) {
      // Redrawn for a new style, or larger once there's a page for it.
      guard !synchronous, let request, preparation?.style != style || preparedZoom < artZoom
      else { return }
      let zoom = artZoom
      let art = await Task.detached {
        // Rasterize the tool set off the main thread before the first moving frame.
        _ = style.tools
        return DrinkPreparation(request)
      }.value
      guard !Task.isCancelled else { return }
      preparation = art
      preparedZoom = zoom
    }
    .task(id: animate ? PlanKey(recipe: recipe, style: style) : nil) {
      guard animate, !synchronous, plan == nil, let planner,
        let resolved = await planner.plan(for: recipe),
        !Task.isCancelled
      else { return }
      let request = RecipePlates.request(
        resolved.plate, slot: .centered, style: style,
        size: MakeItScene.plateSize, scale: displayScale * artZoom)
      guard let art = await Task.detached(operation: { DrinkPreparation(request) }).value,
        !Task.isCancelled
      else { return }
      // Never swap a running animation or change an active timer.
      let playing =
        self.session.currentStep.map {
          DrinkStep(recipe, index: $0, preparation: plan?.method, style: style).hasAction
        } ?? false
      if isGathering || preparation == nil || !playing {
        plan = resolved
        preparation = art
      } else {
        nextPlan = (resolved, art)
      }
    }
    .onChange(of: style) { _, _ in nextPlan = nil }
    .onChange(of: session.currentStep) { _, _ in
      if let nextPlan, nextPlan.1.style == style {
        (plan, preparation) = nextPlan
        self.nextPlan = nil
      }
    }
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

  // MARK: Two pages

  /// The widest a page of words and buttons gets.
  private static let pageWidth: CGFloat = 640

  /// How much larger the drink's art is drawn than on a phone.
  private var artZoom: CGFloat { widthClass == .regular ? 2 : 1 }

  private func timerEnd(_ step: Int) -> Binding<Date?> {
    Binding {
      timer?.step == step ? timer?.end : nil
    } set: { end in
      timer = end.map { (step, $0) }
    }
  }

  /// The drink's page: its glass before you start, then each step's action, then the drink made,
  /// as large as the page allows.
  private func stage(_ session: MakeItSession, art: DrinkPreparation?) -> some View {
    GeometryReader { page in
      let size = MakeItScene.plateSize
      let zoom = min(
        3,
        max(
          0.5, min(page.size.width / (size.width * 1.35), page.size.height / (size.height * 1.12))))
      Group {
        if let step = session.currentStep, !isGathering, !session.isFinished {
          MakeItScene(
            recipe: recipe, index: step, timerEnd: timerEnd(step).wrappedValue, preparation: art,
            plan: plan, zoom: zoom
          )
          .id(step)
          .transition(.identity)
        } else {
          drinkArtwork
            .frame(width: size.width * zoom, height: size.height * zoom)
            // Before you start, the bottles behind it are the point.
            .scaleEffect(session.isFinished ? 1 : 0.72, anchor: .bottom)
            .background(alignment: .top) {
              if !session.isFinished {
                MakeItShelf(recipe: recipe, zoom: zoom)
                  .frame(width: page.size.width)
                  .padding(.top, 35 * zoom)
              }
            }
            .accessibilityHidden(true)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  /// Centred in its page, scrolling once it doesn't fit (a flat half of iPhone Duo, large text).
  private func facingPage(@ViewBuilder _ content: () -> some View) -> some View {
    let content = content()
    return ViewThatFits(in: .vertical) {
      content.frame(maxHeight: .infinity)
      ScrollView { content }.scrollIndicators(.hidden)
    }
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
        GlassIconButton(
          String(localized: "Leave", comment: "Make it: close the screen"),
          systemImage: "chevron.down"
        ) { dismiss() }
        .accessibilityIdentifier("makeit.leave")
        VStack(alignment: .leading, spacing: 1) {
          Text(recipe.shownName()).textStyle(.label).foregroundStyle(.textPrimary).lineLimit(1)
          Text(
            isGathering
              ? String(localized: "Before you start", comment: "Make it: checklist before step 1")
              : String(localized: "Step \(session.completedSteps + 1) of \(session.stepCount)")
          )
          .textStyle(.meta).foregroundStyle(.textSecondary)
          .contentTransition(.numericText())
          .lineLimit(1)
          .minimumScaleFactor(0.7)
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
    // One row, like the bottom bar: larger, it takes the step's room and the servings lose words.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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
          Text("\(count) drinks").tag(count)
        }
      }
      Picker("Units", selection: $volumeUnit) {
        ForEach(VolumeUnit.allCases, id: \.self) { Text(verbatim: $0.title).tag($0) }
      }
    } label: {
      Text("\(servings) drinks · \(volumeUnit.title)", comment: "Make it: servings · ml/oz")
        .textStyle(.label)
        .foregroundStyle(.textPrimary)
        .contentTransition(.numericText())
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, Theme.Space.l)
        .frame(height: Theme.Size.control)
        .glassControl()
    }
    .accessibilityLabel("Servings and units")
    .accessibilityValue(
      Text("\(servings) drinks, \(volumeUnit.title)", comment: "Servings, then ml/oz")
    )
    .accessibilityIdentifier("makeit.servings")
  }

  // MARK: Before you start

  @ViewBuilder private var drinkArtwork: some View {
    if let plan {
      PlateArtView(spec: plan.plate, slot: .centered, style: Appearance.shared.current.plate)
    } else {
      ArtworkView(.recipeCentered(recipe))
    }
  }

  @ViewBuilder private func beforeYouStart(
    _ quantities: RecipeQuantities, showsDrink: Bool
  ) -> some View {
    if showsDrink {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          drinkArtwork
            .frame(width: 158, height: 156)
            .frame(maxWidth: .infinity)
            .padding(.top, 48)
            .background(alignment: .top) { MakeItShelf(recipe: recipe) }
            .accessibilityHidden(true)
            .padding(.horizontal, Theme.Space.textInset)
            .padding(.top, Theme.Space.xl)
          checklist(quantities)
        }
      }
      .scrollIndicators(.hidden)
    } else {
      facingPage { checklist(quantities) }
    }
  }

  /// The glass, the ice and everything to put on the counter.
  private func checklist(_ quantities: RecipeQuantities) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.xxl) {
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(RecipeDetailText.glass(recipe.glass))
          .textStyle(.ingredient).foregroundStyle(.textPrimary)
        Text(RecipeDetailText.ice(recipe.ice))
          .textStyle(.meta).foregroundStyle(.textSecondary)
      }
      group(
        String(localized: "Pour", comment: "Make it checklist heading over the ingredients"),
        recipe.mixIngredients, quantities)
      if !recipe.garnishes.isEmpty {
        group(
          String(localized: "Garnish", comment: "Make it checklist heading over the garnishes"),
          recipe.garnishes, quantities)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.xxl)
    .padding(.bottom, Theme.Space.xl)
  }

  private func group(
    _ title: String, _ ingredients: [RecipeIngredient], _ quantities: RecipeQuantities
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(title).textStyle(.eyebrow).foregroundStyle(.accent)
        .accessibilityAddTraits(.isHeader)
        .padding(.bottom, Theme.Space.xs)
      ForEach(Array(ingredients.enumerated()), id: \.offset) { index, ingredient in
        let q = quantities[ingredient]
        IngredientRow(
          ingredient.shownName(), quantity: q.quantity, unit: q.unit,
          note: RecipeDetailText.note(ingredient, quantity: q),
          showsDivider: index < ingredients.count - 1)
      }
    }
  }

  // MARK: Finish

  private var finish: some View {
    VStack(spacing: Theme.Space.xl) {
      Spacer(minLength: Theme.Space.l)
      drinkArtwork
        .frame(
          width: note == nil ? MakeItScene.plateSize.width : 110,
          height: note == nil ? MakeItScene.plateSize.height : 128
        )
        .matchedGeometryEffect(id: recipe.steps.count - 1, in: serving, properties: .position)
        .accessibilityHidden(true)
      verdict()
      Spacer(minLength: Theme.Space.l)
    }
    .frame(maxWidth: .infinity)
    .transition(.opacity)
  }

  /// "Again · Fine · Not for me"; without their icons where the three don't fit on a row.
  private func feedbackChips(icons: Bool) -> some View {
    ForEach(MadeDrinks.Feedback.allCases, id: \.self) { option in
      TagChip(
        option.title, systemImage: icons ? option.systemImage : nil,
        isSelected: question.answer == option
      ) {
        choose(option)
      }
      .accessibilityIdentifier("makeit.feedback.\(option.rawValue)")
    }
  }

  /// The drink's name, how it was, and a note.
  private func verdict(isLarge: Bool = false) -> some View {
    VStack(spacing: Theme.Space.xl) {
      VStack(spacing: Theme.Space.s) {
        Text(recipe.shownName()).textStyle(isLarge ? .displayLarge : .display).foregroundStyle(
          .textPrimary
        )
        .multilineTextAlignment(.center)
        Text("Made. Cheers.").textStyle(.lede).foregroundStyle(.textSecondary)
      }
      .accessibilityElement(children: .combine)
      VStack(spacing: Theme.Space.m) {
        Text("How was it?").textStyle(.eyebrow).foregroundStyle(.textTertiary)
        ViewThatFits(in: .horizontal) {
          HStack(spacing: Theme.Space.s) { feedbackChips(icons: true).fixedSize() }
          HStack(spacing: Theme.Space.s) { feedbackChips(icons: false) }
        }
        // Three across: past this they lose their words.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        if question.answer == .again, favorites?.contains(recipe.id) == true {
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
    }
    .frame(maxWidth: .infinity)
    .padding(.horizontal, Theme.Space.gutter)
    .sensoryFeedback(.selection, trigger: question.answer)
    .transition(.opacity)
  }

  /// Records the feedback, or takes it back; "Again" makes the drink a favorite.
  private func choose(_ option: MadeDrinks.Feedback) {
    withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
      question.tap(option)
    }
    let answer = question.answer
    madeDrinks.setFeedback(question.recorded, for: recipe.id)
    // A drink they'd make again is the happy moment to ask for a rating (#186). After the
    // thumbs-up settles, not over it.
    reviewPrompt?.askIfReady(after: answer, drinksMade: madeDrinks.totalMade) {
      Task {
        try? await Task.sleep(for: .seconds(1))
        await ReviewRequest.show()
      }
    }
    guard let favorites else { return }
    if answer == .again, !favorites.contains(recipe.id) {
      favorites.add(recipe.id)
      againAddedFavorite = true
    } else if answer != .again, againAddedFavorite {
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
        GlassIconButton(
          String(localized: "Previous step"), systemImage: "chevron.backward", size: 58
        ) {
          withAnimation(animation) {
            if session.completedSteps == 0 { isGathering = true } else { center.back() }
          }
        }
        .keyboardShortcut(.leftArrow, modifiers: [])
        .accessibilityIdentifier("makeit.back")
      }
      if session.isFinished && library != nil && note == nil {
        Button("Add a note", systemImage: "square.and.pencil") {
          withAnimation(animation) { note = "" }
        }
        .buttonStyle(.secondaryAction)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityIdentifier("makeit.add-note")
      }
      Button {
        withAnimation(animation) { primaryAction(session) }
      } label: {
        Label(primaryTitle(session), systemImage: primaryIcon(session))
      }
      .buttonStyle(.primaryAction)
      .keyboardShortcut(note == nil ? KeyboardShortcut(.rightArrow, modifiers: []) : nil)
      .accessibilityIdentifier("makeit.primary")
    }
    // Two buttons on one row: at the largest sizes they'd wrap letter by letter, off the screen.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.top, Theme.Space.m)
    .padding(.bottom, Theme.Space.s)
  }

  private func primaryTitle(_ session: MakeItSession) -> String {
    if session.isFinished { return String(localized: "Done", comment: "Make it: drink made") }
    if isGathering { return String(localized: "Start", comment: "Make it: go to step 1") }
    return session.completedSteps == session.stepCount - 1
      ? String(localized: "Finish", comment: "Make it: after the last step")
      : String(localized: "Next", comment: "Make it: go to the next step")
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
  let plan: MakeItPlan?
  let serving: Namespace.ID
  let preparation: DrinkPreparation?
  /// The next step in plain words, shown dimmed.
  let next: String?
  let quantities: RecipeQuantities
  @Binding var timerEnd: Date?
  /// `false` when the drink has a page of its own opposite this one.
  var showsScene = true
  /// The step's page is wide enough to read from across the kitchen.
  @State private var isWide = false
  /// Short enough that a large step would push its timer off the page.
  @State private var isShort = false

  var body: some View {
    Group {
      if showsScene {
        withScene
      } else {
        ViewThatFits(in: .vertical) {
          content().frame(maxHeight: .infinity)
          // A short page (the flat half of iPhone Duo): the step first, then what's next.
          content(showsNext: false).frame(maxHeight: .infinity)
          ScrollView { content(showsNext: false) }.scrollIndicators(.hidden)
        }
        .onGeometryChange(for: Bool.self) {
          $0.size.width > 480 && $0.size.height > 440
        } action: {
          isWide = $0
        }
        .onGeometryChange(for: Bool.self) {
          $0.size.height < 300
        } action: {
          isShort = $0
        }
      }
    }
    .accessibilityElement(children: .contain)
  }

  private var withScene: some View {
    ViewThatFits(in: .vertical) {
      // Give the instructions their full height. A long step can still fit a smaller
      // demonstration before moving it beside the step number.
      ForEach([1, 0.9, 0.8, 0.7, 0.57], id: \.self) { (zoom: CGFloat) in
        VStack(spacing: 0) {
          MakeItScene(
            recipe: recipe, index: index, timerEnd: timerEnd, preparation: preparation, plan: plan,
            zoom: zoom
          )
          .matchedGeometryEffect(id: index, in: serving, properties: .position)
          .padding(.top, Theme.Space.m)
          content()
        }
      }
      // A long pour list can already need scrolling. Keep the demonstration
      // beside the number so the first quantities stay above the fold.
      content(compactScene: true).frame(maxHeight: .infinity)
      ScrollView { content(compactScene: true) }.scrollIndicators(.hidden)
    }
  }

  /// The ingredients this step pours, first mentions only.
  private var pours: [Int] {
    parts.compactMap { if case .ingredient(_, let pour?) = $0 { pour.ingredient } else { nil } }
  }

  /// More than three pours read better as a list than as one long sentence (Zombie, step 1).
  private var listsPours: Bool { pours.count > 3 }

  private func content(compactScene: Bool = false, showsNext: Bool = true) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Spacer(minLength: compactScene ? 0 : Theme.Space.l)
      HStack(alignment: .bottom, spacing: 0) {
        Text("\(index + 1)")
          .textStyle(.stepNumber)
          .foregroundStyle(.accent)
          .padding(.bottom, Theme.Space.s)
          .accessibilityHidden(true)
        if compactScene {
          Spacer()
          MakeItScene(
            recipe: recipe, index: index, timerEnd: timerEnd, preparation: preparation, plan: plan
          )
          .frame(width: 360)
          .scaleEffect(0.5)
          .frame(width: 180, height: 128)
          Spacer()
        }
      }
      InlineStepText(
        parts: listsPours ? parts.withoutPours : parts,
        size: listsPours ? TextStyle.step.size : textSize
      )
      .foregroundStyle(Color.textPrimary)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityLabel("Step \(index + 1). \(StepText.plain(parts))")
      if listsPours { pourList.padding(.top, Theme.Space.l) }
      if let seconds = StepTimer.seconds(recipe, step: index, method: plan?.method) {
        StepTimer(seconds: seconds, end: $timerEnd).padding(.top, Theme.Space.xl)
      }
      Spacer(minLength: showsNext ? Theme.Space.xxl : 0)
      if let next, showsNext {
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
        let q = quantities[ingredient]
        IngredientRow(
          ingredient.shownName(), quantity: q.quantity, unit: q.unit,
          showsDivider: n < pours.count - 1)
      }
    }
  }

  /// Short steps get bigger: "Stir gently." fills the space a long step would.
  private var textSize: CGFloat {
    let length = StepText.plain(parts).count
    let size: CGFloat = length < 40 ? 38 : length < 90 ? 32 : 26
    return isWide ? size * 1.4 : isShort ? min(size, 27) : size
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
  @Binding var end: Date?

  /// The step's own figure ("about 20–30 seconds" → 20), else 20 s for stirring, 12 for shaking.
  static func seconds(_ recipe: Recipe, step: Int, method: PreparationMethod? = nil) -> Int? {
    let text = recipe.plainTextSteps[step].lowercased()
    let action = method?.steps[step] ?? PreparationInstruction(text)
    guard (recipe.technique == .shake && action.shake) || (recipe.technique == .stir && action.stir)
    else { return nil }
    if text.contains("two minutes") { return 120 }
    if text.contains("ten seconds") { return 10 }
    if text.contains("another minute") { return 60 }
    if let match = text.firstMatch(of: /(\d+)(?:\s*[–-]\s*\d+)?\s*(?:seconds?|secs?|s)\b/),
      let value = Int(match.1)
    {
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
          remaining.map {
            $0 == 0 ? String(localized: "Done", comment: "Step timer: the time is up") : "\($0) s"
          } ?? String(localized: "\(seconds) s timer", comment: "Step timer button, in seconds"),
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

#if DEBUG || AUTOMATION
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
#endif
