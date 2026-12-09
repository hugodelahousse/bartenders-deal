import RecipeKit
import SwiftUI

extension EnvironmentValues {
  @Entry var recipeBook: RecipeBook? = nil
}

/// Recipe detail: hero art, ingredients with a servings scaler and ml/oz toggle, garnish, method.
///
/// Push it from anywhere inside a `NavigationStack`:
///
///     .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
///
/// The ml/oz choice is persisted (`VolumeUnit.storageKey` in the view's `defaultAppStorage`);
/// servings reset to 1 each time the screen opens.
public struct RecipeDetailView: View {
  let recipe: Recipe

  @Environment(\.recipeBook) private var book
  @Environment(\.bars) private var bars
  @AppStorage(VolumeUnit.storageKey) private var volumeUnit = VolumeUnit.localeDefault
  @State private var servings: Int
  @State private var position = ScrollPosition()
  private let initialSection: Section?
  @State private var showsTitle = false

  public init(recipe: Recipe) {
    self.init(recipe: recipe, servings: 1)
  }

  /// - Parameter section: start scrolled to this section (routes use it to show the method).
  init(recipe: Recipe, servings: Int, startingAt section: Section? = nil) {
    self.recipe = recipe
    _servings = State(initialValue: servings)
    initialSection = section
  }

  enum Section: Hashable {
    case method
  }

  public var body: some View {
    let isInBook = book?.contains(recipe.id) ?? false
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        RecipeHeader(
          recipe.name, artwork: .recipe(recipe), eyebrow: RecipeDetailText.eyebrow(recipe),
          description: recipe.summary)
        ingredients
        makeableAt
        if !recipe.garnishes.isEmpty { garnish }
        method.id(Section.method)
        footer
      }
      .scrollTargetLayout()
      .padding(.bottom, Theme.Space.xxl)
    }
    .scrollPosition($position)
    .onAppear {
      if let initialSection { position.scrollTo(id: initialSection, anchor: .top) }
    }
    .scrollIndicators(.hidden)
    .ignoresSafeArea(edges: .top)
    .background(Color.dsBackground)
    .onScrollGeometryChange(for: Bool.self) { geometry in
      // Show the name in the bar once the big title has scrolled under it.
      geometry.contentOffset.y > Theme.Size.detailHeroHeight - 40
    } action: { _, isPastTitle in
      withAnimation(Theme.Motion.snappy) { showsTitle = isPastTitle }
    }
    .navigationTitle(recipe.name)
    .navigationBarTitleDisplayMode(.inline)
    .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
    // The art is the top of the page: no edge blur over it until content scrolls under the bar.
    .scrollEdgeEffectHidden(!showsTitle, for: .top)
    .toolbar {
      ToolbarItem(placement: .principal) {
        Text(recipe.name)
          .textStyle(.label)
          .foregroundStyle(.textPrimary)
          .opacity(showsTitle ? 1 : 0)
          .accessibilityHidden(!showsTitle)
      }
      if let book {
        ToolbarItem(placement: .topBarTrailing) {
          GlassIconButton(
            isInBook ? "Remove from my book" : "Add to my book",
            systemImage: "bookmark", isOn: isInBook
          ) {
            if book.contains(recipe.id) {
              book.remove(recipe.id)
            } else {
              book.add(recipe.id)
            }
          }
          .accessibilityIdentifier("detail.book-toggle")
          .sensoryFeedback(.selection, trigger: isInBook)
        }
      }
      ToolbarItem(placement: .topBarTrailing) {
        ShareLink(
          item: RecipeDetailText.shareText(recipe, servings: servings, volumeUnit: volumeUnit),
          subject: Text(recipe.name)
        ) {
          Image(systemName: "square.and.arrow.up")
        }
        .accessibilityLabel("Share recipe")
      }
    }
  }

  // MARK: Ingredients

  private var ingredients: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        ServingsStepper(count: $servings)
        Spacer(minLength: Theme.Space.s)
        SegmentedToggle(VolumeUnit.allCases.map { ($0, $0.rawValue) }, selection: $volumeUnit)
          .accessibilityLabel("Units")
      }
      .padding(.top, Theme.Space.xl)
      .padding(.bottom, Theme.Space.xs)
      ForEach(Array(recipe.mixIngredients.enumerated()), id: \.offset) { index, ingredient in
        row(ingredient, isLast: index == recipe.mixIngredients.count - 1)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
  }

  /// "You can make this at Home, Steven's": the bars that have every required ingredient.
  @ViewBuilder private var makeableAt: some View {
    let names = bars?.bars(thatCanMake: recipe).map(\.title) ?? []
    if !names.isEmpty {
      MakeableAtHint(names: names)
        .padding(.horizontal, Theme.Space.textInset)
        .padding(.top, Theme.Space.l)
    }
  }

  private var garnish: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionHeader("Garnish")
        .padding(.bottom, Theme.Space.xs)
      ForEach(Array(recipe.garnishes.enumerated()), id: \.offset) { index, ingredient in
        row(ingredient, isLast: index == recipe.garnishes.count - 1)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.section)
  }

  private func row(_ ingredient: RecipeIngredient, isLast: Bool) -> some View {
    let quantity = IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
    return IngredientRow(
      ingredient.name, quantity: quantity.quantity, unit: quantity.unit,
      note: RecipeDetailText.note(ingredient), showsDivider: !isLast)
  }

  // MARK: Method

  /// Steps are read from a phone propped on the back bar: bigger than body copy, high contrast,
  /// big tungsten numerals to keep your place.
  private var method: some View {
    let steps = recipe.plainTextSteps
    return VStack(alignment: .leading, spacing: 0) {
      SectionHeader(
        "Method",
        eyebrow: "\(steps.count) \(steps.count == 1 ? "step" : "steps")"
      )
      .padding(.bottom, Theme.Space.s)
      ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
        MethodStepRow(
          number: index + 1, text: step, showsDivider: index < steps.count - 1)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.section)
  }

  // MARK: Footer

  @ViewBuilder private var footer: some View {
    let category = recipe.ibaCategory.map { "IBA · \($0.displayName)" }
    if category != nil || recipe.sourceURL != nil {
      HStack(spacing: Theme.Space.s) {
        if let category {
          Text(category).foregroundStyle(.textSecondary)
        }
        Spacer(minLength: 0)
        if let url = recipe.sourceURL {
          Link(destination: url) {
            HStack(spacing: 2) {
              Text("Official spec")
              Image(systemName: "arrow.up.right").imageScale(.small)
            }
          }
          .foregroundStyle(.textSecondary)
        }
      }
      .textStyle(.meta)
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.top, Theme.Space.xxxl)
    }
  }
}

#Preview {
  NavigationStack { RecipeDetailView(recipe: Fixtures.recipe("iba.mai-tai")) }
    .environment(\.recipeBook, Fixtures.makeBook())
    .lowLightTheme()
}

/// A detail screen for `Routes`: in a `NavigationStack`, with the ml/oz preference read from a
/// throwaway store set to `unit` (never the device's real preference), so it renders the same
/// everywhere.
struct DetailRoute: View {
  let recipe: Recipe
  let unit: VolumeUnit
  let servings: Int
  let section: RecipeDetailView.Section?
  @State private var book: RecipeBook
  private let bars: BarStore?

  init(
    _ id: RecipeID, unit: VolumeUnit = .ml, servings: Int = 1,
    startingAt section: RecipeDetailView.Section? = nil, book: RecipeBook? = nil,
    bars: BarStore? = nil
  ) {
    self.bars = bars
    self.recipe = Fixtures.recipe(id)
    self.unit = unit
    self.servings = servings
    self.section = section
    _book = State(initialValue: book ?? Fixtures.makeEmptyBook())
  }

  var body: some View {
    NavigationStack {
      RecipeDetailView(recipe: recipe, servings: servings, startingAt: section)
    }
    .environment(\.recipeBook, book)
    .environment(\.bars, bars)
    .defaultAppStorage(Self.defaults(unit: unit))
  }

  static func defaults(unit: VolumeUnit) -> UserDefaults {
    let name = "routes.volumeUnit.\(unit.rawValue)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    defaults.set(unit.rawValue, forKey: VolumeUnit.storageKey)
    return defaults
  }
}
