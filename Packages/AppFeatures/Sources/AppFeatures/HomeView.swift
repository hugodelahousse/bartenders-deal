import CoreSpotlight
import MakeItKit
import RecipeKit
import ShareInboxKit
import SwiftUI

struct HomeView: View {
  enum Destination: Hashable { case recipes, ingredients, search }

  let library: RecipeLibrary
  private let services: AppServices?
  private let navigator: AppNavigator
  private let searchQuery: BrowseQuery
  private let interpreter: any SearchInterpreter
  private let book: RecipeBook
  /// The device's history and list in the app; throwaway ones for routes (no device state).
  private let madeDrinks: MadeDrinks?
  private let shoppingList: ShoppingList
  @State private var myBar: MyBarModel
  /// Undo for list and bar edits (a toast, and shake to undo).
  @State private var edits: Edits
  @Environment(\.undoManager) private var undoManager
  @State private var selection: Destination
  @State private var sharer: Sharer
  /// A share link the app was opened with.
  @State private var importRequest: ShareImportRequest?
  @State private var making: Recipe?
  @State private var reviewing: RecipeDraft?
  /// A page shared from Safari that couldn't be read: "describe it" opens over the blank editor.
  @State private var unreadPage: RecipeEditorView.DescribeStart?
  /// A shared page being read.
  @State private var readingPage = false
  @Environment(\.scenePhase) private var scenePhase
  /// Units, sharing name and current bar, mirrored with iCloud (when the library syncs).
  @State private var preferences: PreferenceSync?
  /// The first-run onboarding, over everything until it's finished or skipped (#157).
  @State private var onboarding: OnboardingModel?
  private let onboardingGate: OnboardingGate?

  init(services: AppServices) {
    self.init(library: services.library, services: services)
  }

  init(
    library: RecipeLibrary,
    services: AppServices? = nil,
    myBar: MyBarModel? = nil,
    selection: Destination = .recipes,
    searchQuery: BrowseQuery = .init(),
    interpreter: (any SearchInterpreter)? = nil, book: RecipeBook? = nil,
    sharer: Sharer? = nil,
    navigator: AppNavigator? = nil,
    shoppingList: ShoppingList? = nil,
    onboardingGate: OnboardingGate? = nil
  ) {
    self.library = library
    self.services = services
    self.navigator = services?.navigator ?? navigator ?? AppNavigator()
    self.searchQuery = searchQuery
    // Made here, not in `body`: getting the system language model isn't free, and the Search
    // tab keeps the first one it's given.
    self.interpreter = interpreter ?? OnDeviceSearchInterpreter()
    let book = book ?? library.book
    self.book = book
    // Hearts from before Favorites, kept on the device, join the synced favorites once.
    if services != nil { LovedDrinksMigration.run(defaults: .standard, into: book) }
    madeDrinks = services == nil ? nil : .shared
    self.shoppingList = shoppingList ?? (services == nil ? .preview() : .shared)
    let model =
      myBar
      ?? MyBarModel(
        recipes: library.recipes, bars: services?.bars ?? BarStore())
    LaunchTrace.mark("bar matched")
    _myBar = State(initialValue: model)
    _edits = State(initialValue: Edits(list: self.shoppingList, bars: model.bars))
    _selection = State(initialValue: selection)
    // Shown to anyone who hasn't seen it, existing users included, over their own bar. Routes
    // (no services) never read the device's flag.
    let gate = onboardingGate ?? (services == nil ? nil : OnboardingGate(defaults: .standard))
    self.onboardingGate = gate
    _onboarding = State(
      initialValue: gate?.isNeeded == true
        ? OnboardingModel(bar: model, favorites: book) : nil)
    _sharer = State(initialValue: sharer ?? Sharer())
    if selection == .recipes {
      Artwork.prefetch(
        model.results.all.prefix(Artwork.lookahead).lazy.map(\.recipe), slot: .centered)
    }
    LaunchTrace.mark("home ready")
  }

  var body: some View {
    TabView(selection: $selection) {
      Tab("Recipes", systemImage: "wineglass", value: .recipes) {
        RecipesView(
          recipes: library.recipes, model: myBar, isSelected: selection == .recipes,
          madeDrinks: madeDrinks)
      }
      Tab("Ingredients", systemImage: "cabinet", value: .ingredients) {
        IngredientsView(model: myBar)
      }
      Tab(value: .search, role: .search) {
        BrowseView(
          recipes: library.recipes, query: searchQuery, book: book,
          interpreter: interpreter,
          title: String(localized: "Search", comment: "Title of the Search tab"),
          usesTabSearch: true,
          availability: { [myBar] id in
            // Journey 2: results say whether the current bar makes them.
            myBar.match(for: id).flatMap {
              CoverageText.resultLine(for: $0, barIsEmpty: myBar.bar.isEmpty)
            }
          },
          // Journey 6: before you type, Explore.
          explore: ExploreSource(model: myBar, madeDrinks: madeDrinks))
      }
    }
    .tabViewSearchActivation(.searchTabSelection)
    .accessibilityHidden(onboarding != nil)
    .environment(\.bars, myBar.bars)
    .environment(\.recipeBook, book)
    .environment(shoppingList)
    .environment(\.edits, edits)
    .overlay(alignment: .bottom) { UndoToastView(edits: edits) }
    .onChange(of: undoManager, initial: true) { _, manager in edits.undoManager = manager }
    .environment(library)
    .environment(navigator)
    .environment(\.sharer, sharer)
    .environment(\.reviewPrompt, services == nil ? nil : .shared)
    .shareAlerts(sharer)
    .modelContainer(library.container)
    .onChange(of: library.recipes) { _, recipes in
      myBar.update(recipes: recipes)
      services?.entitiesDidChange()
    }
    .onChange(of: myBar.bars.current) { old, new in shoppingList.barChanged(from: old, to: new) }
    .task {
      await FirstFrame.presented()
      startSync()
      services?.entitiesDidChange()
    }
    .onChange(of: library.remoteChanges) { reloadFromStore() }
    .onChange(of: navigator.pending, initial: true) { _, pending in open(pending) }
    .onOpenURL { url in
      if let id = ShareLinks.shareID(in: url) {
        // A share link wins; the onboarding comes back next launch.
        onboarding = nil
        importRequest = ShareImportRequest(id: id)
      }
    }
    .onContinueUserActivity(RecipeActivity.type) { activity in
      // Handoff from the recipe page on another device.
      if let id = RecipeActivity.recipeID(in: activity) { navigator.open(.recipe(id)) }
    }
    .onContinueUserActivity(CSSearchableItemActionType) { activity in
      // A cocktail tapped in Spotlight.
      if let id = RecipeActivity.recipeID(in: activity) { navigator.open(.recipe(id)) }
    }
    .sheet(item: $importRequest) { request in
      ShareImportView(
        model: ShareImportModel(shareID: request.id, library: library, client: LiveShareClient())
      )
      .lowLightTheme()
    }
    .onChange(of: scenePhase, initial: true) { _, phase in
      if phase == .active { Task { await openSharedPage() } }
    }
    .sheet(item: $reviewing, onDismiss: { Task { await openSharedPage() } }) { draft in
      // Siri's "Add a cocktail" lands here, already filled in; "describe it" stays available.
      RecipeEditorView(
        draft: draft, describeParser: RecipeDraftParser(recipes: library.recipes),
        describing: draft.sourceURL == nil && draft.sourceText == nil ? unreadPage : nil
      ) { saved in navigator.open(.recipe(saved.id)) }
      // This sheet hangs outside the tabs' environment: without the library, Save stays off.
      .environment(library)
      .lowLightTheme()
    }
    .fullScreenCover(item: $making) { recipe in
      MakeItView(
        recipe: recipe, volumeUnit: .preferred, center: .shared,
        gathering: MakeItCenter.shared.session.map { $0.recipeID != recipe.id || $0.isFinished }
          ?? true
      )
      .lowLightTheme()
    }
    .overlay {
      if let onboarding {
        OnboardingView(model: onboarding, finish: finishOnboarding)
          // VoiceOver stays in the onboarding, not the tabs under it.
          .accessibilityAddTraits(.isModal)
          .transition(.opacity)
      }
    }
  }

  /// Finished or skipped: never again on this device, and Recipes shows what the bar makes.
  private func finishOnboarding() {
    onboardingGate?.complete()
    withAnimation(Theme.Motion.standard) {
      selection = .recipes
      onboarding = nil
    }
  }

  private func open(_ destination: AppNavigator.Destination?) {
    // Siri or Shortcuts asked for a screen: show it; the onboarding comes back next launch.
    if destination != nil { onboarding = nil }
    switch destination {
    case nil: return
    case .recipe:
      making = nil
      reviewing = nil
      importRequest = nil
      selection = .recipes
      return
    case .search:
      // The Search tab reads the text itself (`BrowseView`).
      making = nil
      reviewing = nil
      importRequest = nil
      selection = .search
      return
    case .ingredients:
      making = nil
      reviewing = nil
      selection = .ingredients
    case .makeIt(let id):
      reviewing = nil
      making = library.recipe(id: id)
    case .editor(let draft):
      making = nil
      reviewing = draft
    }
    navigator.pending = nil
  }

  /// The next page waiting from the share extension, read and opened for review. Never over
  /// something the user is in the middle of: it waits for the next time the app opens.
  private func openSharedPage() async {
    guard services != nil, !readingPage, reviewing == nil, making == nil, importRequest == nil,
      let inbox = ShareInbox.shared, let item = inbox.next()
    else { return }
    readingPage = true
    defer { readingPage = false }
    let importer = RecipeURLImporter(
      parser: RecipeDraftParser(recipes: library.recipes),
      knownNames: library.recipes.map(\.name))
    var draft = RecipeDraft.new()
    var unread: RecipeEditorView.DescribeStart?
    do {
      draft = RecipeDraft(imported: try await importer.importRecipe(from: item.page))
    } catch {
      unread = .init(text: item.page.url.absoluteString, problem: error.localizedDescription)
    }
    // Something else opened while the page was read: leave it in the inbox.
    guard reviewing == nil, making == nil, importRequest == nil else { return }
    inbox.remove(item)
    onboarding = nil
    unreadPage = unread
    reviewing = draft
  }

  private func startSync() {
    guard library.sync != nil, preferences == nil else { return }
    library.startSync()
    let preferences = PreferenceSync { [library] in library.applyRemoteChanges() }
    preferences.start()
    self.preferences = preferences
  }

  /// Another device changed bars or preferences: show them.
  private func reloadFromStore() {
    myBar.bars.apply(BarStorage.load(from: library.container.mainContext, defaults: .standard))
    sharer.reloadDisplayName()
    shoppingList.reload()
  }
}

/// Waits for the display refresh after the current frame, for work that shouldn't delay it.
@MainActor
private enum FirstFrame {
  static func presented() async {
    await withCheckedContinuation { continuation in
      _ = FrameTicker { _ in
        continuation.resume()
        return false
      }
    }
  }
}
