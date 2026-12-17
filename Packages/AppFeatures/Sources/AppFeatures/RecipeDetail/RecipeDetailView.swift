import CatalogKit
import MakeItKit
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
  private let initialRecipe: Recipe
  /// Notes, remixes and editing need the library; without one (previews) the screen is read-only.
  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?

  @Environment(\.recipeBook) private var book
  @Environment(\.bars) private var bars
  @Environment(ShoppingList.self) private var shoppingList: ShoppingList?
  @Environment(\.edits) private var edits
  @Environment(\.catalogRecipeContext) private var catalogContext
  @Environment(AppNavigator.self) private var navigator: AppNavigator?
  @AppStorage(VolumeUnit.storageKey) private var volumeUnit = VolumeUnit.localeDefault
  @State private var servings: Int
  @State private var position = ScrollPosition()
  private let initialSection: Section?
  private let initialNoteDraft: RecipeNotesSection.Draft?
  @State private var showsTitle = false
  @State private var selectedIngredientItem: CatalogItem?
  @State private var isMaking = false
  @State private var editorDraft: RecipeDraft?
  /// A remix just saved from this screen, pushed on top of it.
  @State private var pushedRemix: Recipe?
  @State private var confirmsDelete = false
  @Environment(\.dismiss) private var dismiss

  /// The library's current copy, so edits to a user recipe show up here.
  private var recipe: Recipe { library?.recipe(id: initialRecipe.id) ?? initialRecipe }

  public init(recipe: Recipe) {
    self.init(recipe: recipe, servings: 1)
  }

  /// - Parameter section: start scrolled to this section (routes use it to show the method).
  init(
    recipe: Recipe, servings: Int, startingAt section: Section? = nil,
    noteDraft: RecipeNotesSection.Draft? = nil
  ) {
    initialRecipe = recipe
    _servings = State(initialValue: servings)
    initialSection = section
    initialNoteDraft = noteDraft
  }

  enum Section: Hashable {
    case ingredients
    case method
    case notes
  }

  public var body: some View {
    presentEditor(page)
  }

  @ViewBuilder private var page: some View {
    let isInBook = book?.contains(recipe.id) ?? false
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        RecipeHeader(
          recipe.name, artwork: .recipeHero(recipe), eyebrow: RecipeDetailText.eyebrow(recipe),
          description: recipe.summary)
        if let name = recipe.importedFrom?.sharedBy {
          SharedByLine(name: name)
        }
        if let library, let parent = library.parent(of: recipe) {
          RemixLineage(parent: parent)
        }
        status
        ingredients.id(Section.ingredients)
        makeableAt
        if !recipe.garnishes.isEmpty { garnish }
        if !recipe.steps.isEmpty { method.id(Section.method) }
        likeThisBut
        if let library, !library.remixes(of: recipe.id).isEmpty {
          RemixList(remixes: library.remixes(of: recipe.id))
        }
        if let library {
          RecipeNotesSection(recipeID: recipe.id, library: library, startEditing: initialNoteDraft)
            .id(Section.notes)
        }
        footer
      }
      .scrollTargetLayout()
      .padding(.bottom, Theme.Space.xxl)
    }
    .scrollPosition($position)
    .safeAreaInset(edge: .bottom, spacing: 0) { makeBar }
    .fullScreenCover(isPresented: $isMaking) {
      MakeItView(
        recipe: recipe, servings: servings, volumeUnit: volumeUnit, center: .shared,
        gathering: MakeItCenter.shared.session.map { $0.recipeID != recipe.id || $0.isFinished }
          ?? true
      )
      .lowLightTheme()
    }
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
    .navigationDestination(item: $selectedIngredientItem) { catalogContext?.detail(for: $0) }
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
      // Plain toolbar buttons: the bar sets them in Liquid Glass itself. Saving stands alone;
      // sharing and the recipe's other actions ("…") share a group.
      if let book {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            if book.contains(recipe.id) {
              book.remove(recipe.id)
            } else {
              book.add(recipe.id)
            }
          } label: {
            Image(systemName: isInBook ? "bookmark.fill" : "bookmark")
              .foregroundStyle(isInBook ? Color.action : Color.textPrimary)
              .contentTransition(.symbolEffect(.replace))
          }
          .accessibilityLabel(isInBook ? "Remove from my book" : "Add to my book")
          .accessibilityAddTraits(isInBook ? .isSelected : [])
          .accessibilityIdentifier("detail.book-toggle")
          .sensoryFeedback(.selection, trigger: isInBook)
        }
        ToolbarSpacer(.fixed, placement: .topBarTrailing)
      }
      ToolbarItem(placement: .topBarTrailing) {
        ShareButton(request: { .recipe(recipe) }, volumeUnit: volumeUnit) {
          Image(systemName: "square.and.arrow.up")
        }
        .accessibilityLabel("Share recipe")
        .accessibilityIdentifier("detail.share")
      }
      if library != nil {
        ToolbarItem(placement: .topBarTrailing) { moreActions }
      }
    }
  }

  // MARK: Remix, edit, delete

  /// "…": Remix for every recipe; user recipes also get Edit and Delete.
  private var moreActions: some View {
    Menu {
      Button("Remix", systemImage: "arrow.triangle.branch") { editorDraft = .remix(of: recipe) }
      if recipe.isUserRecipe {
        Button("Edit", systemImage: "pencil") { editorDraft = .edit(recipe) }
        Divider()
        Button("Delete Recipe", systemImage: "trash", role: .destructive) {
          confirmsDelete = true
        }
      }
    } label: {
      Image(systemName: "ellipsis")
    }
    .accessibilityLabel("Recipe actions")
    .accessibilityIdentifier("detail.actions")
  }

  private func presentEditor<Content: View>(_ content: Content) -> some View {
    content
      .sheet(item: $editorDraft) { draft in
        RecipeEditorView(draft: draft) { saved in
          if case .remix = draft.mode { pushedRemix = saved }
        }
        .lowLightTheme()
      }
      .navigationDestination(item: $pushedRemix) {
        RecipeDetailView(recipe: $0)
          .environment(\.catalogRecipeContext, catalogContext)
      }
      .confirmationDialog(
        "Delete “\(recipe.name)”?", isPresented: $confirmsDelete, titleVisibility: .visible
      ) {
        Button("Delete Recipe", role: .destructive) {
          try? library?.delete(recipe.id)
          dismiss()
        }
      } message: {
        Text("Its notes are deleted too. This can't be undone.")
      }
  }

  // MARK: Ingredients

  private var ingredients: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Spacer(minLength: Theme.Space.s)
        SegmentedToggle(VolumeUnit.allCases.map { ($0, $0.rawValue) }, selection: $volumeUnit)
          .accessibilityLabel("Units")
      }
      .padding(.top, Theme.Space.xl)
      .padding(.bottom, Theme.Space.xs)
      let coverage = coverage
      ForEach(Array(recipe.mixIngredients.enumerated()), id: \.offset) { index, ingredient in
        row(ingredient, isLast: index == recipe.mixIngredients.count - 1, coverage: coverage)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
  }

  // MARK: Can I make it?

  /// How the current bar stands on this recipe; `nil` without bars or with an empty bar.
  private var barMatch: BarMatch? {
    guard let bar = bars?.current.ingredients, !bar.isEmpty else { return nil }
    return BarMatcher().match(recipe, bar: bar)
  }

  /// One line under the title answers "can I make it?" (journey 2). When something's missing,
  /// one tap puts it on the shopping list.
  @ViewBuilder private var status: some View {
    if let match = barMatch, let bars {
      let status = CoverageText.status(for: match, barName: bars.current.name)
      let toBuy = match.missing.map(\.purchaseKey)
      let listed = !toBuy.isEmpty && toBuy.allSatisfy { shoppingList?.contains($0) ?? false }
      HStack(alignment: .center, spacing: Theme.Space.m) {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
          Image(systemName: match.tier.canMake ? "checkmark" : "circle.dashed")
            .imageScale(.small)
            .foregroundStyle(match.tier.canMake ? Color.accent : Color.textSecondary)
            .accessibilityHidden(true)
          status.text
            .foregroundStyle(match.tier.canMake ? Color.textPrimary : Color.textSecondary)
        }
        .textStyle(.meta)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status.spoken)
        .accessibilityIdentifier("detail.status")
        Spacer(minLength: Theme.Space.s)
        if let shoppingList, !toBuy.isEmpty {
          Button {
            let names = ListFormatter.localizedString(
              byJoining: match.missing.map(\.name))
            withAnimation(Theme.Motion.snappy) {
              edits.perform(
                listed ? "Removed \(names) from your list" : "Added \(names) to your list"
              ) {
                for key in toBuy {
                  if listed { shoppingList.remove(key) } else { shoppingList.add(key) }
                }
              }
            }
          } label: {
            Label(
              listed ? "On your list" : "Add to list",
              systemImage: listed ? "cart.fill" : "cart.badge.plus")
          }
          .buttonStyle(.textAction)
          .accessibilityIdentifier("detail.shop")
          .sensoryFeedback(.selection, trigger: listed)
        }
      }
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.top, Theme.Space.l)
    }
  }

  /// Make it, the page's one primary action, with the servings it makes (journey 2).
  private var makeBar: some View {
    HStack(spacing: Theme.Space.m) {
      ServingsStepper(count: $servings)
      Button {
        isMaking = true
      } label: {
        Label("Make it", systemImage: "play.fill")
      }
      .buttonStyle(.primaryAction)
      .accessibilityIdentifier("detail.make-it")
    }
    .padding(.horizontal, Theme.Space.gutter)
    .padding(.top, Theme.Space.l)
    .padding(.bottom, Theme.Space.s)
    .background {
      LinearGradient(
        colors: [Color.dsBackground.opacity(0), Color.dsBackground.opacity(0.92), .dsBackground],
        startPoint: .top, endPoint: .bottom
      )
      .ignoresSafeArea()
    }
  }

  /// "Like this, but… Lighter · Sweeter · More bitter" (journey 6): one tap to a similar drink
  /// that differs one way, as a taste search in the Search tab. Only with the app's navigation.
  @ViewBuilder private var likeThisBut: some View {
    if let navigator, let taste = DrinkTaste.taste(of: recipe) {
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        Text("Like this, but…")
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .padding(.horizontal, Theme.Space.textInset)
        ChipRow {
          ForEach(LikeThisBut.shifts(for: taste), id: \.self) { shift in
            TagChip(shift.prefix(1).uppercased() + shift.dropFirst()) {
              navigator.open(.search("like \(recipe.name) but \(shift)"))
            }
            .accessibilityIdentifier("detail.like-but.\(shift)")
          }
        }
      }
      .padding(.top, Theme.Space.section)
    }
  }

  /// "You can make this at Home, Steven's": the bars that have every required ingredient. Only
  /// when it adds to the status line: another bar than the current one makes it.
  @ViewBuilder private var makeableAt: some View {
    let names = bars?.bars(thatCanMake: recipe).map(\.title) ?? []
    if !names.isEmpty, names != [bars?.current.title ?? ""] {
      MakeableAtHint(names: names)
        .padding(.horizontal, Theme.Space.textInset)
        .padding(.top, Theme.Space.l)
    }
  }

  private var garnish: some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionHeader("Garnish")
        .padding(.bottom, Theme.Space.xs)
      let coverage = coverage
      ForEach(Array(recipe.garnishes.enumerated()), id: \.offset) { index, ingredient in
        row(ingredient, isLast: index == recipe.garnishes.count - 1, coverage: coverage)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.section)
  }

  /// How the current bar covers each line, by ingredient name; `nil` without bars or with an
  /// empty bar (every row would just say "Not in your bar").
  private var coverage: [String: LineMatch]? {
    guard let bar = bars?.current.ingredients, !bar.isEmpty else { return nil }
    let lines = BarMatcher().match(recipe, bar: bar).lines
    return Dictionary(lines.map { ($0.line.name, $0) }) { first, _ in first }
  }

  private func row(
    _ ingredient: RecipeIngredient, isLast: Bool, coverage: [String: LineMatch]? = nil
  ) -> some View {
    let quantity = IngredientQuantity(ingredient, servings: servings, volumeUnit: volumeUnit)
    let line = coverage?[ingredient.name]
    let row = IngredientRow(
      ingredient.name, quantity: quantity.quantity, unit: quantity.unit,
      note: RecipeDetailText.note(ingredient), isMissing: line?.isMissing ?? false,
      status: line.flatMap { CoverageText.caption(for: $0) }, showsDivider: !isLast)
    let items = catalogContext?.catalog.items(forIngredient: ingredient.name) ?? []
    return Group {
      switch items.count {
      case 0:
        row
      case 1:
        NavigationLink(value: items[0]) { ingredientLink(row) }
          .buttonStyle(.plain)
          .accessibilityIdentifier("ingredient.\(ingredient.name)")
      default:
        Menu {
          ForEach(items) { item in
            Button(item.name) { selectedIngredientItem = item }
          }
        } label: {
          ingredientLink(row, symbol: "chevron.up.chevron.down")
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ingredient.\(ingredient.name)")
      }
    }
  }

  private func ingredientLink(_ row: IngredientRow, symbol: String = "chevron.right") -> some View {
    HStack(spacing: Theme.Space.s) {
      row
      Image(systemName: symbol)
        .font(.footnote)
        .foregroundStyle(Color.textSecondary)
        .accessibilityHidden(true)
    }
    .contentShape(.rect)
  }

  // MARK: Method

  /// Steps are read from a phone propped on the back bar: bigger than body copy, high contrast,
  /// each ingredient's quantity in the sentence at the servings and unit chosen above, so nobody
  /// scrolls back up mid-pour (journey 3).
  private var method: some View {
    let steps = StepText.parts(recipe, servings: servings, volumeUnit: volumeUnit)
    return VStack(alignment: .leading, spacing: 0) {
      SectionHeader(
        "Method",
        eyebrow: "\(steps.count) \(steps.count == 1 ? "step" : "steps")"
      )
      .padding(.bottom, Theme.Space.s)
      ForEach(Array(steps.enumerated()), id: \.offset) { index, parts in
        MethodStepRow(
          number: index + 1, spoken: StepText.plain(parts), showsDivider: index < steps.count - 1
        ) {
          InlineStepText(parts: parts)
        }
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.section)
  }

  // MARK: Footer

  @ViewBuilder private var footer: some View {
    // IBA drinks show their category; classics are labelled so they aren't mistaken for IBA specs.
    let category =
      recipe.ibaCategory.map { "IBA · \($0.displayName)" }
      ?? (recipe.source == .classic ? RecipeFormatting.name(recipe.source) : nil)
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
  DetailRoute("iba.mai-tai", book: Fixtures.makeBook()).lowLightTheme()
}

/// A detail screen for `Routes`: in a `NavigationStack`, with the ml/oz preference read from a
/// throwaway store set to `unit` (never the device's real preference), so it renders the same
/// everywhere. `library` is `Fixtures.library` (seed only) or `Fixtures.myLibrary` (with notes
/// and user recipes).
struct DetailRoute: View {
  let recipe: Recipe
  let library: RecipeLibrary
  let unit: VolumeUnit
  let servings: Int
  let section: RecipeDetailView.Section?
  let noteDraft: RecipeNotesSection.Draft?
  @State private var book: RecipeBook
  private let bars: BarStore?

  init(
    _ id: RecipeID, library: RecipeLibrary = Fixtures.library, unit: VolumeUnit = .ml,
    servings: Int = 1, startingAt section: RecipeDetailView.Section? = nil,
    noteDraft: RecipeNotesSection.Draft? = nil, book: RecipeBook? = nil, bars: BarStore? = nil
  ) {
    self.bars = bars
    guard let recipe = library.recipe(id: id) else { fatalError("No fixture recipe \(id)") }
    self.recipe = recipe
    self.library = library
    self.unit = unit
    self.servings = servings
    self.section = section
    self.noteDraft = noteDraft
    _book = State(initialValue: book ?? RecipeBook(knownRecipeIDs: Set(library.recipes.map(\.id))))
  }

  var body: some View {
    NavigationStack {
      RecipeDetailView(
        recipe: recipe, servings: servings, startingAt: section, noteDraft: noteDraft
      )
      .catalogRecipeDestinations(catalog: Fixtures.catalog, recipes: library.recipes)
    }
    .environment(library)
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
