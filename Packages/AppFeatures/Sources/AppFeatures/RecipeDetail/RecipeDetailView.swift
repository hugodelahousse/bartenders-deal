import CatalogKit
import MakeItKit
import RecipeKit
import SwiftUI

extension EnvironmentValues {
  @Entry var recipeBook: RecipeBook? = nil
}

/// Recipe detail: hero art, the bars that make it, ingredients with a servings scaler, garnish,
/// method. ml/oz is in the "…" menu.
///
/// Push it from anywhere inside a `NavigationStack`:
///
///     .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
///
/// The ml/oz choice is persisted (`VolumeUnit.storageKey` in the view's `defaultAppStorage`);
/// servings reset to 1 each time the screen opens.
public struct RecipeDetailView: View {
  private let initialRecipe: Recipe
  @Environment(\.preparationPlanner) private var planner
  /// Notes, remixes and editing need the library; without one (previews) the screen is read-only.
  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?

  @Environment(\.recipeBook) private var book
  @Environment(\.bars) private var bars
  @Environment(ShoppingList.self) private var shoppingList: ShoppingList?
  @Environment(\.edits) private var edits
  @Environment(\.catalogRecipeContext) private var catalogContext
  @Environment(AppNavigator.self) private var navigator: AppNavigator?
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage(VolumeUnit.storageKey) private var volumeUnit = VolumeUnit.localeDefault
  @State private var servings: Int
  @State private var position = ScrollPosition()
  private let initialSection: Section?
  private let initialNoteDraft: RecipeNotesSection.Draft?
  @State private var showsTitle = false
  /// Laid out for a wide space: the art keeps clear of the bar instead of running under it.
  @State private var isSpread = false
  @State private var selectedIngredientItem: CatalogItem?
  @State private var isMaking = false
  @State private var editorDraft: RecipeDraft?
  /// A remix just saved from this screen, pushed on top of it.
  @State private var pushedRemix: Recipe?
  @State private var confirmsDelete = false
  @Environment(\.dismiss) private var dismiss
  /// Beside a list, or one that can be: make mode and the editor open from there, so they stay up
  /// when iPhone Duo opens or closes and this page moves.
  @Environment(\.detailPane) private var pane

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
    let isFavorite = book?.contains(recipe.id) ?? false
    let quantities = RecipeQuantities(recipe, servings: servings, volumeUnit: volumeUnit)
    GeometryReader { proxy in
      let spread = Spread(size: proxy.pageSize, crease: proxy.crease)
      SpreadView(spread: spread) {
        RecipePoster(
          recipe: recipe, alsoCalled: recipe.aliases.map(AliasText.line),
          description: recipe.shownSummary())
      } second: {
        recipeScroll(
          quantities,
          layout: spread != .single
            ? .facingPoster
            : proxy.pageSize.width >= Spread.minimumWidth ? .broadsheet(proxy.pageSize) : .phone)
      }
      .onChange(
        of: spread != .single || proxy.pageSize.width >= Spread.minimumWidth, initial: true
      ) { isSpread = $1 }
    }
    .background(Color.dsBackground)
    .task(id: recipe) {
      guard recipe.isUserRecipe else { return }
      _ = await planner?.plan(for: recipe)
    }
    .fullScreenCover(isPresented: $isMaking) {
      MakeItView(
        recipe: recipe, servings: servings, volumeUnit: volumeUnit, center: .shared,
        gathering: MakeItCenter.shared.session.map { $0.recipeID != recipe.id || $0.isFinished }
          ?? true
      )
      .lowLightTheme()
    }
    .onAppear {
      if let kept = pane?.servings[recipe.id] { servings = kept }
    }
    .onChange(of: servings) { _, servings in pane?.servings[recipe.id] = servings }
    .sensoryFeedback(.selection, trigger: volumeUnit)
    .navigationTitle(recipe.shownName())
    .recipeActivity(recipe)
    .navigationDestination(item: $selectedIngredientItem) { catalogContext?.detail(for: $0) }
    .navigationBarTitleDisplayMode(.inline)
    .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
    // The art is the top of the page: no edge blur over it until content scrolls under the bar.
    .scrollEdgeEffectHidden(!showsTitle && !isSpread, for: .top)
    .toolbar { toolbar(isFavorite: isFavorite) }
  }

  private enum PageLayout: Equatable {
    /// One column under the hero.
    case phone
    /// The recipe alone, opposite its poster (`Spread`).
    case facingPoster
    /// A tall or square page beside the list on iPad: the name and the drink across the top, then
    /// what goes in and how to make it.
    case broadsheet(CGSize)

    /// Ingredients and method side by side. Not on iPad in portrait: with the list that makes
    /// three narrow columns, and there's the height to stack them.
    var pairsMethod: Bool {
      if case .broadsheet(let size) = self { size.width >= 760 } else { false }
    }
  }

  /// The recipe under its hero, or, opposite its poster, from the ingredients on.
  private func recipeScroll(_ quantities: RecipeQuantities, layout: PageLayout) -> some View {
    let titleBottom: CGFloat =
      switch layout {
      case .phone: RecipeHeader.textTop - 40
      case .facingPoster: .infinity
      case .broadsheet(let size): RecipeMasthead.height(in: size) * 0.6
      }
    return ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        switch layout {
        case .phone:
          RecipeHeader(
            recipe.shownName(), artwork: .recipeHero(recipe),
            alsoCalled: recipe.aliases.map(AliasText.line), description: recipe.shownSummary())
        case .broadsheet(let size):
          RecipeMasthead(
            recipe: recipe, alsoCalled: recipe.aliases.map(AliasText.line),
            description: recipe.shownSummary(), height: RecipeMasthead.height(in: size))
        case .facingPoster:
          EmptyView()
        }
        if let name = recipe.importedFrom?.sharedBy {
          SharedByLine(name: name)
        }
        if let library, let parent = library.parent(of: recipe) {
          RemixLineage(parent: parent)
        }
        if layout.pairsMethod, !typeSize.isAccessibilitySize, !recipe.steps.isEmpty {
          HStack(alignment: .top, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: 0) {
              availability
              ingredients(quantities).id(Section.ingredients)
              if !recipe.garnishes.isEmpty { garnish(quantities) }
            }
            .frame(maxWidth: .infinity)
            method(quantities, top: Theme.Space.l).id(Section.method)
              .frame(maxWidth: .infinity)
          }
        } else {
          availability
          ingredients(quantities).id(Section.ingredients)
          if !recipe.garnishes.isEmpty { garnish(quantities) }
          if !recipe.steps.isEmpty { method(quantities).id(Section.method) }
        }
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
    .onAppear {
      if let initialSection { position.scrollTo(id: initialSection, anchor: .top) }
    }
    .scrollIndicators(.hidden)
    .ignoresSafeArea(edges: layout == .phone ? .top : [])
    .onScrollGeometryChange(for: Bool.self) { geometry in
      // Show the name in the bar once the big title has scrolled under it.
      geometry.contentOffset.y > titleBottom
    } action: { _, isPastTitle in
      withAnimation(Theme.Motion.snappy) { showsTitle = isPastTitle }
    }
  }

  @ToolbarContentBuilder private func toolbar(isFavorite: Bool) -> some ToolbarContent {
    ToolbarItem(placement: .principal) {
      Text(recipe.shownName())
        .textStyle(.label)
        .foregroundStyle(.textPrimary)
        .opacity(showsTitle ? 1 : 0)
        .accessibilityHidden(!showsTitle)
    }
    // Plain toolbar buttons: the bar sets them in Liquid Glass itself. The heart (Favorites)
    // stands alone; sharing and the recipe's other actions ("…") share a group.
    if let book {
      ToolbarItem(placement: .topBarTrailing) {
        Button {
          book.toggle(recipe.id)
        } label: {
          Image(systemName: isFavorite ? "heart.fill" : "heart")
            .foregroundStyle(isFavorite ? Color.action : Color.textPrimary)
            .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
        }
        .accessibilityLabel(Favorites.title(isFavorite: isFavorite))
        .accessibilityAddTraits(isFavorite ? .isSelected : [])
        .accessibilityIdentifier("detail.favorite")
        .sensoryFeedback(.selection, trigger: isFavorite)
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
    ToolbarItem(placement: .topBarTrailing) { moreActions }
  }

  // MARK: Remix, edit, delete

  /// "…": ml/oz (a setting you rarely change, so it doesn't take a row of the page; tapping an
  /// amount switches it too), Remix for
  /// every recipe; user recipes also get Edit and Delete. Without a library, only ml/oz.
  private var moreActions: some View {
    Menu {
      Button(switchUnitTitle, systemImage: "ruler", action: switchUnit)
        .accessibilityIdentifier("detail.units")
      if library != nil {
        Divider()
        Button("Remix", systemImage: "arrow.triangle.branch") {
          edit(.remix(of: recipe, in: volumeUnit))
        }
      }
      if library != nil, recipe.isUserRecipe {
        Button("Edit", systemImage: "pencil") {
          edit(.edit(recipe, in: volumeUnit))
        }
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

  private func edit(_ draft: RecipeDraft) {
    if let pane { pane.editing = draft } else { editorDraft = draft }
  }

  private func make() {
    if let pane {
      pane.making = .init(recipe: recipe, servings: servings, volumeUnit: volumeUnit)
    } else {
      isMaking = true
    }
  }

  private var otherUnit: VolumeUnit { volumeUnit == .ml ? .oz : .ml }
  private var switchUnitTitle: String {
    String(localized: "Show in \(otherUnit.title)", comment: "Menu: show amounts in oz/ml")
  }

  /// For amounts rolling to new numbers and buttons changing width; `nil` with Reduce Motion.
  private var motion: Animation? {
    Theme.Motion.unlessReduced(Theme.Motion.snappy, reduceMotion: reduceMotion)
  }

  private func switchUnit() {
    withAnimation(motion) { volumeUnit = otherUnit }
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
        "Delete “\(recipe.shownName())”?", isPresented: $confirmsDelete, titleVisibility: .visible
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

  private func ingredients(_ quantities: RecipeQuantities) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      let coverage = coverage
      ForEach(Array(recipe.mixIngredients.enumerated()), id: \.offset) { index, ingredient in
        row(
          ingredient, quantity: quantities[ingredient],
          isLast: index == recipe.mixIngredients.count - 1, coverage: coverage)
      }
    }
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.s)
  }

  // MARK: Can I make it?

  /// How the current bar stands on this recipe; `nil` without bars or with an empty bar.
  private var barMatch: BarMatch? {
    guard let bar = bars?.current.ingredients, !bar.isEmpty else { return nil }
    return BarMatcher().match(recipe, bar: bar)
  }

  /// The line over the ingredients: whether you can make it, and ml/oz over the amounts.
  ///
  /// One line under the description answers "can I make it?" (journey 2): "Can make it at Home
  /// and Steven's", the current bar first, substitutes included; nothing when no bar makes it. What's missing and what
  /// stands in is on each ingredient line; when something's missing, one tap puts it on the
  /// shopping list.
  @ViewBuilder private var availability: some View {
    // A substitute counts: its ingredient line says what stands in ("⇆ Bourbon").
    let matcher = BarMatcher()
    let able =
      bars?.bars.filter { matcher.match(recipe, bar: $0.ingredients).canMakeWithSubstitutes } ?? []
    let current = bars?.current.id
    let names = able.sorted { first, _ in first.id == current }.map(\.name)
    let toBuy = barMatch?.missing.map(\.purchaseKey) ?? []
    let canShop = shoppingList != nil && !toBuy.isEmpty
    let listed = canShop && toBuy.allSatisfy { shoppingList?.contains($0) ?? false }
    let line =
      typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.l))
      : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Space.m))
    line {
      if !names.isEmpty {
        CanMakeAtLine(names: names, includesCurrent: able.contains { $0.id == current })
        if !typeSize.isAccessibilitySize { Spacer(minLength: Theme.Space.s) }
      }
      if let shoppingList, canShop {
        Button {
          let missing = ListFormatter.localizedString(
            byJoining: barMatch?.missing.map(\.name) ?? [])
          withAnimation(motion) {
            edits.perform(
              listed
                ? String(localized: "Removed \(missing) from your list")
                : String(localized: "Added \(missing) to your list")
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
      if names.isEmpty, !typeSize.isAccessibilitySize { Spacer(minLength: Theme.Space.s) }
      UnitSwitch(unit: $volumeUnit)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, Theme.Space.textInset)
    .padding(.top, Theme.Space.l)
  }

  /// Make it, the page's one primary action, with the servings it makes (journey 2).
  private var makeBar: some View {
    HStack(spacing: Theme.Space.m) {
      ServingsStepper(count: $servings)
      Button {
        make()
      } label: {
        Label("Make it", systemImage: "play.fill").lineLimit(1).minimumScaleFactor(0.6)
      }
      .buttonStyle(.primaryAction)
      .keyboardShortcut(.return)
      .accessibilityIdentifier("detail.make-it")
    }
    // One row over the recipe, like the tab bar under it: at the largest sizes it would wrap letter
    // by letter and cover the page.
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .readableWidth()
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
            TagChip(Self.shiftTitle(shift)) {
              navigator.open(.search("like \(recipe.name) but \(shift)"))
            }
            .accessibilityIdentifier("detail.like-but.\(shift)")
          }
        }
      }
      .padding(.top, Theme.Space.section)
    }
  }

  /// The chip for one of `LikeThisBut`'s shifts, which stay English: they're the search's words.
  private static func shiftTitle(_ shift: String) -> String {
    switch shift {
    case "lighter": String(localized: "Lighter", comment: "Like this, but… chip: less alcohol")
    case "stronger": String(localized: "Stronger", comment: "Like this, but… chip: more alcohol")
    case "drier": String(localized: "Drier", comment: "Like this, but… chip: less sweet")
    case "sweeter": String(localized: "Sweeter", comment: "Like this, but… chip")
    case "less bitter": String(localized: "Less bitter", comment: "Like this, but… chip")
    case "less sour": String(localized: "Less sour", comment: "Like this, but… chip")
    case "more bitter": String(localized: "More bitter", comment: "Like this, but… chip")
    default: shift.prefix(1).uppercased() + shift.dropFirst()
    }
  }

  private func garnish(_ quantities: RecipeQuantities) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      SectionHeader(String(localized: "Garnish", comment: "Recipe page section: the garnishes"))
        .padding(.bottom, Theme.Space.xs)
      let coverage = coverage
      ForEach(Array(recipe.garnishes.enumerated()), id: \.offset) { index, ingredient in
        row(
          ingredient, quantity: quantities[ingredient], isLast: index == recipe.garnishes.count - 1,
          coverage: coverage)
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
    _ ingredient: RecipeIngredient, quantity: IngredientQuantity, isLast: Bool,
    coverage: [String: LineMatch]? = nil
  ) -> some View {
    let line = coverage?[ingredient.name]
    let row = IngredientRow(
      ingredient.shownName(), quantity: quantity.quantity, unit: quantity.unit,
      note: RecipeDetailText.note(ingredient, quantity: quantity),
      isMissing: line?.isMissing ?? false,
      status: line.flatMap { CoverageText.caption(for: $0) }, showsDivider: !isLast)
    let items = catalogContext?.catalog.items(forIngredient: ingredient.name) ?? []
    // Dashes, leaves and "top up" read the same in either unit: nothing to switch.
    let isVolume = ingredient.followsVolumeUnit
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
    .onAmountTap(switchUnitTitle, isEnabled: isVolume) { switchUnit() }
  }

  private func ingredientLink(_ row: IngredientRow, symbol: String = "chevron.right") -> some View {
    // On the name's line, not centred on the row: a caption under the name mustn't pull it down.
    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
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
  private func method(
    _ quantities: RecipeQuantities, top: CGFloat = Theme.Space.section
  ) -> some View {
    let steps = StepText.parts(recipe, quantities: quantities)
    return VStack(alignment: .leading, spacing: 0) {
      SectionHeader(
        String(localized: "Method", comment: "Recipe page section: the steps"),
        eyebrow: String(localized: "\(steps.count) steps", comment: "Over the recipe's method")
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
    .padding(.top, top)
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
              // A recipe you imported credits its page.
              Text(
                recipe.isUserRecipe
                  ? RecipeURLImporter.displayHost(url)
                  : String(localized: "Source", comment: "Link to the page a recipe comes from"))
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

#if DEBUG || AUTOMATION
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
#endif

/// "ml | oz" over the ingredients' amounts, the current unit lit. The whole thing is one target:
/// a tap anywhere switches.
struct UnitSwitch: View {
  @Binding var unit: VolumeUnit
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Button {
      withAnimation(Theme.Motion.unlessReduced(Theme.Motion.snappy, reduceMotion: reduceMotion)) {
        unit = unit == .ml ? .oz : .ml
      }
    } label: {
      HStack(spacing: Theme.Space.s) {
        ForEach(VolumeUnit.allCases, id: \.self) { option in
          Text(verbatim: option.title)
            .foregroundStyle(option == unit ? Color.accent : Color.textTertiary)
          if option == .ml { Text("|").foregroundStyle(Color.hairline) }
        }
      }
      .textStyle(.unit)
      .fixedSize()
      // A fingertip's worth to tap, without making the line it sits on any taller.
      .frame(minWidth: 56, minHeight: 44, alignment: .trailing)
      .contentShape(.rect)
      .padding(.vertical, -14)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Units")
    .accessibilityValue(unit.title)
    .accessibilityIdentifier("detail.unit-switch")
  }
}
