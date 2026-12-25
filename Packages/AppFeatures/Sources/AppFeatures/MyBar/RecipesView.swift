import CatalogKit
import RecipeKit
import SwiftUI

/// "What can I make right now?", journey 1 in `docs/user-journeys.md`: the first screen.
///
/// - Can make, best first: nearest to what you like (the taste model, learned from what you made,
///   saved and your bar), then the quicker drink.
/// - With substitutes: the drinks a stand-in makes possible, the swap in words.
/// - One ingredient away, grouped by what you'd buy, adding to the shopping list.
/// - Moods narrow all three. Drinks further away belong to browsing (Search), not here, except
///   under Favorites: there every favorite shows, the far ones in "Missing more".
/// - A favorite's row has a small heart after its name; swiping a row right hearts it.
/// - An empty bar has nothing to rank: "Start your bar" offers two starter kits, each
///   saying what it makes, added in one tap (undoable), then well-known drinks with what they need.
struct RecipesView: View {
  let recipes: [Recipe]
  let model: MyBarModel
  var isSelected = true
  /// What you made and how it went, for the ranking; `nil` in routes and previews.
  var madeDrinks: MadeDrinks?

  init(
    recipes: [Recipe], model: MyBarModel, isSelected: Bool = true, madeDrinks: MadeDrinks? = nil,
    mood: Mood = .any
  ) {
    self.recipes = recipes
    self.model = model
    self.isSelected = isSelected
    self.madeDrinks = madeDrinks
    _mood = State(initialValue: mood)
  }

  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?
  @Environment(ShoppingList.self) private var shoppingList: ShoppingList?
  @Environment(\.edits) private var edits
  /// Favorites: the Favorites chip, the hearts on rows, the ranking.
  @Environment(\.recipeBook) private var book
  @State private var mood: Mood
  @State private var expanded: Set<IngredientKey> = []
  @Environment(AppNavigator.self) private var navigator: AppNavigator?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var cardNamespace
  @State private var pane = DetailPane()
  @Environment(\.horizontalSizeClass) private var widthClass
  @State private var creatingRecipe = false
  @State private var titleTaps = SecretTaps()
  @State private var pickingArtStyle = false

  var body: some View {
    ListDetail(pane: pane) {
      List {
        if model.bar.isEmpty {
          startYourBar
          popularDrinks
        } else {
          moods.pageListChrome(gutter: false)
          makeable
          substitutes
          oneAway
          missingMore
          if mood == .any && Self.nothingInReach(model.results) { popularDrinks }
        }
      }
      .pageList()
      .navigationTitle("Recipes")
      .toolbarTitleDisplayMode(.inlineLarge)
      .toolbar { toolbar }
      .catalogRecipeDestinations(recipes: recipes)
    } placeholder: {
      // Journey 1's answer, already open: the first drink you can make.
      if let tonight {
        RecipeDetailView(recipe: tonight)
          .onAppear { pane.shown = AnyHashable(tonight.id) }
          .id(tonight.id)
          .catalogRecipeDestinations(recipes: recipes)
      } else {
        Color.dsBackground.ignoresSafeArea()
      }
    }
    .onChange(of: isSelected ? navigator?.pending : nil, initial: true) { _, pending in
      guard case .recipe(let id) = pending else { return }
      if let recipe = recipes.first(where: { $0.id == id }) {
        pane.path = NavigationPath([recipe])
      }
      navigator?.pending = nil
    }
    .sheet(isPresented: $creatingRecipe) {
      RecipeEditorView(newFrom: recipes) { saved in pane.path.append(saved) }
        .lowLightTheme()
    }
    .sheet(isPresented: $pickingArtStyle) { ArtStyleSheet() }
    .sensoryFeedback(.impact(weight: .light), trigger: pickingArtStyle) { _, open in open }
  }

  /// The drink at the top of the list.
  private var tonight: Recipe? {
    filtered(model.ranked(model.results.canMake, signals: signals)).first?.recipe
      ?? filtered(model.results.withSubstitutes).first?.recipe
      ?? Explore.starterIDs.lazy.compactMap(model.match(for:)).first?.recipe
  }

  /// The drink on the page beside the list.
  private func isOpen(_ id: RecipeID) -> Bool { pane.isSplit && pane.shown == AnyHashable(id) }

  /// A wide page with no list column (iPhone Duo stood on its crease, a narrow iPad window): the
  /// status icons can sit where the title's "+" would, so it goes in the bar, which avoids them.
  private var putsNewInBar: Bool { widthClass == .regular && !pane.isSplit }

  // MARK: Header

  /// "Recipes" and a "+" for a new recipe, in the navigation bar. Seven quick taps on the title
  /// open the art style (also on a recipe card's long-press): a hidden setting, so no chrome.
  /// A real bar, not a hidden one with a header in the content: a hidden root bar loses the
  /// pushed page's bar when a zoom back-swipe is cancelled (#137).
  @ToolbarContentBuilder private var toolbar: some ToolbarContent {
    // The bar line and "+" in the title's area: below it, the system leaves room we can't use,
    // and a bar button would sit on a row of its own above the title.
    ToolbarItem(placement: .largeTitle) {
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        HStack {
          Text("Recipes")
            .textStyle(.display)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .onTapGesture(perform: tapTitle)
            .accessibilityAddTraits(.isHeader)
            .accessibilityAction { tapTitle() }
            .accessibilityIdentifier("recipes.title")
          if library != nil, !putsNewInBar {
            GlassIconButton(String(localized: "New recipe"), systemImage: "plus") {
              creatingRecipe = true
            }
            .keyboardShortcut("n")
            .accessibilityIdentifier("recipes.new")
          }
        }
        BarLine(model: model)
      }
      .padding(.leading, Theme.Space.xs + pane.titleLeading)
      .padding(.trailing, pane.titleInset)
      .offset(y: pane.titleDrop)
    }
    if library != nil, putsNewInBar {
      ToolbarItem(placement: .topBarTrailing) {
        Button("New recipe", systemImage: "plus") { creatingRecipe = true }
          .tint(.textPrimary)
          .keyboardShortcut("n")
          .accessibilityIdentifier("recipes.new")
      }
    }
  }

  private func tapTitle() {
    if titleTaps.tap(at: .now) { pickingArtStyle = true }
  }

  // MARK: Moods

  /// One tap narrows every section to a mood. Words people use, read from the taste model.
  /// Favorites sits with them: "what can I make tonight, of the drinks I love?".
  enum Mood: String, CaseIterable, Identifiable {
    case any = "Any"
    case favorites = "Favorites"
    case bitter = "Bitter"
    case sour = "Sour"
    case fruity = "Fruity"
    case light = "Light"
    case strong = "Strong"
    case quick = "Quick"

    var id: Self { self }

    /// The chip's label.
    var title: String {
      switch self {
      case .any: String(localized: "Any", comment: "Mood chip on Recipes: no filter")
      case .favorites:
        String(localized: "Favorites", comment: "Mood chip on Recipes: favorite drinks")
      case .bitter: String(localized: "Bitter", comment: "Mood chip on Recipes: bitter drinks")
      case .sour: String(localized: "Sour", comment: "Mood chip on Recipes: sour drinks")
      case .fruity: String(localized: "Fruity", comment: "Mood chip on Recipes: fruity drinks")
      case .light: String(localized: "Light", comment: "Mood chip on Recipes: low-alcohol drinks")
      case .strong: String(localized: "Strong", comment: "Mood chip on Recipes: boozy drinks")
      case .quick:
        String(localized: "Quick", comment: "Mood chip on Recipes: drinks made in two minutes")
      }
    }

    func admits(_ recipe: Recipe, taste: Taste?, favorites: Set<RecipeID> = []) -> Bool {
      switch self {
      case .any: true
      case .favorites: favorites.contains(recipe.id)
      case .bitter: (taste?[.bitter] ?? 0) >= Self.threshold
      case .sour: (taste?[.sour] ?? 0) >= Self.threshold
      case .fruity: (taste?[.fruity] ?? 0) >= Self.threshold
      case .light: recipe.tags.strength == .light
      case .strong: recipe.tags.strength == .strong
      case .quick: Effort.minutes(recipe) <= 2
      }
    }

    static let threshold = 0.45
  }

  private var moods: some View {
    ScrollView(.horizontal) {
      HStack(spacing: Theme.Space.s) {
        ForEach(Mood.allCases) { mood in
          if mood == .favorites {
            if book != nil {
              TagChip(
                mood.title, systemImage: self.mood == mood ? "heart.fill" : "heart",
                isSelected: self.mood == mood
              ) {
                withAnimation(motion) { self.mood = self.mood == mood ? .any : mood }
              }
              .accessibilityIdentifier("recipes.mood.favorites")
            }
          } else {
            TagChip(mood.title, isSelected: self.mood == mood) {
              withAnimation(motion) { self.mood = self.mood == mood ? .any : mood }
            }
            .accessibilityIdentifier("recipes.mood.\(mood.rawValue.lowercased())")
          }
        }
      }
      .padding(.horizontal, Theme.Space.gutter)
    }
    .fadesAtListEdge()
    .scrollIndicators(.hidden)
  }

  private func filtered(_ matches: [BarMatch]) -> [BarMatch] {
    guard mood != .any else { return matches }
    let tastes = model.tastes
    let favorites = favoriteIDs
    return matches.filter { mood.admits($0.recipe, taste: tastes[$0.id], favorites: favorites) }
  }

  private var favoriteIDs: Set<RecipeID> { book?.ids ?? [] }

  // MARK: Sections

  /// Signals the ranking learns from: what was made and how it went, favorites, the bar.
  private var signals: [String: [TasteProfile.Signal]] {
    TasteSignals.gather(
      made: madeDrinks, favorites: favoriteIDs, canMake: model.results.canMake.map(\.id))
  }

  private var makeable: some View {
    let all = model.results.canMake
    let matches = filtered(model.ranked(all, signals: signals))
    return Section {
      if all.isEmpty || matches.isEmpty {
        Text(emptyMakeable(barIsEmpty: all.isEmpty))
          .textStyle(.body)
          .foregroundStyle(.textSecondary)
          .padding(.horizontal, Theme.Space.xs)
          .pageListChrome()
      }
      ForEach(matches) { match in row(match) }
    } header: {
      SectionHeader(
        String(localized: "Can make", comment: "Recipes section: drinks the bar makes"),
        detail: matches.isEmpty ? nil : "\(matches.count)"
      )
      .pageListSectionHeader()
    }
  }

  /// Why "Can make" is empty: no bar yet, no favorites yet, or nothing of this mood on hand.
  private func emptyMakeable(barIsEmpty: Bool) -> String {
    if mood == .favorites {
      if favoriteIDs.isEmpty {
        return String(
          localized: "No favorites yet. Swipe right on a drink, or tap ♥ on its page.")
      }
      if barIsEmpty {
        return String(localized: "Add what you own in Ingredients to see which you can make.")
      }
      return String(localized: "None of your favorites on hand. Here's what they need.")
    }
    if barIsEmpty { return String(localized: "Nothing yet. Add what you own in Ingredients.") }
    // One sentence per mood: the adjective agrees differently in other languages.
    return switch mood {
    case .any, .favorites:
      String(localized: "Nothing any on hand.", comment: "Recipes, Can make: nothing in the bar")
    case .bitter:
      String(localized: "Nothing bitter on hand.", comment: "Recipes, Can make, Bitter mood: empty")
    case .sour:
      String(localized: "Nothing sour on hand.", comment: "Recipes, Can make, Sour mood: empty")
    case .fruity:
      String(localized: "Nothing fruity on hand.", comment: "Recipes, Can make, Fruity mood: empty")
    case .light:
      String(localized: "Nothing light on hand.", comment: "Recipes, Can make, Light mood: empty")
    case .strong:
      String(localized: "Nothing strong on hand.", comment: "Recipes, Can make, Strong mood: empty")
    case .quick:
      String(localized: "Nothing quick on hand.", comment: "Recipes, Can make, Quick mood: empty")
    }
  }

  /// Under Favorites only: favorites two or more bottles away, so every favorite has a place.
  @ViewBuilder private var missingMore: some View {
    if mood == .favorites {
      let matches = filtered(model.results.missingTwo + model.results.missingThreeOrMore)
      if !matches.isEmpty {
        Section {
          ForEach(matches) { match in row(match) }
        } header: {
          SectionHeader(
            String(
              localized: "Missing more",
              comment: "Recipes section under Favorites: two or more bottles away"),
            detail: "\(matches.count)"
          )
          .pageListSectionHeader()
        }
      }
    }
  }

  /// Drinks the bar covers with stand-ins, best fit first. Hidden when there are none.
  @ViewBuilder private var substitutes: some View {
    let matches = filtered(model.results.withSubstitutes)
    if !matches.isEmpty {
      Section {
        ForEach(matches) { match in row(match) }
      } header: {
        SectionHeader(
          String(
            localized: "With substitutes",
            comment: "Recipes section: drinks the bar makes with stand-ins"),
          detail: "\(matches.count)"
        )
        .pageListSectionHeader()
      }
    }
  }

  /// "One ingredient away", grouped by what you'd buy, most drinks first. A group opens to its
  /// drinks; the cart adds the bottle to the shopping list, never to the bar.
  @ViewBuilder private var oneAway: some View {
    let groups = Self.groups(filtered(model.results.missingOne))
    if !groups.isEmpty {
      Section {
        ForEach(groups, id: \.requirement) { group in
          unlockRow(group.requirement, group.matches)
          if expanded.contains(group.requirement.purchaseKey) {
            ForEach(group.matches) { match in row(match, showsMissing: false) }
          }
        }
      } header: {
        SectionHeader(
          String(
            localized: "One ingredient away",
            comment: "Ingredients shelf: buys that each unlock a drink")
        )
        .pageListSectionHeader()
      }
    }
  }

  static func groups(_ matches: [BarMatch]) -> [(requirement: BarRequirement, matches: [BarMatch])]
  {
    var order: [IngredientKey] = []
    var groups: [IngredientKey: (BarRequirement, [BarMatch])] = [:]
    for match in matches {
      let requirement = match.missing[0]
      let key = requirement.purchaseKey
      if groups[key] == nil { order.append(key) }
      groups[key, default: (requirement, [])].1.append(match)
    }
    return order.compactMap { groups[$0] }
      .sorted {
        $0.1.count != $1.1.count ? $0.1.count > $1.1.count : $0.0.name < $1.0.name
      }
      .map { ($0.0, $0.1) }
  }

  private func unlockRow(_ requirement: BarRequirement, _ matches: [BarMatch]) -> some View {
    let key = requirement.purchaseKey
    let name = model.name(key)
    let isExpanded = expanded.contains(key)
    let onList = shoppingList?.contains(key) ?? false
    let drinkNames = matches.map { $0.recipe.shownName() }.joined(separator: ", ")
    return HStack(spacing: Theme.Space.m) {
      Button {
        withAnimation(motion) {
          if isExpanded { expanded.remove(key) } else { expanded.insert(key) }
        }
      } label: {
        HStack(spacing: Theme.Space.m) {
          VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(name).textStyle(.ingredient).foregroundStyle(.textPrimary)
            Text(drinkNames)
              .textStyle(.meta)
              .foregroundStyle(.textSecondary)
              .lineLimit(isExpanded ? nil : 1)
          }
          Spacer(minLength: Theme.Space.s)
          Text("+\(matches.count)")
            .textStyle(.quantity)
            .foregroundStyle(.accent)
            .monospacedDigit()
        }
        .contentShape(.rect)
      }
      // A styled button in a list row takes only its own taps; the cart keeps its own.
      .buttonStyle(.plain)
      .accessibilityLabel(
        Text(
          "\(name): makes \(matches.count) more drinks, \(drinkNames)",
          comment: "VoiceOver: an ingredient, how many drinks it unlocks, their names")
      )
      .accessibilityHint(
        isExpanded
          ? String(localized: "Hides the drinks", comment: "VoiceOver hint on a One away row")
          : String(localized: "Shows the drinks", comment: "VoiceOver hint on a One away row")
      )
      .accessibilityIdentifier("recipes.unlock.\(key.rawValue)")
      if let shoppingList {
        GlassIconButton(
          onList
            ? String(localized: "Remove \(name) from the shopping list")
            : String(localized: "Add \(name) to the shopping list"),
          systemImage: onList ? "cart.fill" : "cart.badge.plus", size: 36
        ) {
          withAnimation(motion) {
            edits.perform(
              onList
                ? String(localized: "Removed \(name) from your list", comment: "Undo toast")
                : String(localized: "Added \(name) to your list", comment: "Undo toast")
            ) {
              shoppingList.toggle(key)
            }
          }
        }
        .accessibilityIdentifier("recipes.shop.\(key.rawValue)")
      }
    }
    .padding(.horizontal, Theme.Space.xs)
    .pageListRow()
    .sensoryFeedback(.selection, trigger: onList)
  }

  // MARK: Empty bar

  /// The two starter kits that stand on their own (the others build on a bar), smallest first.
  /// A tap adds the kit to the bar.
  private var startYourBar: some View {
    Section {
      Text("Pick a set to start with. Fine-tune it in Ingredients any time.")
        .textStyle(.body)
        .foregroundStyle(.textSecondary)
        .padding(.horizontal, Theme.Space.xs)
        .pageListChrome()
      ForEach(Self.kits(model)) { kit in kitRow(kit) }
      if let navigator {
        Button("Pick bottles one by one") { navigator.open(.ingredients) }
          .buttonStyle(.textAction)
          .padding(.horizontal, Theme.Space.xs)
          .pageListChrome()
          .accessibilityIdentifier("recipes.pick-bottles")
      }
    } header: {
      SectionHeader(
        String(localized: "Start your bar", comment: "Recipes section for an empty bar")
      )
      .pageListSectionHeader()
    }
  }

  /// A kit and the drinks it makes on its own, best known first.
  struct KitOffer: Identifiable {
    let kit: StarterKit
    let drinks: [Recipe]
    var id: String { kit.id }
  }

  static func kits(_ model: MyBarModel) -> [KitOffer] {
    let known = Dictionary(
      Explore.starterIDs.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    return [StarterKit.startingOut, .homeBar].map { kit in
      let drinks = model.index.results(for: kit.keys).canMake.map(\.recipe).sorted { a, b in
        let (ka, kb) = (known[a.id] ?? .max, known[b.id] ?? .max)
        return ka != kb ? ka < kb : a.shownName() < b.shownName()
      }
      return KitOffer(kit: kit, drinks: drinks)
    }
  }

  private func kitRow(_ offer: KitOffer) -> some View {
    let names = offer.drinks.map { $0.shownName() }
    let bottles = offer.kit.keys.map(model.name).sorted()
    return Button {
      withAnimation(motion) {
        edits.perform(
          String(
            localized: "Added \(offer.kit.title) to \(model.bars.current.name)",
            comment: "Undo toast: a starter kit, then a bar")
        ) {
          model.bar.formUnion(offer.kit.keys)
        }
      }
    } label: {
      HStack(spacing: Theme.Space.m) {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
          Text(offer.kit.title).textStyle(.ingredient).foregroundStyle(.textPrimary)
          Text(
            "\(bottles.count) bottles · \(Self.makes(names))",
            comment: "Starter kit row: how many bottles, then the drinks it makes"
          )
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .lineLimit(2)
        }
        Spacer(minLength: Theme.Space.s)
        Text("+\(names.count)")
          .textStyle(.quantity)
          .foregroundStyle(.accent)
          .monospacedDigit()
        Image(systemName: "plus.circle.fill")
          .font(.title2)
          .foregroundStyle(.accent)
          .accessibilityHidden(true)
      }
      .padding(.horizontal, Theme.Space.xs)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(
      Text(
        "\(offer.kit.title): makes \(names.count) drinks, \(Self.makes(names))",
        comment: "VoiceOver: a starter kit, how many drinks it makes, their names")
    )
    .accessibilityHint(
      Text(
        "Adds \(bottles.joined(separator: ", ")) to your bar",
        comment: "VoiceOver: the bottles in a starter kit, comma-separated")
    )
    .accessibilityIdentifier("recipes.kit.\(offer.kit.id)")
    .pageListRow()
  }

  /// "Makes Daiquiri, Gin Rickey and 8 more".
  static func makes(_ names: [String]) -> String {
    switch names.count {
    case 0: return ""
    case 1, 2:
      return String(
        localized: "Makes \(ListFormatter.localizedString(byJoining: names))",
        comment: "The drinks a starter kit makes: one or two names")
    default:
      return String(
        localized: "Makes \(names[0]), \(names[1]) and \(names.count - 2) more",
        comment: "The drinks a starter kit makes: two names, then how many others")
    }
  }

  /// A first ingredient or two that no drink is one bottle away from: the page would be blank.
  static func nothingInReach(_ results: BarResults) -> Bool {
    results.canMake.isEmpty && results.withSubstitutes.isEmpty && results.missingOne.isEmpty
  }

  /// Well-known drinks, each saying what it needs: something to aim for.
  @ViewBuilder private var popularDrinks: some View {
    let matches = Explore.starterIDs.compactMap(model.match(for:))
    if !matches.isEmpty {
      Section {
        ForEach(matches) { match in row(match, needs: true) }
      } header: {
        SectionHeader(
          String(localized: "Popular drinks", comment: "Recipes section: well-known drinks")
        )
        .pageListSectionHeader()
      }
    }
  }

  // MARK: Rows

  /// A drink: name and one line (how it's made, how long, what it tastes of; or its stand-ins).
  private func row(_ match: BarMatch, showsMissing: Bool = true, needs: Bool = false)
    -> some View
  {
    let isFavorite = book?.contains(match.id) ?? false
    return CardNavigationLink(value: match.recipe, namespace: cardNamespace) {
      RecipeListRow(
        recipe: match.recipe,
        line: needs ? Self.needs(match) : line(match, showsMissing: showsMissing),
        isFavorite: isFavorite, namespace: cardNamespace
      )
    }
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("recipes.row.\(match.id)")
    .pageListRow(isSelected: isOpen(match.id))
    .swipeActions(edge: .leading) {
      if let book {
        Button(
          isFavorite
            ? String(localized: "Unfavorite", comment: "Swipe action: remove from favorites")
            : String(localized: "Favorite", comment: "Swipe action: add to favorites"),
          systemImage: isFavorite ? "heart.slash" : "heart"
        ) {
          withAnimation(motion) { book.toggle(match.id) }
        }
        .tint(.accent)
      }
    }
    .sensoryFeedback(.selection, trigger: isFavorite)
  }

  /// "Needs: Gin, Campari, Sweet vermouth": what a drink takes, for an empty bar (worded like
  /// "Missing:").
  static func needs(_ match: BarMatch) -> (text: Text, spoken: String) {
    let text = String(
      localized: "Needs: \(match.missing.map(\.name).joined(separator: ", "))",
      comment: "Under a drink: the ingredients it takes, comma-separated")
    return (Text(text), text)
  }

  /// "Stirred · 3 min · Bitter · Boozy", the stand-ins ("⇆ Bourbon for rye whiskey"), or what's
  /// missing.
  private func line(_ match: BarMatch, showsMissing: Bool) -> (text: Text, spoken: String) {
    switch match.tier {
    case .substitutes:
      let swaps = CoverageText.swaps(in: match)
      if let text = CoverageText.swapsText(swaps) { return (text, CoverageText.spokenSwaps(swaps)) }
    case .missing where showsMissing:
      let text = String(
        localized: "Missing: \(match.missing.map(\.name).joined(separator: ", "))",
        comment: "Search result, recipe status: what the bar lacks, comma-separated")
      return (Text(text), text)
    default:
      break
    }
    let recipe = match.recipe
    let taste = model.tastes[recipe.id]?.headline().map(\.displayName) ?? []
    let text =
      ([
        RecipeFormatting.participle(recipe.technique),
        String(
          localized: "\(Effort.minutes(recipe)) min", comment: "Minutes it takes to make a drink"),
      ] + taste)
      .joined(separator: " · ")
    return (Text(text), text)
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }
}
