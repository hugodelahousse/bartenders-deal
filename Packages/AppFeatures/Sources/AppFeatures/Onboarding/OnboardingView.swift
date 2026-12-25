import CatalogKit
import RecipeKit
import SwiftUI

/// The first-run onboarding (#157, direction A · Shelf): welcome, your shelf, drinks you love,
/// then Recipes, already full of what the bar makes. About a minute; every step skips.
///
/// - Welcome: what the app does, in a line. Skip ends it.
/// - Your shelf: starter kits and big bottle tiles by shelf, with "N drinks you can make" rising
///   as you tap. Skip moves on.
/// - Drinks you love: hearts on well-known drinks, the same signal Explore learns from
///   (journey 6). Skip ends it.
struct OnboardingView: View {
  enum Step: Hashable { case bar, taste }

  let model: OnboardingModel
  let finish: () -> Void
  @State private var path: [Step]

  /// - Parameter step: open on a later step (routes); back still works.
  init(model: OnboardingModel, step: Step? = nil, finish: @escaping () -> Void) {
    self.model = model
    self.finish = finish
    _path = State(initialValue: step == .taste ? [.bar, .taste] : step.map { [$0] } ?? [])
  }

  var body: some View {
    NavigationStack(path: $path) {
      OnboardingWelcome(model: model, start: { path.append(.bar) }, skip: finish)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Step.self) { step in
          Group {
            switch step {
            case .bar:
              OnboardingBar(model: model, back: back) { path.append(.taste) }
            case .taste:
              OnboardingTaste(model: model, back: back, done: finish)
            }
          }
          .toolbar(.hidden, for: .navigationBar)
        }
    }
    .background(Color.dsBackground)
  }

  private func back() { _ = path.popLast() }

  /// Three tiles across on a phone; as many as fit with more room, or on half of a small screen.
  static func columns(_ width: CGFloat, isRegular: Bool) -> [GridItem] {
    if width < 360 || isRegular {
      return [GridItem(.adaptive(minimum: width < 480 ? 104 : 132), spacing: Theme.Space.s)]
    }
    return Array(repeating: GridItem(.flexible(), spacing: Theme.Space.s), count: 3)
  }

}

// MARK: - Welcome

struct OnboardingWelcome: View {
  let model: OnboardingModel
  var start: () -> Void = {}
  var skip: () -> Void = {}
  private let trio: [RecipeID] = ["iba.daiquiri", "common.gin-and-tonic", "iba.old-fashioned"]

  var body: some View {
    GeometryReader { proxy in
      let spread = Spread(
        size: proxy.pageSize, crease: proxy.crease, fraction: 0.5, stacksWhenTall: true)
      SpreadView(spread: spread) {
        GeometryReader { page in
          drinks
            .scaleEffect(min(1.9, page.size.width / 340, page.size.height / 360))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      } second: {
        VStack(alignment: .leading, spacing: 0) {
          if spread == .single { OnboardingHeader(skip: skip) }
          if spread == .single {
            // Smaller on a short screen (a closed iPhone Duo): the headline needs its two lines.
            let scale = min(1, max(0.6, (proxy.pageSize.height - 390) / Self.drinksHeight))
            drinks
              .scaleEffect(scale)
              .frame(height: Self.drinksHeight * scale)
              .padding(.top, Theme.Space.xl)
          }
          Spacer(minLength: Theme.Space.xl)
          VStack(alignment: .leading, spacing: 0) {
            words
            OnboardingFooter(
              title: String(localized: "Stock my bar", comment: "Onboarding welcome button"),
              id: "onboarding.start", action: start)
          }
          .frame(maxWidth: spread == .single ? .infinity : Theme.Size.readableWidth)
          if spread != .single { Spacer(minLength: Theme.Space.xl) }
        }
      }
      .overlay(alignment: .top) {
        if spread != .single { OnboardingHeader(skip: skip) }
      }
    }
    // One screen that doesn't scroll: larger than this, the words get cut off.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .background(Color.dsBackground)
  }

  /// Three drinks, two behind and a Gin & Tonic lower in front of them (a "vv / v"): what the app
  /// is about, before a word of it.
  private static let drinksHeight: CGFloat = 330

  private var drinks: some View {
    ZStack {
      ForEach(Array(trio.enumerated()), id: \.offset) { index, id in
        if let recipe = model.recipe(id) {
          let front = index == 1
          ArtworkView(.recipeCentered(recipe))
            .frame(width: front ? 150 : 140, height: front ? 250 : 200)
            .offset(x: front ? 0 : (index == 0 ? -80 : 80), y: front ? 30 : -40)
            .zIndex(front ? 1 : 0)
        }
      }
    }
    .frame(maxWidth: .infinity)
    .frame(height: Self.drinksHeight)
    .accessibilityHidden(true)
  }

  private var words: some View {
    VStack(alignment: .leading, spacing: Theme.Space.l) {
      Text("What can I make tonight?")
        .textStyle(.displayLarge)
        .minimumScaleFactor(0.6)
        .foregroundStyle(.textPrimary)
        .accessibilityAddTraits(.isHeader)
      Text("Tell us what's on your shelf. We'll show you what to pour.")
        .textStyle(.body)
        .foregroundStyle(.textSecondary)
    }
    .padding(.horizontal, Theme.Space.textInset)
  }
}

// MARK: - Your shelf

struct OnboardingBar: View {
  @Bindable var model: OnboardingModel
  var back: (() -> Void)?
  var next: () -> Void = {}
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.horizontalSizeClass) private var widthClass

  var body: some View {
    OnboardingPage(
      step: 0, back: back, skip: next, count: model.canMake,
      action: String(localized: "Next", comment: "Onboarding button: to the next step"),
      actionID: "onboarding.next", perform: next
    ) { isSplit in
      Text("Your shelf")
        .textStyle(.display)
        .foregroundStyle(.textPrimary)
        .accessibilityAddTraits(.isHeader)
        .padding(.horizontal, Theme.Space.xs)
      kits(wrap: isSplit)
    } content: { width in
      let columns = OnboardingView.columns(width, isRegular: widthClass == .regular)
      ForEach(OnboardingModel.shelves, id: \.title) { shelf in
        self.shelf(shelf.title, keys: shelf.keys, columns: columns)
      }
      if model.showsAllBottles {
        ForEach(model.moreShelves, id: \.title) { shelf in
          self.shelf(shelf.title, keys: shelf.keys, columns: columns)
        }
      } else {
        Button("More bottles") {
          withAnimation(motion(Theme.Motion.standard)) { model.showsAllBottles = true }
        }
        .buttonStyle(.textAction)
        .padding(.horizontal, Theme.Space.xs)
        .accessibilityIdentifier("onboarding.more")
      }
    }
    .task(id: Appearance.shared.current) {
      let style = Appearance.shared.current
      let keys = OnboardingModel.shelves.flatMap(\.keys)
      CatalogArt.prefetch(keys.compactMap(model.item), height: Self.artHeight, style: style)
    }
  }

  static let artHeight: CGFloat = 92

  private func motion(_ animation: Animation) -> Animation {
    Theme.Motion.resolve(animation, reduceMotion: reduceMotion)
  }

  /// One row that scrolls sideways, or as many as they need on a page of their own.
  @ViewBuilder private func kits(wrap: Bool) -> some View {
    if wrap {
      WrappingRow { kitChips }
    } else {
      ScrollView(.horizontal) {
        HStack(spacing: Theme.Space.s) { kitChips }
          .padding(.horizontal, Theme.Space.gutter)
      }
      .fadesAtListEdge()
      .scrollIndicators(.hidden)
      .padding(.horizontal, -Theme.Space.gutter)
    }
  }

  private var kitChips: some View {
    ForEach(StarterKit.all) { kit in
      let on = model.has(kit)
      Button {
        withAnimation(motion(Theme.Motion.snappy)) { model.toggle(kit) }
      } label: {
        Label(kit.title, systemImage: on ? "checkmark" : "plus")
          .textStyle(.label)
          .foregroundStyle(on ? Color.onSelection : Color.textPrimary)
          .lineLimit(1)
          .fixedSize()
          .padding(.horizontal, Theme.Space.l)
          .frame(minHeight: Theme.Size.control)
          .background { if on { Capsule().fill(Color.selection) } }
          .glassControl()
      }
      .buttonStyle(.plain)
      .accessibilityLabel(kit.title)
      .accessibilityHint(kit.keys.map(model.bar.name).sorted().joined(separator: ", "))
      .accessibilityAddTraits(on ? .isSelected : [])
      .accessibilityIdentifier("onboarding.kit.\(kit.name)")
    }
  }

  private func shelf(
    _ title: String, keys: [IngredientKey], columns: [GridItem]
  ) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.l) {
      SectionHeader(title)
        .padding(.horizontal, Theme.Space.xs)
        .padding(.top, Theme.Space.s)
      LazyVGrid(columns: columns, spacing: Theme.Space.s) {
        ForEach(keys, id: \.self) { tile($0) }
      }
    }
  }

  private func tile(_ key: IngredientKey) -> some View {
    let on = model.bar.contains(key)
    let shape = RoundedRectangle(cornerRadius: Theme.Radius.compactCard, style: .continuous)
    return Button {
      withAnimation(motion(Theme.Motion.snappy)) { model.bar.toggle(key) }
    } label: {
      VStack(spacing: Theme.Space.xs) {
        Group {
          if let item = model.item(key) {
            CatalogThumbnailView(item: item, height: Self.artHeight)
          } else {
            Image(systemName: "basket")
              .font(.title)
              .foregroundStyle(Color.textSecondary)
              .frame(height: Self.artHeight)
          }
        }
        .opacity(on ? 1 : 0.45)
        Text(model.bar.name(key))
          .textStyle(.meta)
          .foregroundStyle(on ? Color.textPrimary : Color.textSecondary)
          .lineLimit(1)
          .minimumScaleFactor(0.75)
      }
      .padding(.vertical, Theme.Space.m)
      .padding(.horizontal, Theme.Space.xs)
      .frame(maxWidth: .infinity)
      .background { shape.fill(on ? Color.dsSurface : Color.clear) }
      .overlay {
        shape.strokeBorder(on ? Color.accent : Color.hairline, lineWidth: on ? 1.5 : 0.5)
      }
      .overlay(alignment: .topTrailing) {
        if on {
          Image(systemName: "checkmark.circle.fill")
            .foregroundStyle(.accent)
            .padding(Theme.Space.s)
        }
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(model.bar.name(key))
    .accessibilityAddTraits(on ? .isSelected : [])
    .accessibilityIdentifier("onboarding.bottle.\(key.rawValue)")
  }
}

// MARK: - Drinks you love

struct OnboardingTaste: View {
  let model: OnboardingModel
  var back: (() -> Void)?
  var done: () -> Void = {}
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.horizontalSizeClass) private var widthClass

  var body: some View {
    OnboardingPage(
      step: 1, back: back, skip: done,
      action: String(localized: "Show me drinks", comment: "Onboarding's last button"),
      actionID: "onboarding.finish",
      perform: done
    ) { _ in
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        Text("Drinks you love")
          .textStyle(.display)
          .foregroundStyle(.textPrimary)
          .accessibilityAddTraits(.isHeader)
        tasteLine
      }
      .padding(.horizontal, Theme.Space.xs)
    } content: { width in
      // A dozen drinks: larger ones fill an iPad's page.
      let isLarge = width >= 700
      let columns =
        isLarge
        ? [GridItem(.adaptive(minimum: 190), spacing: Theme.Space.l)]
        : OnboardingView.columns(width, isRegular: widthClass == .regular)
      LazyVGrid(columns: columns, spacing: isLarge ? Theme.Space.xxl : Theme.Space.l) {
        ForEach(model.starters) { drink($0, height: isLarge ? 170 : 110) }
      }
    }
  }

  @ViewBuilder private var tasteLine: some View {
    if let taste = model.taste {
      HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
        Text("Your taste").textStyle(.eyebrow).foregroundStyle(.textSecondary)
        Text(taste).textStyle(.label).foregroundStyle(.accent)
          .contentTransition(.opacity)
      }
      .accessibilityElement(children: .combine)
    } else {
      Text("Heart a few. They start your favorites.")
        .textStyle(.body)
        .foregroundStyle(.textSecondary)
    }
  }

  private func drink(_ recipe: Recipe, height: CGFloat) -> some View {
    let on = model.favorites.contains(recipe.id)
    return Button {
      withAnimation(Theme.Motion.resolve(Theme.Motion.snappy, reduceMotion: reduceMotion)) {
        model.favorites.toggle(recipe.id)
      }
    } label: {
      VStack(spacing: Theme.Space.xs) {
        ArtworkView(.recipeCentered(recipe))
          .frame(height: height)
          .overlay(alignment: .topTrailing) {
            Image(systemName: on ? "heart.fill" : "heart")
              .font(.body.weight(.semibold))
              .foregroundStyle(on ? Color.accent : Color.textTertiary)
              .contentTransition(.symbolEffect(.replace))
          }
        Text(recipe.shownName())
          .textStyle(.meta)
          .foregroundStyle(on ? Color.textPrimary : Color.textSecondary)
          .lineLimit(1)
          .minimumScaleFactor(0.75)
        Text(model.words(recipe.id))
          .textStyle(.caption)
          .foregroundStyle(.textTertiary)
          .lineLimit(1)
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(recipe.shownName())
    .accessibilityValue(model.words(recipe.id))
    .accessibilityAddTraits(on ? .isSelected : [])
    .accessibilityHint("Adds it to your favorites")
    .accessibilityIdentifier("onboarding.love.\(recipe.id)")
  }
}

// MARK: - Pieces

/// A step after the welcome: what it asks, then a long grid to pick from.
///
/// One scrolling page on a phone. Where there's room for two (iPad in landscape, iPhone Duo open
/// as a book or closed on its side) the question and the button stay put on the first, and only the
/// grid scrolls, over the full height of the second.
private struct OnboardingPage<Lead: View, Content: View>: View {
  let step: Int
  let back: (() -> Void)?
  let skip: () -> Void
  var count: Int?
  let action: String
  let actionID: String
  let perform: () -> Void
  /// The title and what goes with it; `true` when it has a page of its own.
  @ViewBuilder let lead: (Bool) -> Lead
  /// The grid, for a page this wide.
  @ViewBuilder let content: (CGFloat) -> Content

  var body: some View {
    GeometryReader { proxy in
      let spread = Spread(size: proxy.pageSize, crease: proxy.crease, fraction: 0.42)
      Group {
        if case .columns(let first, let gap) = spread {
          SpreadView(spread: spread) {
            VStack(spacing: 0) {
              header
              ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) { lead(true) }
                  .frame(maxWidth: .infinity, alignment: .leading)
                  .padding(.horizontal, Theme.Space.gutter)
                  .padding(.bottom, Theme.Space.l)
              }
              .scrollIndicators(.hidden)
              .scrollBounceBehavior(.basedOnSize)
              .safeAreaInset(edge: .bottom, spacing: 0) { footer }
            }
          } second: {
            grid(proxy.size.width - first - gap).contentMargins(
              .top, Theme.Space.m, for: .scrollContent)
          }
        } else {
          grid(proxy.size.width) { lead(false) }
            .safeAreaInset(edge: .top, spacing: 0) { header.background(Color.dsBackground) }
            .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        }
      }
    }
    .fadesChipRowsAtBar()
    .background(Color.dsBackground)
  }

  private var header: some View { OnboardingHeader(step: step, back: back, skip: skip) }

  private var footer: some View {
    OnboardingFooter(count: count, title: action, id: actionID, action: perform)
  }

  private func grid(
    _ width: CGFloat, @ViewBuilder lead: () -> some View = { EmptyView() }
  ) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.l) {
        lead()
        content(width)
      }
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.l)
    }
    .scrollIndicators(.hidden)
  }
}

/// Back (on later steps), where you are, and Skip.
private struct OnboardingHeader: View {
  var step: Int?
  var back: (() -> Void)?
  var skip: () -> Void

  var body: some View {
    HStack(spacing: Theme.Space.m) {
      if let back {
        GlassIconButton(
          String(localized: "Back"), systemImage: "chevron.left", size: 36, action: back)
      }
      if let step { StepDots(step: step, count: 2) }
      Spacer()
      Button("Skip", action: skip)
        .buttonStyle(.textAction)
        .accessibilityIdentifier("onboarding.skip")
    }
    .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
    .frame(height: Theme.Size.iconButton)
  }
}

/// Where you are in the steps after the welcome, quietly.
private struct StepDots: View {
  let step: Int
  let count: Int

  var body: some View {
    HStack(spacing: 6) {
      ForEach(0..<count, id: \.self) { index in
        Capsule()
          .fill(index == step ? Color.textPrimary : Color.textTertiary)
          .frame(width: index == step ? 18 : 6, height: 6)
      }
    }
    .accessibilityElement()
    .accessibilityLabel("Step \(step + 1) of \(count)")
  }
}

/// The live payoff: "9 drinks you can make", the number inked twice.
struct MakeCount: View {
  let count: Int

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
      Text("\(count)")
        .textStyle(.stepNumber)
        .monospacedDigit()
        .foregroundStyle(.accent)
        .contentTransition(.numericText(value: Double(count)))
      // The number is drawn on its own, so the words can't share one string with it.
      Text(
        count == 1
          ? String(localized: "drink you can make", comment: "After a big number: one drink")
          : String(localized: "drinks you can make", comment: "After a big number: drinks")
      )
      .textStyle(.eyebrow)
      .foregroundStyle(.textSecondary)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("You can make \(count) drinks")
  }
}

/// The step's one primary action, with the live count above it on the bar step.
private struct OnboardingFooter: View {
  var count: Int?
  let title: String
  let id: String
  let action: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      if let count {
        MakeCount(count: count).padding(.horizontal, Theme.Space.xs)
      }
      Button(title, action: action).buttonStyle(.primaryAction).accessibilityIdentifier(id)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: Theme.Size.readableWidth)
        .frame(maxWidth: .infinity)
    }
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.top, Theme.Space.xxl)
    .padding(.bottom, Theme.Space.s)
    .background {
      LinearGradient(
        stops: [
          .init(color: .dsBackground.opacity(0), location: 0),
          .init(color: .dsBackground, location: 0.12),
        ],
        startPoint: .top, endPoint: .bottom
      )
      .ignoresSafeArea()
    }
  }
}

#if DEBUG || AUTOMATION
/// An onboarding step over fixture data, for routes: a bar and favorites that save nowhere.
struct OnboardingRoute: View {
  /// A new user who tapped "Starting out" and a couple of bottles.
  static let partWay = StarterKit.startingOut.keys.union(["campari", "sweet-vermouth"])

  @State private var model: OnboardingModel
  private let step: OnboardingView.Step?

  init(
    step: OnboardingView.Step? = nil, bar: Set<IngredientKey> = [], favorites: [RecipeID] = [],
    showsAll: Bool = false
  ) {
    let model = OnboardingModel(
      bar: MyBarModel(recipes: Fixtures.library.recipes, bar: bar),
      favorites: Fixtures.makeBook(favorites))
    model.showsAllBottles = showsAll
    _model = State(initialValue: model)
    self.step = step
  }

  var body: some View {
    OnboardingView(model: model, step: step) {}
  }
}
#endif
