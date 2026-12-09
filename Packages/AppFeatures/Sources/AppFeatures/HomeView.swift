import MakeItKit
import RecipeKit
import SwiftUI

/// Normal launch: the app's tabs over the live library and bars (`AppServices`), shared with Siri.
/// Screens Siri asks for (`AppNavigator`) open here.
struct HomeView: View {
  let services: AppServices
  @State private var myBar: MyBarModel
  @State private var tab: HomeTab = .library
  @State private var making: Recipe?
  @State private var reviewing: RecipeDraft?

  enum HomeTab: Hashable { case library, myBar, catalog }

  init(services: AppServices) {
    self.services = services
    _myBar = State(
      initialValue: MyBarModel(recipes: services.library.recipes, bars: services.bars))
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
    .onChange(of: library.recipes) { _, recipes in
      myBar.update(recipes: recipes)
      services.entitiesDidChange()
    }
    .onChange(of: myBar.bars.bars) { services.entitiesDidChange() }
    .task { services.entitiesDidChange() }
    .onChange(of: navigator.pending, initial: true) { _, pending in open(pending) }
    .fullScreenCover(item: $making) { recipe in
      MakeItView(
        recipe: recipe, volumeUnit: .preferred, center: .shared,
        gathering: MakeItCenter.shared.session.map { $0.recipeID != recipe.id || $0.isFinished }
          ?? true
      )
      .lowLightTheme()
    }
    .sheet(item: $reviewing) { draft in
      RecipeEditorView(draft: draft) { saved in navigator.open(.recipe(saved.id)) }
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
      tab = .library
      return  // BrowseView takes it from here and clears it.
    case .makeIt(let id):
      reviewing = nil
      making = library.recipe(id: id)
    case .editor(let draft):
      making = nil
      reviewing = draft
    }
    navigator.pending = nil
  }
}
