import CatalogKit
import RecipeKit
import SwiftUI

// Issue #157, step 1: three directions for the first-run onboarding, as real screens so
// `scripts/shot` can render them for Hugo to pick from. Only the picked one gets built for real;
// the rest of this file goes.
//
// A · Shelf: welcome, then one scrolling wall of big bottles by shelf with starter kits on top,
//     then a grid of drinks to heart.
// B · Kits: no welcome. Pick one or more starter kits (two taps to a stocked bar), then
//     "this or that" pairs of drinks for taste.
// C · Deck: welcome, then one bottle at a time, biggest unlock first, "Got it" / "Don't have",
//     then the same one-at-a-time deck for drinks.

// MARK: - Shared

/// A one-tap starter bar.
struct StarterKit: Identifiable, Hashable {
  let name: String
  let contents: String
  let keys: Set<IngredientKey>
  var id: String { name }

  /// What someone who mixes now and then is likely to have: a few spirits, citrus, mixers.
  static let starting = StarterKit(
    name: "Starting out",
    contents: "Gin, vodka, rum, limes, lemons, sugar, soda, tonic, ginger beer",
    keys: [
      "gin", "vodka", "white-rum", "lime", "lemon", "sugar", "soda-water", "tonic-water",
      "ginger-beer",
    ])
  /// A stocked home bar, for people who mix a few evenings a week.
  static let homeBar = StarterKit(
    name: "Home bar",
    contents: "Gin, vodka, bourbon, rum, vermouths, triple sec, bitters, citrus, sugar, soda",
    keys: [
      "gin", "vodka", "bourbon", "white-rum", "sweet-vermouth", "dry-vermouth", "orange-liqueur",
      "angostura", "lemon", "lime", "orange", "sugar", "soda-water", "tonic-water", "mint", "eggs",
    ])
  static let bitter = StarterKit(
    name: "Bitter & stirred", contents: "Campari, both vermouths, rye, orange bitters",
    keys: ["campari", "sweet-vermouth", "dry-vermouth", "rye", "orange-bitters", "orange"])
  static let sours = StarterKit(
    name: "Sours & margaritas", contents: "Tequila, triple sec, limes, lemons, sugar, eggs",
    keys: ["tequila", "orange-liqueur", "lime", "lemon", "sugar", "eggs"])
  static let tiki = StarterKit(
    name: "Tiki", contents: "Two rums, limes, pineapple, orgeat, triple sec",
    keys: ["dark-rum", "white-rum", "lime", "pineapple-juice", "orgeat", "orange-liqueur"])

  static let all: [StarterKit] = [starting, homeBar, bitter, sours, tiki]
}

/// The onboarding's state: the bar being stocked and the drinks tapped.
@MainActor
@Observable
final class OnboardingState {
  let model: MyBarModel
  var loved: Set<RecipeID>

  init(
    recipes: [Recipe] = Fixtures.library.recipes, bar: Set<IngredientKey> = [],
    loved: Set<RecipeID> = []
  ) {
    model = MyBarModel(recipes: recipes, bar: bar)
    self.loved = loved
  }

  var canMake: Int { model.results.canMake.count }

  func has(_ kit: StarterKit) -> Bool { kit.keys.isSubset(of: model.bar) }

  func toggle(_ kit: StarterKit) {
    if has(kit) {
      let others = StarterKit.all.filter { $0 != kit && has($0) }.reduce(into: Set()) {
        $0.formUnion($1.keys)
      }
      model.bar.subtract(kit.keys.subtracting(others))
    } else {
      model.bar.formUnion(kit.keys)
    }
  }

  /// How many more drinks adding `keys` makes.
  func gain(_ keys: Set<IngredientKey>) -> Int {
    model.canMakeCount(model.bar.union(keys)) - canMake
  }

  func item(_ key: IngredientKey) -> CatalogItem? {
    IngredientArtworkIndex.forStyle(Appearance.shared.current).items[key]
  }

  func recipe(_ id: RecipeID) -> Recipe? { model.recipes.first { $0.id == id } }

  /// "Bitter · Boozy": a drink's taste in words.
  func words(_ id: RecipeID) -> String {
    (model.tastes[id]?.headline().map(\.title) ?? []).joined(separator: " · ")
  }

  /// What the hearted drinks say about you, in words; nil until something's tapped.
  var tasteSoFar: String? {
    guard !loved.isEmpty else { return nil }
    let signals = Dictionary(
      uniqueKeysWithValues: loved.map { ($0, [TasteProfile.Signal.loved]) })
    let profile = TasteProfile(signals: signals, tastes: model.tastes)
    let words = profile.taste?.headline().map(\.title) ?? []
    return words.isEmpty ? nil : words.joined(separator: " · ")
  }
}

/// The live payoff: "24 drinks you can make", the number big and inked twice.
struct MakeCount: View {
  let count: Int
  var compact = false

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
      Text("\(count)")
        .textStyle(compact ? .stepNumber : .displayLarge)
        .monospacedDigit()
        .foregroundStyle(.accent)
        .contentTransition(.numericText(value: Double(count)))
      Text(count == 1 ? "drink you can make" : "drinks you can make")
        .textStyle(.eyebrow)
        .foregroundStyle(.textSecondary)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("You can make \(count) drinks")
  }
}

/// Bottom bar: the live count over the step's one primary action.
struct OnboardingFooter: View {
  let count: Int?
  let title: String
  var action: () -> Void = {}

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      if let count { MakeCount(count: count, compact: true).padding(.horizontal, Theme.Space.xs) }
      Button(title, action: action).buttonStyle(.primaryAction)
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

/// "Skip" in the top corner of every step.
struct SkipButton: View {
  var title = "Skip"
  var body: some View {
    Button(title) {}.buttonStyle(.textAction)
  }
}

/// Step dots: where you are, quietly.
struct StepDots: View {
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
    .accessibilityHidden(true)
  }
}

private struct StepHeader: View {
  let step: Int
  let steps: Int
  var skip = "Skip"
  var body: some View {
    HStack {
      StepDots(step: step, count: steps)
      Spacer()
      SkipButton(title: skip)
    }
    .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
    .frame(height: Theme.Size.iconButton)
  }
}

// MARK: - A · Shelf

struct ShelfWelcome: View {
  let state: OnboardingState
  private let trio: [RecipeID] = ["iba.daiquiri", "iba.negroni", "iba.old-fashioned"]

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Spacer(); SkipButton()
      }
      .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
      .frame(height: Theme.Size.iconButton)
      HStack(alignment: .bottom, spacing: -28) {
        ForEach(Array(trio.enumerated()), id: \.offset) { index, id in
          if let recipe = state.recipe(id) {
            ArtworkView(.recipeCentered(recipe))
              .frame(width: index == 1 ? 160 : 120, height: index == 1 ? 250 : 190)
              .zIndex(index == 1 ? 1 : 0)
          }
        }
      }
      .frame(maxWidth: .infinity)
      .padding(.top, Theme.Space.section)
      Spacer(minLength: Theme.Space.xl)
      VStack(alignment: .leading, spacing: Theme.Space.l) {
        Text("What can I make tonight?")
          .textStyle(.displayLarge)
          .foregroundStyle(.textPrimary)
        Text("Tell us what's on your shelf. We'll show you what to pour.")
          .textStyle(.body)
          .foregroundStyle(.textSecondary)
      }
      .padding(.horizontal, Theme.Space.textInset)
      OnboardingFooter(count: nil, title: "Stock my bar")
    }
    .background(Color.dsBackground)
  }
}

struct ShelfBar: View {
  let state: OnboardingState
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  static let shelves: [(String, [IngredientKey])] = [
    (
      "Spirits",
      [
        "gin", "vodka", "white-rum", "dark-rum", "bourbon", "rye", "scotch", "tequila", "mezcal",
        "cognac",
      ]
    ),
    (
      "Bitter & vermouth",
      ["sweet-vermouth", "dry-vermouth", "campari", "aperol", "angostura", "orange-bitters"]
    ),
    (
      "Liqueurs",
      [
        "orange-liqueur", "maraschino", "coffee-liqueur", "green-chartreuse", "amaretto",
        "creme-de-cassis",
      ]
    ),
    ("Fresh", ["lemon", "lime", "orange", "mint", "eggs", "pineapple-juice"]),
    (
      "Sugar & mixers",
      ["sugar", "honey", "soda-water", "tonic-water", "ginger-beer", "sparkling-wine"]
    ),
  ]

  var body: some View {
    ZStack(alignment: .bottom) {
      ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
          Text("Your shelf")
            .textStyle(.display)
            .foregroundStyle(.textPrimary)
            .padding(.horizontal, Theme.Space.xs)
          kits
          ForEach(Self.shelves, id: \.0) { title, keys in
            SectionHeader(title).padding(.horizontal, Theme.Space.xs).padding(.top, Theme.Space.s)
            LazyVGrid(
              columns: Array(repeating: GridItem(.flexible(), spacing: Theme.Space.s), count: 3),
              spacing: Theme.Space.s
            ) {
              ForEach(keys, id: \.self) { tile($0) }
            }
          }
          Button("More bottles") {}.buttonStyle(.textAction).padding(.horizontal, Theme.Space.xs)
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.bottom, 200)
      }
      .safeAreaInset(edge: .top, spacing: 0) {
        StepHeader(step: 1, steps: 3).background(Color.dsBackground)
      }
      OnboardingFooter(count: state.canMake, title: "Next")
    }
    .background(Color.dsBackground)
  }

  private var kits: some View {
    ScrollView(.horizontal) {
      HStack(spacing: Theme.Space.s) {
        ForEach(StarterKit.all) { kit in
          let on = state.has(kit)
          Button {
            withAnimation(Theme.Motion.resolve(Theme.Motion.snappy, reduceMotion: reduceMotion)) {
              state.toggle(kit)
            }
          } label: {
            Label(kit.name, systemImage: on ? "checkmark" : "plus")
              .textStyle(.label)
              .foregroundStyle(on ? Color.onSelection : Color.textPrimary)
              .padding(.horizontal, Theme.Space.l)
              .frame(height: Theme.Size.control)
              .background { if on { Capsule().fill(Color.selection) } }
              .glassControl()
          }
          .buttonStyle(.plain)
        }
      }
      .padding(.horizontal, Theme.Space.gutter)
    }
    .scrollIndicators(.hidden)
    .padding(.horizontal, -Theme.Space.gutter)
  }

  private func tile(_ key: IngredientKey) -> some View {
    let on = state.model.contains(key)
    return Button {
      withAnimation(Theme.Motion.resolve(Theme.Motion.snappy, reduceMotion: reduceMotion)) {
        state.model.toggle(key)
      }
    } label: {
      VStack(spacing: Theme.Space.xs) {
        Group {
          if let item = state.item(key) {
            CatalogThumbnailView(item: item, height: 92)
          } else {
            Color.clear.frame(height: 92)
          }
        }
        .opacity(on ? 1 : 0.45)
        Text(state.model.name(key))
          .textStyle(.meta)
          .foregroundStyle(on ? Color.textPrimary : Color.textSecondary)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .padding(.vertical, Theme.Space.m)
      .frame(maxWidth: .infinity)
      .background {
        RoundedRectangle(cornerRadius: Theme.Radius.compactCard, style: .continuous)
          .fill(on ? Color.dsSurface : Color.clear)
      }
      .overlay {
        RoundedRectangle(cornerRadius: Theme.Radius.compactCard, style: .continuous)
          .strokeBorder(on ? Color.accent : Color.hairline, lineWidth: on ? 1.5 : 0.5)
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
    .accessibilityLabel(state.model.name(key))
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}

struct ShelfTaste: View {
  let state: OnboardingState

  var body: some View {
    ZStack(alignment: .bottom) {
      ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
          VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text("Drinks you love")
              .textStyle(.display)
              .foregroundStyle(.textPrimary)
            Text(
              state.tasteSoFar.map { "Your taste: \($0)" }
                ?? "Tap a few. We'll learn your taste."
            )
            .textStyle(.lede)
            .foregroundStyle(state.tasteSoFar == nil ? Color.textSecondary : Color.accent)
            .contentTransition(.opacity)
          }
          .padding(.horizontal, Theme.Space.xs)
          LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: Theme.Space.s), count: 3),
            spacing: Theme.Space.l
          ) {
            ForEach(Explore.starterIDs, id: \.self) { id in
              if let recipe = state.recipe(id) { drink(recipe) }
            }
          }
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.bottom, 160)
      }
      .safeAreaInset(edge: .top, spacing: 0) {
        StepHeader(step: 2, steps: 3).background(Color.dsBackground)
      }
      OnboardingFooter(count: nil, title: "Show me drinks")
    }
    .background(Color.dsBackground)
  }

  private func drink(_ recipe: Recipe) -> some View {
    let on = state.loved.contains(recipe.id)
    return Button {
      if on { state.loved.remove(recipe.id) } else { state.loved.insert(recipe.id) }
    } label: {
      VStack(spacing: Theme.Space.xs) {
        ArtworkView(.recipeCentered(recipe))
          .frame(height: 110)
          .overlay(alignment: .topTrailing) {
            Image(systemName: on ? "heart.fill" : "heart")
              .font(.body.weight(.semibold))
              .foregroundStyle(on ? Color.accent : Color.textTertiary)
          }
        Text(recipe.name)
          .textStyle(.meta)
          .foregroundStyle(on ? Color.textPrimary : Color.textSecondary)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
        Text(state.words(recipe.id))
          .textStyle(.caption)
          .foregroundStyle(.textTertiary)
          .lineLimit(1)
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(recipe.name)
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}

// MARK: - B · Kits

struct KitsBar: View {
  let state: OnboardingState
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    ZStack(alignment: .bottom) {
      ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
          VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text("Bartenders Deal")
              .textStyle(.eyebrow)
              .foregroundStyle(.accent)
            Text("What's on your shelf?")
              .textStyle(.displayLarge)
              .foregroundStyle(.textPrimary)
            Text("Pick what's close. Fine-tune later.")
              .textStyle(.body)
              .foregroundStyle(.textSecondary)
          }
          .padding(.horizontal, Theme.Space.xs)
          .padding(.bottom, Theme.Space.s)
          ForEach(StarterKit.all) { card($0) }
          Button("Pick bottles one by one") {}
            .buttonStyle(.textAction)
            .padding(.horizontal, Theme.Space.xs)
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.bottom, 200)
      }
      .safeAreaInset(edge: .top, spacing: 0) {
        StepHeader(step: 0, steps: 2).background(Color.dsBackground)
      }
      OnboardingFooter(count: state.canMake, title: "Next")
    }
    .background(Color.dsBackground)
  }

  private func card(_ kit: StarterKit) -> some View {
    let on = state.has(kit)
    let gain = state.gain(kit.keys)
    let shown = kit.keys.sorted { $0.rawValue < $1.rawValue }.compactMap(state.item).prefix(5)
    return Button {
      withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
        state.toggle(kit)
      }
    } label: {
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        HStack(alignment: .bottom, spacing: -14) {
          ForEach(Array(shown), id: \.id) { item in
            CatalogThumbnailView(item: item, height: 70).frame(width: 46)
          }
          Spacer(minLength: Theme.Space.s)
          Image(systemName: on ? "checkmark.circle.fill" : "plus.circle")
            .font(.title2)
            .foregroundStyle(on ? Color.accent : Color.textSecondary)
        }
        HStack(alignment: .firstTextBaseline) {
          Text(kit.name).textStyle(.cardTitle).foregroundStyle(.textPrimary)
          Spacer()
          if !on && gain > 0 {
            Text("+\(gain) drinks").textStyle(.eyebrow).foregroundStyle(.accent)
          }
        }
        Text(kit.contents).textStyle(.meta).foregroundStyle(.textSecondary).lineLimit(1)
      }
      .padding(Theme.Space.l)
      .background {
        RoundedRectangle(cornerRadius: Theme.Radius.surface, style: .continuous)
          .fill(Color.dsSurface)
      }
      .overlay {
        RoundedRectangle(cornerRadius: Theme.Radius.surface, style: .continuous)
          .strokeBorder(on ? Color.accent : Color.hairline, lineWidth: on ? 1.5 : 0.5)
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}

struct KitsTaste: View {
  let state: OnboardingState
  static let pairs: [(RecipeID, RecipeID)] = [
    ("iba.negroni", "iba.daiquiri"), ("iba.old-fashioned", "iba.mojito"),
    ("iba.espresso-martini", "iba.spritz"), ("iba.dry-martini", "iba.pina-colada"),
  ]
  var pair = 1

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      StepHeader(step: 1, steps: 2)
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        Text("This or that?")
          .textStyle(.displayLarge)
          .foregroundStyle(.textPrimary)
        Text("\(pair + 1) of \(Self.pairs.count)")
          .textStyle(.eyebrow)
          .foregroundStyle(.textSecondary)
      }
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.top, Theme.Space.l)
      Spacer(minLength: Theme.Space.l)
      let (left, right) = Self.pairs[pair]
      HStack(spacing: Theme.Space.cardGap) {
        if let a = state.recipe(left) { choice(a) }
        if let b = state.recipe(right) { choice(b) }
      }
      .padding(.horizontal, Theme.Space.gutter)
      Button("Either is fine") {}
        .buttonStyle(.textAction)
        .frame(maxWidth: .infinity)
        .padding(.top, Theme.Space.l)
      Spacer(minLength: Theme.Space.l)
      if let words = state.tasteSoFar {
        HStack(spacing: Theme.Space.s) {
          Text("Your taste").textStyle(.eyebrow).foregroundStyle(.textSecondary)
          Text(words).textStyle(.label).foregroundStyle(.accent)
        }
        .padding(.horizontal, Theme.Space.textInset)
        .padding(.bottom, Theme.Space.l)
      }
    }
    .background(Color.dsBackground)
  }

  private func choice(_ recipe: Recipe) -> some View {
    Button {
    } label: {
      VStack(spacing: Theme.Space.s) {
        ArtworkView(.recipeCentered(recipe)).frame(height: 230)
        Text(recipe.name)
          .textStyle(.cardTitle)
          .foregroundStyle(.textPrimary)
          .lineLimit(2)
          .multilineTextAlignment(.center)
        Text(state.words(recipe.id)).textStyle(.meta).foregroundStyle(.accent)
      }
      .padding(.vertical, Theme.Space.l)
      .padding(.horizontal, Theme.Space.s)
      .frame(maxWidth: .infinity)
      .background {
        RoundedRectangle(cornerRadius: Theme.Radius.surface, style: .continuous).strokeBorder(
          Color.hairline)
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
  }
}

// MARK: - C · Deck

struct DeckWelcome: View {
  let state: OnboardingState

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Spacer(); SkipButton()
      }
      .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
      .frame(height: Theme.Size.iconButton)
      Spacer(minLength: 0)
      if let negroni = state.recipe("iba.negroni") {
        ArtworkView(.recipeCentered(negroni)).frame(height: 340)
      }
      Spacer(minLength: Theme.Space.xl)
      VStack(alignment: .leading, spacing: Theme.Space.l) {
        Text("Twenty bottles. One minute.")
          .textStyle(.displayLarge)
          .foregroundStyle(.textPrimary)
        Text("Say yes to what you own. Watch the drinks add up.")
          .textStyle(.body)
          .foregroundStyle(.textSecondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, Theme.Space.textInset)
      OnboardingFooter(count: nil, title: "Start")
    }
    .background(Color.dsBackground)
  }
}

struct DeckBar: View {
  let state: OnboardingState
  /// Bottles already answered.
  var seen: Set<IngredientKey> = []
  static let candidates: [IngredientKey] = [
    "gin", "lime", "lemon", "sugar", "sweet-vermouth", "campari", "bourbon", "white-rum",
    "angostura", "orange-liqueur", "vodka", "tequila", "dry-vermouth", "rye", "soda-water",
    "eggs", "mint", "aperol", "sparkling-wine", "dark-rum",
  ]

  /// The next bottle: whichever adds the most drinks to what you have.
  private var next: IngredientKey? {
    let left = Self.candidates.filter { !seen.contains($0) && !state.model.contains($0) }
    return left.max { state.gain([$0]) < state.gain([$1]) } ?? left.first
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text("\(seen.count + 1) of \(Self.candidates.count)")
          .textStyle(.eyebrow)
          .foregroundStyle(.textSecondary)
        Spacer()
        SkipButton(title: "That's all")
      }
      .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
      .frame(height: Theme.Size.iconButton)
      MakeCount(count: state.canMake)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Space.textInset)
      Spacer(minLength: Theme.Space.l)
      if let key = next {
        card(key)
      }
      Spacer(minLength: Theme.Space.l)
      HStack(spacing: Theme.Space.m) {
        Button("Don't have") {}.buttonStyle(.secondaryAction)
          .frame(maxWidth: .infinity)
        Button("Got it") {}.buttonStyle(.primaryAction)
      }
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.s)
    }
    .background(Color.dsBackground)
  }

  private func card(_ key: IngredientKey) -> some View {
    let gain = state.gain([key])
    return VStack(spacing: Theme.Space.l) {
      if let item = state.item(key) {
        CatalogThumbnailView(item: item, height: 280)
      }
      Text(state.model.name(key))
        .textStyle(.title)
        .foregroundStyle(.textPrimary)
      Text(gain > 0 ? "+\(gain) drinks" : "For later")
        .textStyle(.label)
        .foregroundStyle(gain > 0 ? Color.accent : Color.textSecondary)
    }
    .padding(.vertical, Theme.Space.xxl)
    .frame(maxWidth: .infinity)
    .background {
      RoundedRectangle(cornerRadius: Theme.Radius.heroCard, style: .continuous).strokeBorder(
        Color.hairline)
    }
    .padding(.horizontal, Theme.Space.gutter)
  }
}

struct DeckTaste: View {
  let state: OnboardingState
  var recipeID: RecipeID = "iba.whiskey-sour"
  var index = 3

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Text("\(index + 1) of 8")
          .textStyle(.eyebrow)
          .foregroundStyle(.textSecondary)
        Spacer()
        SkipButton()
      }
      .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
      .frame(height: Theme.Size.iconButton)
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        Text("Would you order it?")
          .textStyle(.display)
          .foregroundStyle(.textPrimary)
        if let words = state.tasteSoFar {
          Text("Your taste: \(words)")
            .textStyle(.meta)
            .foregroundStyle(.accent)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, Theme.Space.textInset)
      Spacer(minLength: Theme.Space.l)
      if let recipe = state.recipe(recipeID) {
        VStack(spacing: Theme.Space.m) {
          ArtworkView(.recipeCentered(recipe)).frame(height: 300)
          Text(recipe.name).textStyle(.title).foregroundStyle(.textPrimary)
          Text(state.words(recipe.id)).textStyle(.label).foregroundStyle(.accent)
        }
        .padding(.vertical, Theme.Space.xxl)
        .frame(maxWidth: .infinity)
        .background {
          RoundedRectangle(cornerRadius: Theme.Radius.heroCard, style: .continuous).strokeBorder(
            Color.hairline)
        }
        .padding(.horizontal, Theme.Space.gutter)
      }
      Spacer(minLength: Theme.Space.l)
      HStack(spacing: Theme.Space.m) {
        Button("Not for me") {}.buttonStyle(.secondaryAction).frame(maxWidth: .infinity)
        Button("Love it") {}.buttonStyle(.primaryAction)
      }
      .padding(.horizontal, Theme.Space.gutter)
      .padding(.bottom, Theme.Space.s)
    }
    .background(Color.dsBackground)
  }
}

// MARK: - Landing

/// Where every direction ends: Recipes, already full of what the new bar makes.
struct OnboardingLanding: View {
  var body: some View {
    let recipes = Fixtures.library.recipes
    RecipesView(recipes: recipes, model: .init(recipes: recipes, bar: StarterKit.starting.keys))
      .environment(Fixtures.library)
  }
}
