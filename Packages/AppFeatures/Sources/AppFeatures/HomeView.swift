import SwiftUI

/// Normal launch: the app's tabs over the live library.
struct HomeView: View {
  let library: RecipeLibrary
  @State private var myBar: MyBarModel

  init(library: RecipeLibrary) {
    self.library = library
    _myBar = State(initialValue: .live(recipes: library.recipes))
  }

  var body: some View {
    TabView {
      Tab("Library", systemImage: "books.vertical") { LibraryHomeView(library: library) }
      Tab("My Bar", systemImage: "wineglass") { MyBarView(model: myBar) }
      Tab("Catalog", systemImage: "books.vertical") { CatalogBrowseView() }
    }
    .environment(library)
    .onChange(of: library.recipes) { _, recipes in myBar.update(recipes: recipes) }
  }
}
