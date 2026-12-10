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
      if !isInterpreting { results = query.apply(to: items, saved: savedIDs) }
    }
  }
  private(set) var results: [BrowseItem] {
    didSet { resultIndex = nil }
  }
  /// Position of each result, built on first use after `results` changes (for art prefetch).
  @ObservationIgnored private var resultIndex: [RecipeID: Int]?
  /// "My book", shared with Recipe detail's bookmark. `nil` hides the Saved chip and markers.
  let book: RecipeBook?
  /// The book's recipe IDs, mirrored so the filter and card markers don't scan entries per row.
  private(set) var savedIDs: Set<RecipeID>
  /// The model is reading the current text; results are the previous ones until it answers.
  private(set) var isInterpreting = false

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
    let savedIDs = Self.ids(in: book)
    self.savedIDs = savedIDs
    vocabulary = IngredientVocabulary(recipes: recipes)
    self.interpreter = interpreter
    self.query = query
    results = query.apply(to: items, saved: savedIDs)
  }

  func isSaved(_ id: RecipeID) -> Bool { savedIDs.contains(id) }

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

  /// Adds the recipe to the book, or removes it.
  func toggleSaved(_ id: RecipeID) {
    guard let book else { return }
    if book.contains(id) { book.remove(id) } else { book.add(id) }
    bookDidChange()
  }

  /// Re-reads the book after it changed elsewhere (the bookmark on Recipe detail).
  func bookDidChange() {
    let ids = Self.ids(in: book)
    guard ids != savedIDs else { return }
    savedIDs = ids
    if query.savedOnly && !isInterpreting { results = query.apply(to: items, saved: savedIDs) }
  }

  private static func ids(in book: RecipeBook?) -> Set<RecipeID> {
    Set(book?.entries.map(\.recipeID) ?? [])
  }

  /// Swaps in the library's current recipes (after the user adds, edits or deletes one).
  func update(recipes: [Recipe]) {
    items = recipes.map(BrowseItem.init)
    facetOptions = Self.facetOptions(recipes)
    hasMine = recipes.contains(where: \.isUserRecipe)
    if !hasMine { query.onlyMine = false }
    vocabulary = IngredientVocabulary(recipes: recipes)
    savedIDs = Self.ids(in: book)
    if !isInterpreting { results = query.apply(to: items, saved: savedIDs) }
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
    interpretTask?.cancel()
    isInterpreting = false
    query.interpretation = nil
    results = query.apply(to: items, saved: savedIDs)
  }

  /// Waits for the interpretation of the current text, if one is running. For tests.
  func settle() async { await interpretTask?.value }

  private func textDidChange() {
    interpretTask?.cancel()
    query.interpretation = nil
    let text = query.text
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

  private func show(_ interpretation: SearchInterpretation?) {
    query.interpretation = interpretation
    results = query.apply(to: items, saved: savedIDs)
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
  @State private var creatingRecipe = false
  /// Creating recipes needs the library; routes without one show no "+".
  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?
  /// Siri's "open this recipe" (normal launch only).
  @Environment(AppNavigator.self) private var navigator: AppNavigator?
  @Environment(\.recipeBook) private var book
  @Environment(\.sharer) private var sharer
  @AppStorage(VolumeUnit.storageKey) private var volumeUnit = VolumeUnit.localeDefault

  init(
    recipes: [Recipe], query: BrowseQuery = .init(), book: RecipeBook? = nil,
    path: [Recipe] = [], interpreter: any SearchInterpreter = NoSearchInterpreter()
  ) {
    self.recipes = recipes
    _model = State(
      initialValue: BrowseModel(
        recipes: recipes, query: query, book: book, interpreter: interpreter))
    _path = State(initialValue: NavigationPath(path))
  }

  var body: some View {
    NavigationStack(path: $path) {
      BrowseContent(
        model: model, create: library == nil ? nil : { creatingRecipe = true },
        shareMenu: shareMenu
      )
      .toolbar(.hidden, for: .navigationBar)
      .catalogRecipeDestinations(recipes: recipes)
    }
    .environment(\.recipeBook, model.book)
    .onChange(of: model.book?.entries) { model.bookDidChange() }
    .onChange(of: recipes) { _, recipes in model.update(recipes: recipes) }
    .onChange(of: navigator?.pending, initial: true) { _, pending in
      guard case .recipe(let id) = pending, let recipe = recipes.first(where: { $0.id == id })
      else { return }
      path = NavigationPath([recipe])
      navigator?.pending = nil
    }
    .sheet(isPresented: $creatingRecipe) {
      FreeformRecipeView(
        parser: makeParser(),
        voice: RecipeVoiceSession(
          mode: .new, preference: StoredRecipeVoicePreference(),
          permissions: DeviceRecipeVoicePermissions(), capture: DeviceRecipeVoiceCapture())
      ) { saved in path.append(saved) }
      .lowLightTheme()
    }
  }

  /// Matches names to the catalog and to every ingredient line in the library (IBA, classics
  /// and the user's own).
  private func makeParser() -> RecipeDraftParser {
    let names = Set(recipes.flatMap { $0.ingredients.map(\.name) })
    return RecipeDraftParser(knownIngredientNames: names.sorted())
  }

  /// The Library's share menu: share My book, and the name shares are sent with. `nil` (no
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
}

private struct BrowseContent: View {
  @Bindable var model: BrowseModel
  /// Opens the editor for a new recipe; `nil` hides the "+".
  var create: (() -> Void)?
  /// `nil` hides the share menu.
  var shareMenu: ShareMenu?
  @Namespace private var cardNamespace
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private let columns = Array(
    repeating: GridItem(.flexible(), spacing: Theme.Space.cardGap, alignment: .top), count: 2)

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        LazyVGrid(columns: columns, spacing: Theme.Space.cardGap) {
          ForEach(model.results) { item in
            card(item)
          }
        }
        .padding(.horizontal, Theme.Space.gutter)
        if model.results.isEmpty && !model.isInterpreting && model.query.isOnlySaved {
          EmptyState(
            "Your book is empty", systemImage: "bookmark",
            message: "Tap the bookmark on a recipe to save it here.",
            actionTitle: "Show all drinks"
          ) {
            withAnimation(motion) { model.query.savedOnly = false }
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
    // The title, search and filters stay put; the system's edge effect keeps cards from showing
    // through under them and the status bar.
    .safeAreaBar(edge: .top) {
      VStack(alignment: .leading, spacing: 0) {
        titleRow
        controls
          .padding(.horizontal, Theme.Space.gutter)
      }
    }
    .scrollEdgeEffectStyle(.hard, for: .top)
    .background(Color.dsBackground)
  }

  private var titleRow: some View {
    HStack(alignment: .center) {
      Text("Library")
        .textStyle(.display)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: Theme.Space.m)
      Menu {
        ArtStylePicker()
      } label: {
        GlassIconLabel(systemImage: "paintpalette")
      }
      .accessibilityLabel("Art Style")
      .accessibilityIdentifier("browse.art-style")
      if let shareMenu {
        Menu {
          Button(
            shareMenu.bookCount == 0 ? "Share My Book (empty)" : "Share My Book",
            systemImage: "bookmark", action: shareMenu.shareBook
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
          GlassIconLabel(systemImage: "square.and.arrow.up", isBusy: shareMenu.isBusy)
        }
        .accessibilityLabel("Share")
        .accessibilityIdentifier("browse.share")
      }
      if let create {
        GlassIconButton("New recipe", systemImage: "plus", action: create)
      }
    }
    .padding(.leading, Theme.Space.gutter + Theme.Space.xs)
    .padding(.trailing, Theme.Space.gutter)
    .padding(.top, Theme.Space.s)
  }

  private func card(_ item: BrowseItem) -> some View {
    let isSaved = model.isSaved(item.id)
    return CardNavigationLink(
      value: item.recipe, namespace: cardNamespace,
      headroom: Appearance.shared.current.plateStyle == nil ? 0 : RecipeHeader.zoomHeadroom
    ) {
      RecipeCard(item.recipe.name, artwork: item.artwork) {
        if item.recipe.isUserRecipe { MineMarker() }
      }
    }
    .buttonStyle(.plain)
    .overlay(alignment: .topTrailing) {
      if isSaved {
        Image(systemName: "bookmark.fill")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(.accent)
          .padding(Theme.Space.s)
          .background(.ultraThinMaterial, in: Circle())
          .padding(Theme.Space.s)
          .accessibilityHidden(true)
          .allowsHitTesting(false)
      }
    }
    .accessibilityValue(isSaved ? "In my book" : "")
    .modifier(
      SaveMenu(isEnabled: model.book != nil, isSaved: isSaved) {
        withAnimation(motion) { model.toggleSaved(item.id) }
      }
    )
    .onAppear { model.prefetchArt(after: item.id) }
  }

  /// Search, filter chips and the result count; pinned while the cards scroll under it.
  private var controls: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      SearchField(text: $model.query.text, prompt: "Search drinks or ingredients")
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
            "Saved \(model.savedIDs.count)", systemImage: "bookmark",
            isSelected: model.query.savedOnly
          ) {
            withAnimation(motion) { model.query.savedOnly.toggle() }
          }
          .accessibilityLabel("Saved")
          .accessibilityValue("\(model.savedIDs.count) in my book")
          .accessibilityIdentifier("browse.saved")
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
        if model.query.interpretation != nil || model.isInterpreting {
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

/// Long-press "Save / Remove from my book" on a card. Skipped without a book (`browse/stress`), so
/// cards there pay for no context-menu interaction.
private struct SaveMenu: ViewModifier {
  let isEnabled: Bool
  let isSaved: Bool
  let toggle: () -> Void

  func body(content: Content) -> some View {
    if isEnabled {
      content.contextMenu {
        Button(
          isSaved ? "Remove from my book" : "Save to my book",
          systemImage: isSaved ? "bookmark.slash" : "bookmark", action: toggle)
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

/// Normal launch: Browse over the live library.
struct LibraryHomeView: View {
  let library: RecipeLibrary

  var body: some View {
    BrowseView(
      recipes: library.recipes, book: library.book, interpreter: OnDeviceSearchInterpreter()
    )
    .modelContainer(library.container)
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
