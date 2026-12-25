import CatalogKit
import Observation
import RecipeKit
import SwiftData
import SwiftUI

/// State of the Browse screen. Search keys are folded once in `init`, and `results` is recomputed
/// only when the query changes, never per frame.
///
/// Sentence searches ("something bitter and stirred with gin") go to `interpreter` after a short
/// debounce; while it runs the list keeps its current results, then shows the interpreted filters.
/// Keywords, recipe names and an unavailable model use the plain search.
@MainActor
@Observable
final class BrowseModel {
  private(set) var items: [BrowseItem]
  private(set) var facetOptions: [BrowseFacet: [BrowseFilterValue]]
  /// The library has user recipes, so the "Mine" chip is worth showing.
  private(set) var hasMine: Bool
  var query: BrowseQuery {
    didSet {
      guard query != oldValue else { return }
      if query.text != oldValue.text { textDidChange() }
      if !isInterpreting { results = currentResults() }
    }
  }
  private(set) var results: [BrowseItem] {
    didSet { resultIndex = nil }
  }
  /// Position of each result, built on first use after `results` changes (for art prefetch).
  @ObservationIgnored private var resultIndex: [RecipeID: Int]?
  /// Favorites, shared with every other heart in the app. `nil` hides the Favorites chip and
  /// markers.
  let book: RecipeBook?
  /// The favorites' IDs, mirrored so the filter and card markers don't scan entries per row.
  private(set) var favoriteIDs: Set<RecipeID>
  /// The model is reading the current text; results are the previous ones until it answers.
  private(set) var isInterpreting = false
  /// The text read as a taste search ("like a Negroni but lighter", "bitter and boozy",
  /// journey 6): results are ranked by taste instead of matched by name.
  private(set) var tasteQuery: TasteQuery?
  /// Each taste result's line: how it differs from the drink it's like ("Lighter"), or its taste.
  private(set) var tasteNotes: [RecipeID: String] = [:]
  /// Every drink's taste, for taste searches; empty turns them off (the Library).
  @ObservationIgnored var tastes: [RecipeID: Taste] = [:] {
    didSet { if !query.text.isEmpty { textDidChange() } }
  }
  /// How drinks are made alike, so "like a Negroni" stays in the Negroni's family. Built with
  /// the first taste search.
  @ObservationIgnored private var kinship: DrinkKinship?

  /// How to read a misspelled search. Built with the first one.
  @ObservationIgnored private var spelling: SearchSpelling?
  /// What the results matched, when the text as typed matched nothing.
  @ObservationIgnored private var readings: [[String]]?

  @ObservationIgnored private let interpreter: any SearchInterpreter
  @ObservationIgnored private var vocabulary: IngredientVocabulary
  @ObservationIgnored private var interpretTask: Task<Void, Never>?
  /// Text the user asked to search as keywords although it reads as a sentence.
  @ObservationIgnored private var keywordText: String?

  static let debounce: Duration = .milliseconds(300)

  init(
    recipes: [Recipe], query: BrowseQuery = .init(), book: RecipeBook? = nil,
    interpreter: any SearchInterpreter = NoSearchInterpreter()
  ) {
    let items = recipes.map(BrowseItem.init)
    self.items = items
    facetOptions = Self.facetOptions(recipes)
    hasMine = recipes.contains(where: \.isUserRecipe)
    self.book = book
    let favoriteIDs = Self.ids(in: book)
    self.favoriteIDs = favoriteIDs
    vocabulary = IngredientVocabulary(recipes: recipes)
    self.interpreter = interpreter
    self.query = query
    results = []
    results = currentResults()
  }

  func isFavorite(_ id: RecipeID) -> Bool { favoriteIDs.contains(id) }

  /// The name a result's card shows: the one searched for when it's another name for the drink
  /// ("Aperol Spritz" for the Spritz), else its own.
  func shownName(_ item: BrowseItem) -> String {
    let terms = readings ?? query.searchTerms.map { [$0] }
    guard tasteQuery == nil, case .alias(let alias) = item.match(terms) else {
      return item.recipe.shownName()
    }
    return alias
  }

  /// A card appeared: prepare the art of the next few results in the background, so scrolling
  /// to them doesn't wait for it.
  func prefetchArt(after id: RecipeID) {
    if resultIndex == nil {
      resultIndex = Dictionary(
        results.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
    guard let index = resultIndex?[id] else { return }
    let upcoming = results[(index + 1)...].prefix(Artwork.lookahead)
    Artwork.prefetch(upcoming.lazy.map(\.recipe))
  }

  /// Adds the recipe to the favorites, or removes it.
  func toggleFavorite(_ id: RecipeID) {
    book?.toggle(id)
    bookDidChange()
  }

  /// Re-reads the favorites after they changed elsewhere (a heart on a recipe, in Explore).
  func bookDidChange() {
    let ids = Self.ids(in: book)
    guard ids != favoriteIDs else { return }
    favoriteIDs = ids
    if query.favoritesOnly && !isInterpreting { results = currentResults() }
  }

  private static func ids(in book: RecipeBook?) -> Set<RecipeID> { book?.ids ?? [] }

  /// Swaps in the library's current recipes (after the user adds, edits or deletes one).
  func update(recipes: [Recipe]) {
    items = recipes.map(BrowseItem.init)
    kinship = nil
    spelling = nil
    facetOptions = Self.facetOptions(recipes)
    hasMine = recipes.contains(where: \.isUserRecipe)
    if !hasMine { query.onlyMine = false }
    vocabulary = IngredientVocabulary(recipes: recipes)
    favoriteIDs = Self.ids(in: book)
    if !isInterpreting { results = currentResults() }
  }

  private static func facetOptions(_ recipes: [Recipe]) -> [BrowseFacet: [BrowseFilterValue]] {
    Dictionary(uniqueKeysWithValues: BrowseFacet.allCases.map { ($0, $0.options(in: recipes)) })
  }

  /// Drops one interpreted filter; dropping the last one goes back to keyword search.
  func remove(_ chip: SearchInterpretation.Chip) {
    guard var interpretation = query.interpretation else { return }
    interpretTask?.cancel()
    isInterpreting = false
    interpretation.remove(chip)
    if interpretation.isEmpty { useKeywords() } else { query.interpretation = interpretation }
  }

  /// Search the current text as keywords, ignoring (or cancelling) the interpretation.
  func useKeywords() {
    keywordText = query.text
    tasteQuery = nil
    tasteNotes = [:]
    interpretTask?.cancel()
    isInterpreting = false
    query.interpretation = nil
    results = currentResults()
  }

  /// Waits for the interpretation of the current text, if one is running. For tests.
  func settle() async { await interpretTask?.value }

  private func textDidChange() {
    interpretTask?.cancel()
    query.interpretation = nil
    let text = query.text
    tasteQuery = readTaste(text)
    if tasteQuery != nil {
      isInterpreting = false
      results = currentResults()
      return
    }
    tasteNotes = [:]
    guard shouldInterpret(text) else {
      isInterpreting = false
      return
    }
    isInterpreting = true
    interpreter.prepare()
    interpretTask = Task { [weak self, interpreter, vocabulary] in
      try? await Task.sleep(for: Self.debounce)
      guard !Task.isCancelled, let self else { return }
      // What the text names outright shows first; the model's reading replaces it. If the model
      // fails (guardrails, not ready), the quick reading stays.
      var quick = SearchInterpretation()
      quick.addMentions(in: text, vocabulary: vocabulary)
      if !quick.isEmpty { show(quick) }
      let full = try? await interpreter.interpret(text, vocabulary: vocabulary)
      guard !Task.isCancelled, query.text == text else { return }
      isInterpreting = false
      let best = [full, quick].compactMap { $0 }.first { !$0.isEmpty }
      show(best)
    }
  }

  /// The results for the current query: ranked by taste for a taste search, else matched.
  private func currentResults() -> [BrowseItem] {
    readings = nil
    guard let tasteQuery else {
      let matches = query.apply(to: items, favorites: favoriteIDs)
      let terms = query.searchTerms
      // Nothing by that spelling, whatever the filters: look for what it's close to.
      guard matches.isEmpty, !terms.isEmpty, !items.contains(where: { $0.match(terms) != nil })
      else { return matches }
      readings = spellings(of: terms)
      guard let readings else { return [] }
      return query.apply(to: items, favorites: favoriteIDs, readings: readings)
    }
    let byID = Dictionary(items.map { ($0.id, $0) }) { first, _ in first }
    var kinships: [RecipeID: Double] = [:]
    if let anchor = tasteQuery.anchor {
      if kinship == nil { kinship = DrinkKinship(recipes: items.map(\.recipe)) }
      kinships = kinship?.kinships(to: anchor) ?? [:]
    }
    let ranked = namedFirst(
      tasteQuery.rank(tastes, kinship: kinships, limit: .max).compactMap { byID[$0] },
      anchor: tasteQuery.anchor.flatMap { byID[$0] }
    ).prefix(Self.tasteResultLimit)
    var filters = query
    filters.text = ""
    filters.interpretation = nil
    let results = filters.apply(to: Array(ranked), favorites: favoriteIDs)
    let anchor = tasteQuery.anchor.flatMap { tastes[$0] }
    tasteNotes = Dictionary(
      uniqueKeysWithValues: results.compactMap { item -> (RecipeID, String)? in
        guard let taste = tastes[item.id] else { return nil }
        if let anchor {
          let note = Self.tasteNote(taste, anchor: anchor, shifts: tasteQuery.shifts)
          return note.map { (item.id, $0) }
        }
        let words = taste.headline().map(\.displayName)
        return words.isEmpty ? nil : (item.id, words.joined(separator: " · "))
      })
    return results
  }

  /// The taste results that have what the text names ("bitter and stirred with gin") first: a
  /// spirit or an ingredient counts more than the method, and what it rules out ("no egg") goes
  /// last. Equal ones keep their taste order.
  private func namedFirst(_ ranked: [BrowseItem], anchor: BrowseItem?) -> [BrowseItem] {
    var text = " " + BrowseItem.fold(query.text) + " "
    // The gin in "like a gin fizz" is the drink's name, not a request.
    for name in anchor?.recipe.searchNames() ?? [] {
      text = text.replacingOccurrences(of: " " + BrowseItem.fold(name), with: " ")
    }
    var named = SearchInterpretation()
    for clause in text.split(whereSeparator: { ",.;".contains($0) }) {
      named.addMentions(in: String(clause), vocabulary: vocabulary)
    }
    guard !named.isEmpty else { return ranked }
    let scored = ranked.enumerated().map {
      (score: named.mentionScore($1), index: $0, item: $1)
    }
    return scored.sorted { $0.score != $1.score ? $0.score > $1.score : $0.index < $1.index }
      .map(\.item)
  }

  private func spellings(of terms: [String]) -> [[String]]? {
    let spelling = self.spelling ?? SearchSpelling(items)
    self.spelling = spelling
    return spelling.readings(of: terms)
  }

  static let tasteResultLimit = 20

  /// How a result compares with the drink it's like: what was asked first ("Lighter"), then the
  /// clearest other difference ("Lighter · more herbal"). `nil` when it's just alike.
  static func tasteNote(
    _ taste: Taste, anchor: Taste, shifts: [TasteAxis: TasteDirection], threshold: Double = 0.15
  ) -> String? {
    var words = TasteAxis.allCases.compactMap { axis in shifts[axis].map(axis.displayComparison) }
    let other = TasteAxis.allCases.filter { shifts[$0] == nil }
      .map { ($0, taste[$0] - anchor[$0]) }
      .max { abs($0.1) < abs($1.1) }
    if let (axis, delta) = other, abs(delta) >= threshold {
      words.append(axis.displayComparison(delta < 0 ? .less : .more))
    }
    guard let first = words.first else { return nil }
    return ([first.prefix(1).uppercased() + first.dropFirst()] + words.dropFirst())
      .joined(separator: " · ")
  }

  /// The text as a taste search, if it is one and taste searches are on.
  private func readTaste(_ text: String) -> TasteQuery? {
    guard !tastes.isEmpty, text != keywordText else { return nil }
    let names = Dictionary(items.map { ($0.id, $0.recipe.searchNames()) }) { first, _ in first }
    guard let taste = TasteQuery.parse(text, names: names) else { return nil }
    // A drink's full name stays a name search, taste words and all ("Whiskey Sour").
    return isDrinkName(BrowseQuery(text: text).searchTerms) ? nil : taste
  }

  /// The terms are a drink's full name, give or take a typo ("wiskey sour").
  private func isDrinkName(_ terms: [String]) -> Bool {
    if items.contains(where: { $0.isNamed(terms) }) { return true }
    guard let readings = spellings(of: terms) else { return false }
    return items.contains { $0.isNamed(readings) }
  }

  private func show(_ interpretation: SearchInterpretation?) {
    query.interpretation = interpretation
    results = currentResults()
  }

  private func shouldInterpret(_ text: String) -> Bool {
    guard text != keywordText, interpreter.isAvailable, SentenceDetector.isSentence(text)
    else { return false }
    // A recipe name that happens to read like a sentence ("Between the Sheets") stays a search.
    let terms = BrowseQuery(text: text).searchTerms
    // So does another name for a drink ("Rum and Coke"), or a misspelled one.
    let matchesName = items.contains {
      switch $0.match(terms) {
      case .name, .alias: true
      case .ingredient, nil: false
      }
    }
    return !matchesName && !isDrinkName(terms)
  }
}

/// The library: every recipe as a two-column grid of cards, with search (name, ingredient) and
/// filter chips (spirit, source, IBA category, flavor, strength) pinned above it.
struct BrowseView: View {
  let recipes: [Recipe]
  @State private var model: BrowseModel
  /// Value-based so a route can open Browse with a recipe already pushed.
  @State private var path: NavigationPath
  private let title: String
  private let usesTabSearch: Bool
  /// A result's line from the current bar ("Can make", "Missing: Soda water"); `nil` shows none.
  private let availability: ((RecipeID) -> String?)?
  /// The Search tab's Explore page before you type (journey 6); `nil` in the Library.
  private let explore: ExploreSource?
  @State private var creatingRecipe = false
  /// Creating recipes needs the library; routes without one show no "+".
  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?
  @Environment(\.recipeBook) private var book
  @Environment(\.sharer) private var sharer
  @Environment(AppNavigator.self) private var navigator: AppNavigator?
  @AppStorage(VolumeUnit.storageKey) private var volumeUnit = VolumeUnit.localeDefault

  init(
    recipes: [Recipe], query: BrowseQuery = .init(), book: RecipeBook? = nil,
    path: [Recipe] = [], interpreter: any SearchInterpreter = NoSearchInterpreter(),
    title: String = String(localized: "Library", comment: "Title of the screen of every drink"),
    usesTabSearch: Bool = false,
    availability: ((RecipeID) -> String?)? = nil, explore: ExploreSource? = nil
  ) {
    self.recipes = recipes
    _model = State(
      initialValue: BrowseModel(
        recipes: recipes, query: query, book: book, interpreter: interpreter))
    _path = State(initialValue: NavigationPath(path))
    self.title = title
    self.usesTabSearch = usesTabSearch
    self.availability = availability
    self.explore = explore
  }

  var body: some View {
    NavigationStack(path: $path) {
      content
        .catalogRecipeDestinations(recipes: recipes)
    }
    .environment(\.recipeBook, model.book)
    .fadesChipRowsAtBar()
    .onChange(of: model.book?.entries) { model.bookDidChange() }
    .onChange(of: recipes) { _, recipes in model.update(recipes: recipes) }
    .task(id: recipes.count) { if let explore { model.tastes = explore.model.tastes } }
    // "Like this, but lighter" on a recipe: search for it here, from the top.
    .onChange(of: explore == nil ? nil : navigator?.pending, initial: true) { _, pending in
      guard case .search(let text) = pending else { return }
      if let explore { model.tastes = explore.model.tastes }
      path = NavigationPath()
      model.query = BrowseQuery(text: text)
      navigator?.pending = nil
    }
    .sheet(isPresented: $creatingRecipe) {
      RecipeEditorView(newFrom: recipes) { saved in path.append(saved) }
        .lowLightTheme()
    }
  }

  /// Sharing your favorites, from the Favorites chip's count line. `nil` (no button) without a
  /// sharer (routes). The sharing name and iCloud status live in About (#194).
  private var shareMenu: ShareMenu? {
    guard let sharer else { return nil }
    let recipes = (book?.entries ?? []).compactMap { library?.recipe(id: $0.recipeID) }
    return ShareMenu(
      isBusy: sharer.isBusy,
      shareBook: { [volumeUnit] in
        Task { await sharer.share(.book(recipes), volumeUnit: volumeUnit) }
      })
  }

  @ViewBuilder private var content: some View {
    let content = BrowseContent(
      model: model, title: title, showsSearchField: !usesTabSearch,
      create: library == nil ? nil : { creatingRecipe = true }, shareMenu: shareMenu,
      availability: availability, explore: explore)
    if usesTabSearch {
      content.searchable(
        text: $model.query.text,
        prompt: explore == nil
          ? String(localized: "Search drinks or ingredients")
          : String(localized: "Like a Negroni, but lighter…", comment: "Search tab's field prompt"))
    } else {
      content
    }
  }
}

private struct BrowseContent: View {
  @Bindable var model: BrowseModel
  let title: String
  let showsSearchField: Bool
  /// Opens the editor for a new recipe; `nil` hides the "+".
  var create: (() -> Void)?
  /// `nil` hides the share menu.
  var shareMenu: ShareMenu?
  var availability: ((RecipeID) -> String?)?
  var explore: ExploreSource?
  @Namespace private var cardNamespace
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  @Environment(\.horizontalSizeClass) private var widthClass

  /// Two cards across on a phone; as many as fit on iPad and an open iPhone Duo.
  private var columns: [GridItem] {
    widthClass == .regular
      ? [GridItem(.adaptive(minimum: 190), spacing: Theme.Space.cardGap, alignment: .top)]
      : Array(
        repeating: GridItem(.flexible(), spacing: Theme.Space.cardGap, alignment: .top), count: 2)
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        if let explore, model.query.isEmpty {
          ExploreSections(
            explore: explore.explore(favorites: model.favoriteIDs), favorites: model.book
          )
          .padding(.top, Theme.Space.m)
          SectionHeader(String(localized: "All drinks", comment: "Section on the Search tab"))
            .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
            .padding(.top, Theme.Space.section)
            .padding(.bottom, Theme.Space.m)
        }
        LazyVGrid(columns: columns, spacing: Theme.Space.cardGap) {
          ForEach(model.results) { item in
            card(item)
          }
        }
        .padding(.horizontal, Theme.Space.gutter)
        if model.results.isEmpty && !model.isInterpreting && model.query.isOnlyFavorites {
          EmptyState(
            String(localized: "No favorites yet"),
            message: String(
              localized:
                "Tap the heart on a drink you love. Your favorites show here and in Recipes."),
            actionTitle: String(localized: "Show all drinks")
          ) {
            withAnimation(motion) { model.query.favoritesOnly = false }
          }
          .padding(.top, Theme.Space.section)
        } else if model.results.isEmpty && !model.isInterpreting {
          EmptyState(
            String(localized: "Nothing on the menu", comment: "Title when a search finds nothing"),
            message: noResultsMessage,
            actionTitle: String(localized: "Clear search and filters")
          ) {
            withAnimation(motion) { model.query = .init() }
          }
          .padding(.top, Theme.Space.section)
        }
      }
      .padding(.top, Theme.Space.xs)
      .padding(.bottom, Theme.Space.section)
    }
    .scrollDismissesKeyboard(.immediately)
    // Search and filters stay put under the bar; the system's edge effect keeps cards from
    // showing through under them.
    .safeAreaBar(edge: .top) {
      controls
        .padding(.horizontal, Theme.Space.gutter)
    }
    .navigationTitle(title)
    .toolbarTitleDisplayMode(.inlineLarge)
    .toolbar { titleBar }
    .onGeometryChange(for: Bool.self) {
      $0.safeAreaInsets.leading > 0
    } action: {
      titleLeading = $0 ? Theme.Space.gutter : 0
    }
    .background(Color.dsBackground)
  }

  /// The title and "+", in the navigation bar. The Search tab activates its field when selected,
  /// so it never shows this bar: anything you need there goes in the content, not here (#194). A real bar, not a hidden one with a
  /// header in the content: a hidden root bar loses the pushed page's bar when a zoom back-swipe
  /// is cancelled (#137).
  /// As `DetailPane.titleLeading`: iPhone Duo's bar on the leading side takes the title's margin.
  @State private var titleLeading: CGFloat = 0

  @ToolbarContentBuilder private var titleBar: some ToolbarContent {
    ToolbarItem(placement: .largeTitle) {
      Text(title)
        .textStyle(.display)
        .foregroundStyle(.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, Theme.Space.xs + titleLeading)
        .accessibilityAddTraits(.isHeader)
    }
    if let create {
      ToolbarItem(placement: .topBarTrailing) {
        Button("New recipe", systemImage: "plus", action: create)
          .tint(.textPrimary)
      }
    }
  }

  private func card(_ item: BrowseItem) -> some View {
    let isFavorite = model.isFavorite(item.id)
    return CardNavigationLink(value: item.recipe, namespace: cardNamespace) {
      RecipeCard(
        model.shownName(item), artwork: item.artwork,
        meta: model.tasteNotes[item.id] ?? availability?(item.id)
      ) {
        if item.recipe.isUserRecipe { MineMarker() }
      }
      .cardZoomSource(item.recipe.id, in: cardNamespace)
      .hoverEffect(.lift)
    }
    .buttonStyle(.plain)
    .overlay(alignment: .topTrailing) {
      if isFavorite {
        Image(systemName: "heart.fill")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(.accent)
          .padding(Theme.Space.s)
          .background(.ultraThinMaterial, in: Circle())
          .padding(Theme.Space.s)
          .accessibilityHidden(true)
          .allowsHitTesting(false)
      }
    }
    .accessibilityValue(
      isFavorite
        ? String(localized: "Favorite", comment: "VoiceOver value of a favorite drink") : ""
    )
    .modifier(
      FavoriteMenu(isEnabled: model.book != nil, isFavorite: isFavorite) {
        withAnimation(motion) { model.toggleFavorite(item.id) }
      }
    )
    .onAppear { model.prefetchArt(after: item.id) }
  }

  /// Search, filter chips and the result count; pinned while the cards scroll under it.
  private var controls: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      if showsSearchField {
        SearchField(
          text: $model.query.text, prompt: String(localized: "Search drinks or ingredients"))
      }
      if let interpretation = model.query.interpretation {
        InterpretedChips(interpretation: interpretation) { chip in
          withAnimation(motion) { model.remove(chip) }
        }
        .padding(.horizontal, -Theme.Space.gutter)
        .transition(.opacity)
      }
      ChipRow {
        if model.book != nil {
          TagChip(
            String(
              localized: "Favorites \(model.favoriteIDs.count)",
              comment: "Filter chip on Browse: favorites only, with how many there are"),
            systemImage: model.query.favoritesOnly ? "heart.fill" : "heart",
            isSelected: model.query.favoritesOnly
          ) {
            withAnimation(motion) { model.query.favoritesOnly.toggle() }
          }
          .accessibilityLabel("Favorites")
          .accessibilityValue("\(model.favoriteIDs.count)")
          .accessibilityIdentifier("browse.favorites")
        }
        if model.hasMine {
          TagChip(
            String(localized: "Mine", comment: "Filter chip on Browse: only the user's recipes"),
            systemImage: "person.fill", isSelected: model.query.onlyMine
          ) {
            withAnimation(motion) { model.query.onlyMine.toggle() }
          }
          .accessibilityLabel(
            Text("Mine", comment: "Filter chip on Browse: only the user's recipes")
          )
          .accessibilityHint("Shows only recipes you wrote or remixed")
        }
        ForEach(BrowseFacet.allCases) { facet in
          FacetChip(
            facet: facet, options: model.facetOptions[facet] ?? [], query: $model.query,
            animation: motion)
        }
      }
      .padding(.horizontal, -Theme.Space.gutter)
      HStack(spacing: Theme.Space.m) {
        Text(countText)
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .contentTransition(.numericText(value: Double(model.results.count)))
        if model.isInterpreting {
          Image(systemName: "sparkles")
            .imageScale(.small)
            .foregroundStyle(.textSecondary)
            .symbolEffect(.pulse, isActive: !reduceMotion)
            .accessibilityLabel("Reading your search")
        }
        Spacer()
        if model.query.favoritesOnly, let shareMenu, !model.results.isEmpty {
          shareFavorites(shareMenu)
        }
        if model.query.interpretation != nil || model.isInterpreting || model.tasteQuery != nil {
          Button("Search as keywords") {
            withAnimation(motion) { model.useKeywords() }
          }
          .buttonStyle(.textAction)
        } else if model.query.hasFilters {
          Button("Clear filters") {
            withAnimation(motion) { model.query.clearFilters() }
          }
          .buttonStyle(.textAction)
        }
      }
      .padding(.horizontal, Theme.Space.xs)
      .frame(minHeight: Theme.Space.xxl)
    }
    .padding(.top, Theme.Space.m)
    .padding(.bottom, Theme.Space.s)
  }

  /// Share Favorites, where you're looking at them: the Favorites chip's count line (#194).
  private func shareFavorites(_ shareMenu: ShareMenu) -> some View {
    Button(action: shareMenu.shareBook) {
      if shareMenu.isBusy {
        ProgressView()
      } else {
        Label("Share", systemImage: "square.and.arrow.up")
      }
    }
    .buttonStyle(.textAction)
    .disabled(shareMenu.isBusy)
    .accessibilityLabel("Share Favorites")
    .accessibilityIdentifier("browse.share.favorites")
  }

  private var countText: String {
    let count = model.results.count
    let total = model.items.count
    // "1 of 187 drinks": the noun goes with the last number.
    return model.query.isEmpty
      ? String(localized: "\(count) drinks", comment: "Result count on Browse")
      : String(
        localized: "\(count) of \(total) drinks",
        comment: "Result count on Browse: results of all drinks; the noun agrees with the total")
  }

  private var noResultsMessage: String {
    let text = model.query.text.trimmingCharacters(in: .whitespaces)
    if model.query.interpretation != nil {
      return String(localized: "No drinks fit all of that. Remove a filter or search as keywords.")
    }
    switch (text.isEmpty, model.query.hasFilters) {
    case (false, false):
      return String(localized: "No drinks match “\(text)”. Try another spelling.")
    case (false, true):
      return String(localized: "No drinks match “\(text)” with these filters. Try fewer filters.")
    default: return String(localized: "No drinks match these filters. Try fewer filters.")
    }
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }
}

/// Long-press "Add to / Remove from Favorites" on a card. Skipped without favorites
/// (`browse/stress`), so cards there pay for no context-menu interaction.
private struct FavoriteMenu: ViewModifier {
  let isEnabled: Bool
  let isFavorite: Bool
  let toggle: () -> Void

  func body(content: Content) -> some View {
    if isEnabled {
      content.contextMenu {
        Button(
          Favorites.title(isFavorite: isFavorite),
          systemImage: Favorites.systemImage(isFavorite: isFavorite), action: toggle)
      }
    } else {
      content
    }
  }
}

/// The corner mark on a card for a recipe the user wrote or remixed.
private struct MineMarker: View {
  var body: some View {
    Image(systemName: "person.fill")
      .font(.system(size: 11, weight: .semibold))
      .foregroundStyle(.accent)
      .frame(width: 24, height: 24)
      .background(Circle().fill(Color.dsBackground.opacity(0.55)))
      .accessibilityLabel("My recipe")
  }
}

/// The filters the model read from a sentence, each removable, after a sparkle that marks them
/// as interpreted.
private struct InterpretedChips: View {
  let interpretation: SearchInterpretation
  let remove: (SearchInterpretation.Chip) -> Void

  var body: some View {
    ChipRow {
      Image(systemName: "sparkles")
        .imageScale(.small)
        .foregroundStyle(.textSecondary)
        .accessibilityLabel("Interpreted as")
      ForEach(interpretation.chips, id: \.self) { chip in
        TagChip(chip.title, systemImage: "xmark", isSelected: true) { remove(chip) }
          .accessibilityLabel(chip.title)
          .accessibilityHint("Removes this filter")
      }
    }
  }
}

/// A facet's `MenuChip`: titled with the selection ("Gin", "Gin +1"), its menu toggles values.
private struct FacetChip: View {
  let facet: BrowseFacet
  let options: [BrowseFilterValue]
  @Binding var query: BrowseQuery
  let animation: Animation

  var body: some View {
    let selected = query.selection(facet)
    MenuChip(title(selected), isSelected: !selected.isEmpty) {
      if !selected.isEmpty {
        Button(
          String(
            localized: "Any \(facet.title.lowercased())",
            comment: "Filter menu row that clears the facet, e.g. Any spirit"),
          systemImage: "xmark"
        ) {
          withAnimation(animation) { query.clear(facet) }
        }
        Divider()
      }
      ForEach(options, id: \.self) { value in
        Toggle(
          value.title,
          isOn: Binding(
            get: { query.contains(value) },
            set: { _ in withAnimation(animation) { query.toggle(value) } }
          ))
      }
    }
    .accessibilityLabel(facet.title)
    .accessibilityValue(
      selected.isEmpty
        ? String(localized: "Any", comment: "VoiceOver value of a filter chip with no selection")
        : selected.map(\.title).joined(separator: ", "))
  }

  private func title(_ selected: [BrowseFilterValue]) -> String {
    switch selected.count {
    case 0: facet.title
    case 1: selected[0].title
    default:
      String(
        localized: "\(selected[0].title) +\(selected.count - 1)",
        comment: "Filter chip with several values: the first and how many more, e.g. Gin +1")
    }
  }
}

/// What Share Favorites needs from the sharer.
struct ShareMenu {
  var isBusy: Bool
  var shareBook: () -> Void
}
