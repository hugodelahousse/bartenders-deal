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
    results = query.apply(to: items, favorites: favoriteIDs)
  }

  func isFavorite(_ id: RecipeID) -> Bool { favoriteIDs.contains(id) }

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
    guard let tasteQuery else { return query.apply(to: items, favorites: favoriteIDs) }
    let byID = Dictionary(items.map { ($0.id, $0) }) { first, _ in first }
    var kinships: [RecipeID: Double] = [:]
    if let anchor = tasteQuery.anchor {
      if kinship == nil { kinship = DrinkKinship(recipes: items.map(\.recipe)) }
      kinships = kinship?.kinships(to: anchor) ?? [:]
    }
    let ranked = tasteQuery.rank(tastes, kinship: kinships, limit: Self.tasteResultLimit)
      .compactMap { byID[$0] }
    var filters = query
    filters.text = ""
    filters.interpretation = nil
    let results = filters.apply(to: ranked, favorites: favoriteIDs)
    let anchor = tasteQuery.anchor.flatMap { tastes[$0] }
    tasteNotes = Dictionary(
      uniqueKeysWithValues: results.compactMap { item -> (RecipeID, String)? in
        guard let taste = tastes[item.id] else { return nil }
        if let anchor {
          let note = Self.tasteNote(taste, anchor: anchor, shifts: tasteQuery.shifts)
          return note.map { (item.id, $0) }
        }
        let words = taste.headline().map(\.title)
        return words.isEmpty ? nil : (item.id, words.joined(separator: " · "))
      })
    return results
  }

  static let tasteResultLimit = 20

  /// How a result compares with the drink it's like: what was asked first ("Lighter"), then the
  /// clearest other difference ("Lighter · more herbal"). `nil` when it's just alike.
  static func tasteNote(
    _ taste: Taste, anchor: Taste, shifts: [TasteAxis: TasteDirection], threshold: Double = 0.15
  ) -> String? {
    var words = TasteAxis.allCases.compactMap { axis in shifts[axis].map(axis.comparison) }
    let other = TasteAxis.allCases.filter { shifts[$0] == nil }
      .map { ($0, taste[$0] - anchor[$0]) }
      .max { abs($0.1) < abs($1.1) }
    if let (axis, delta) = other, abs(delta) >= threshold {
      words.append(axis.comparison(delta < 0 ? .less : .more))
    }
    guard let first = words.first else { return nil }
    return ([first.prefix(1).uppercased() + first.dropFirst()] + words.dropFirst())
      .joined(separator: " · ")
  }

  /// The text as a taste search, if it is one and taste searches are on.
  private func readTaste(_ text: String) -> TasteQuery? {
    guard !tastes.isEmpty, text != keywordText else { return nil }
    let names = Dictionary(items.map { ($0.id, $0.recipe.name) }) { first, _ in first }
    return TasteQuery.parse(text, names: names)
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
    return !items.contains { $0.match(terms) == .name }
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
    title: String = "Library", usesTabSearch: Bool = false,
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

  /// The Library's share menu: share your favorites, and the name shares are sent with. `nil` (no
  /// menu) without a sharer (routes).
  private var shareMenu: ShareMenu? {
    guard let sharer else { return nil }
    let recipes = (book?.entries ?? []).compactMap { library?.recipe(id: $0.recipeID) }
    return ShareMenu(
      bookCount: recipes.count, displayName: sharer.displayName, isBusy: sharer.isBusy,
      shareBook: { [volumeUnit] in
        Task { await sharer.share(.book(recipes), volumeUnit: volumeUnit) }
      },
      editName: { sharer.editDisplayName() }, sync: library?.sync?.status)
  }

  @ViewBuilder private var content: some View {
    let content = BrowseContent(
      model: model, title: title, showsSearchField: !usesTabSearch,
      create: library == nil ? nil : { creatingRecipe = true }, shareMenu: shareMenu,
      availability: availability, explore: explore)
    if usesTabSearch {
      content.searchable(
        text: $model.query.text,
        prompt: explore == nil ? "Search drinks or ingredients" : "Like a Negroni, but lighter…")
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

  private let columns = Array(
    repeating: GridItem(.flexible(), spacing: Theme.Space.cardGap, alignment: .top), count: 2)

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        if let explore, model.query.isEmpty {
          ExploreSections(
            explore: explore.explore(favorites: model.favoriteIDs), favorites: model.book
          )
          .padding(.top, Theme.Space.m)
          SectionHeader("All drinks")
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
            "No favorites yet", systemImage: "heart",
            message: "Tap the heart on a drink you love. Your favorites show here and in Recipes.",
            actionTitle: "Show all drinks"
          ) {
            withAnimation(motion) { model.query.favoritesOnly = false }
          }
          .padding(.top, Theme.Space.section)
        } else if model.results.isEmpty && !model.isInterpreting {
          EmptyState(
            "Nothing on the menu", systemImage: "wineglass",
            message: noResultsMessage,
            actionTitle: "Clear search and filters"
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
    .background(Color.dsBackground)
  }

  /// The title and the page's menus, in the navigation bar. A real bar, not a hidden one with a
  /// header in the content: a hidden root bar loses the pushed page's bar when a zoom back-swipe
  /// is cancelled (#137).
  @ToolbarContentBuilder private var titleBar: some ToolbarContent {
    ToolbarItem(placement: .largeTitle) {
      Text(title)
        .textStyle(.display)
        .foregroundStyle(.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, Theme.Space.xs)
        .accessibilityAddTraits(.isHeader)
    }
    ToolbarItem(placement: .topBarTrailing) {
      ArtStyleMenu()
        .accessibilityIdentifier("browse.art-style")
    }
    if let shareMenu {
      ToolbarItem(placement: .topBarTrailing) {
        Menu {
          Button(
            shareMenu.bookCount == 0 ? "Share Favorites (none yet)" : "Share Favorites",
            systemImage: "heart", action: shareMenu.shareBook
          )
          .disabled(shareMenu.bookCount == 0)
          Divider()
          Button(action: shareMenu.editName) {
            Label(
              shareMenu.displayName.map { "Sharing as \($0)" } ?? "Set Your Sharing Name",
              systemImage: "person.crop.circle")
          }
          .accessibilityIdentifier("browse.share.name")
          if let sync = shareMenu.sync {
            Section {
              // A status line, not an action. Menus only render buttons with a subtitle.
              Button {
              } label: {
                Label {
                  Text(sync.title)
                  if let detail = sync.detail { Text(detail) }
                } icon: {
                  Image(systemName: sync.systemImage)
                }
              }
              .disabled(true)
              .accessibilityIdentifier("browse.sync")
            }
          }
        } label: {
          if shareMenu.isBusy {
            ProgressView()
          } else {
            Image(systemName: "square.and.arrow.up")
          }
        }
        .tint(.textPrimary)
        .accessibilityLabel("Share")
        .accessibilityIdentifier("browse.share")
      }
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
        item.recipe.name, artwork: item.artwork,
        meta: model.tasteNotes[item.id] ?? availability?(item.id)
      ) {
        if item.recipe.isUserRecipe { MineMarker() }
      }
      .cardZoomSource(item.recipe.id, in: cardNamespace)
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
    .accessibilityValue(isFavorite ? "Favorite" : "")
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
        SearchField(text: $model.query.text, prompt: "Search drinks or ingredients")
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
            "Favorites \(model.favoriteIDs.count)",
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
          TagChip("Mine", systemImage: "person.fill", isSelected: model.query.onlyMine) {
            withAnimation(motion) { model.query.onlyMine.toggle() }
          }
          .accessibilityLabel("Mine")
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

  private var countText: String {
    let count = model.results.count
    let noun = count == 1 ? "drink" : "drinks"
    return model.query.isEmpty ? "\(count) \(noun)" : "\(count) of \(model.items.count) \(noun)"
  }

  private var noResultsMessage: String {
    let text = model.query.text.trimmingCharacters(in: .whitespaces)
    if model.query.interpretation != nil {
      return "No drinks fit all of that. Remove a filter or search as keywords."
    }
    switch (text.isEmpty, model.query.hasFilters) {
    case (false, false): return "No drinks match “\(text)”. Try another spelling."
    case (false, true): return "No drinks match “\(text)” with these filters. Try fewer filters."
    default: return "No drinks match these filters. Try fewer filters."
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
        Button("Any \(facet.title.lowercased())", systemImage: "xmark") {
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
    .accessibilityValue(selected.isEmpty ? "Any" : selected.map(\.title).joined(separator: ", "))
  }

  private func title(_ selected: [BrowseFilterValue]) -> String {
    switch selected.count {
    case 0: facet.title
    case 1: selected[0].title
    default: "\(selected[0].title) +\(selected.count - 1)"
    }
  }
}

/// What the Library's share menu needs from the sharer.
struct ShareMenu {
  var bookCount: Int
  var displayName: String?
  var isBusy: Bool
  var shareBook: () -> Void
  var editName: () -> Void
  /// iCloud sync, shown at the bottom of the menu (`nil`: not shown, e.g. routes without sync).
  var sync: CloudSync.Status? = nil
}
