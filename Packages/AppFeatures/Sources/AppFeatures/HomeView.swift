import MakeItKit
import RecipeKit
import SwiftUI

/// Normal launch: the app's tabs over the live library and bars (`AppServices`), shared with Siri.
/// Screens Siri asks for (`AppNavigator`) open here.
struct HomeView: View {
  let services: AppServices
  @State private var myBar: MyBarModel
  @State private var tab: HomeTab = .library
  /// Siri's "Start making…".
  @State private var making: Recipe?
  /// Siri's "Add a cocktail": the parsed draft, for review.
  @State private var reviewing: RecipeDraft?
  @State private var sharer = Sharer()
  /// A share link the app was opened with.
  @State private var importRequest: ShareImportRequest?
  /// Units, sharing name and current bar, mirrored with iCloud (when the library syncs).
  @State private var preferences: PreferenceSync?

  enum HomeTab: Hashable { case library, myBar, catalog }

  init(services: AppServices) {
    self.services = services
    _myBar = State(
      initialValue: MyBarModel(recipes: services.library.recipes, bars: services.bars))
    // The Library tab opens first: decode its first screen of art while the rest launches.
    IllustrationCache.prefetch(services.library.recipes.prefix(IllustrationCache.lookahead))
  }

  private var library: RecipeLibrary { services.library }
  private var navigator: AppNavigator { services.navigator }

  var body: some View {
    TabView(selection: $tab) {
      Tab("Library", systemImage: "books.vertical", value: .library) {
        LibraryHomeView(library: library)
      }
      Tab("My Bar", systemImage: "wineglass", value: .myBar) { MyBarView(model: myBar) }
      Tab("Catalog", systemImage: "square.grid.2x2", value: .catalog) {
        CatalogBrowseView(recipes: library.recipes)
      }
    }
    .environment(\.bars, myBar.bars)
    .environment(library)
    .environment(navigator)
    .environment(\.sharer, sharer)
    .shareAlerts(sharer)
    .onChange(of: library.recipes) { _, recipes in
      myBar.update(recipes: recipes)
      services.entitiesDidChange()
    }
    .onChange(of: myBar.bars.bars) { services.entitiesDidChange() }
    // After the first frame: iCloud and Spotlight never delay launch. (`.task` alone runs before
    // it.)
    .task {
      await FirstFrame.presented()
      startSync()
      services.entitiesDidChange()
    }
    .onChange(of: library.remoteChanges) { reloadFromStore() }
    .onChange(of: navigator.pending, initial: true) { _, pending in open(pending) }
    .onOpenURL { url in
      if let id = ShareLinks.shareID(in: url) { importRequest = ShareImportRequest(id: id) }
    }
    .sheet(item: $importRequest) { request in
      ShareImportView(
        model: ShareImportModel(shareID: request.id, library: library, client: LiveShareClient())
      )
      .lowLightTheme()
    }
    .sheet(item: $reviewing) { draft in
      RecipeEditorView(draft: draft) { saved in navigator.open(.recipe(saved.id)) }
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
  }

  /// Shows what Siri asked for. A recipe is pushed by the Library tab's Browse (it owns the path).
  private func open(_ destination: AppNavigator.Destination?) {
    switch destination {
    case nil: return
    case .recipe:
      making = nil
      reviewing = nil
      importRequest = nil
      tab = .library
      return  // BrowseView pushes it and clears it.
    case .makeIt(let id):
      reviewing = nil
      making = library.recipe(id: id)
    case .editor(let draft):
      making = nil
      reviewing = draft
    }
    navigator.pending = nil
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
