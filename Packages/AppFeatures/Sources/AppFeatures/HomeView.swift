import RecipeKit
import SwiftUI

struct HomeView: View {
  enum Destination: Hashable { case recipes, ingredients, search }

  let library: RecipeLibrary
  private let searchQuery: BrowseQuery
  private let interpreter: (any SearchInterpreter)?
  private let book: RecipeBook
  @State private var myBar: MyBarModel
  @State private var selection: Destination
  @State private var sharer: Sharer
  /// A share link the app was opened with.
  @State private var importRequest: ShareImportRequest?
  /// Units, sharing name and current bar, mirrored with iCloud (when the library syncs).
  @State private var preferences: PreferenceSync?

  init(
    library: RecipeLibrary,
    myBar: MyBarModel? = nil,
    selection: Destination = .recipes,
    searchQuery: BrowseQuery = .init(),
    interpreter: (any SearchInterpreter)? = nil, book: RecipeBook? = nil,
    sharer: Sharer? = nil
  ) {
    self.library = library
    self.searchQuery = searchQuery
    self.interpreter = interpreter
    self.book = book ?? library.book
    let model =
      myBar
      ?? MyBarModel(
        recipes: library.recipes, bars: .live(context: library.container.mainContext))
    _myBar = State(initialValue: model)
    _selection = State(initialValue: selection)
    _sharer = State(initialValue: sharer ?? Sharer())
    if selection == .recipes {
      let results = model.results
      let groups = [
        results.canMake, results.missingOne, results.missingTwo, results.missingThreeOrMore,
      ]
      IllustrationCache.prefetch(
        groups.joined().prefix(IllustrationCache.lookahead).lazy.map(\.recipe))
    }
  }

  var body: some View {
    TabView(selection: $selection) {
      Tab("Recipes", systemImage: "wineglass", value: .recipes) {
        RecipesView(recipes: library.recipes, model: myBar)
      }
      Tab("Ingredients", systemImage: "cabinet", value: .ingredients) {
        IngredientsView(model: myBar, recipes: library.recipes)
      }
      Tab(value: .search, role: .search) {
        BrowseView(
          recipes: library.recipes, query: searchQuery, book: book,
          interpreter: interpreter ?? OnDeviceSearchInterpreter(), title: "Search",
          usesTabSearch: true)
      }
    }
    .tabViewSearchActivation(.searchTabSelection)
    .environment(\.bars, myBar.bars)
    .environment(\.recipeBook, book)
    .environment(library)
    .environment(\.sharer, sharer)
    .shareAlerts(sharer)
    .modelContainer(library.container)
    .onChange(of: library.recipes) { _, recipes in myBar.update(recipes: recipes) }
    // After the first frame: iCloud never delays launch. (`.task` alone runs before it.)
    .task {
      await FirstFrame.presented()
      startSync()
    }
    .onChange(of: library.remoteChanges) { reloadFromStore() }
    .onOpenURL { url in
      if let id = ShareLinks.shareID(in: url) { importRequest = ShareImportRequest(id: id) }
    }
    .sheet(item: $importRequest) { request in
      ShareImportView(
        model: ShareImportModel(shareID: request.id, library: library, client: LiveShareClient())
      )
      .lowLightTheme()
    }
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
