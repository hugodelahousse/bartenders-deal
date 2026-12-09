import SwiftUI

/// Normal launch: the app's tabs over the live library.
struct HomeView: View {
  let library: RecipeLibrary
  @State private var myBar: MyBarModel
  @State private var sharer = Sharer()
  /// A share link the app was opened with.
  @State private var importRequest: ShareImportRequest?

  init(library: RecipeLibrary) {
    self.library = library
    _myBar = State(initialValue: MyBarModel(recipes: library.recipes, bars: .live()))
  }

  var body: some View {
    TabView {
      Tab("Library", systemImage: "books.vertical") { LibraryHomeView(library: library) }
      Tab("My Bar", systemImage: "wineglass") { MyBarView(model: myBar) }
      Tab("Catalog", systemImage: "square.grid.2x2") {
        CatalogBrowseView(recipes: library.recipes)
      }
    }
    .environment(\.bars, myBar.bars)
    .environment(library)
    .environment(\.sharer, sharer)
    .shareAlerts(sharer)
    .onChange(of: library.recipes) { _, recipes in myBar.update(recipes: recipes) }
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
}
