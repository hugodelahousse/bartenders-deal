import SwiftUI

/// A screen that `scripts/shot <id>` can open directly and that `RouteSnapshotTests` snapshots
/// in light and dark mode. Register every screen worth looking at in `Routes.all`.
///
/// Route builders must be deterministic: build the screen from `Fixtures` (the bundled seed in an
/// in-memory store), never from the network, the clock, or on-device state.
///
/// Naming: `<screen>` or `<screen>/<variant>`, where a variant is a recipe ID (`detail/iba.negroni`)
/// or a data shape (`browse/stress`).
public struct Route: Identifiable, Sendable {
  public let id: String
  private let build: @MainActor @Sendable () -> AnyView

  public init<Content: View>(
    _ id: String, @ViewBuilder _ build: @escaping @MainActor @Sendable () -> Content
  ) {
    self.id = id
    // Themed here as well as in AppRoot, so snapshot tests see what scripts/shot sees.
    self.build = { AnyView(build().lowLightTheme()) }
  }

  @MainActor public func makeView() -> AnyView { build() }
}

public enum Routes {
  /// The single registry of routes. Keep one `Route("…")` per line: `scripts/shot --list` greps it.
  public static let all: [Route] = [
    Route("browse") { BrowseView(recipes: Fixtures.library.recipes, book: Fixtures.makeBook()) },
    Route("browse/searching") {
      BrowseView(recipes: Fixtures.library.recipes, query: .init(text: "lime"))
    },
    Route("browse/filtered") {
      BrowseView(recipes: Fixtures.library.recipes, query: .browseFiltered)
    },
    Route("browse/interpreted") {
      BrowseView(recipes: Fixtures.library.recipes, query: .browseInterpreted)
    },
    Route("browse/empty") {
      BrowseView(recipes: Fixtures.library.recipes, query: .init(text: "unicorn"))
    },
    Route("browse/saved") {
      BrowseView(
        recipes: Fixtures.library.recipes, query: .init(savedOnly: true), book: Fixtures.makeBook())
    },
    Route("browse/saved/empty") {
      BrowseView(
        recipes: Fixtures.library.recipes, query: .init(savedOnly: true),
        book: Fixtures.makeEmptyBook())
    },
    Route("browse/mine") {
      BrowseView(recipes: Fixtures.myLibrary.recipes, query: .init(onlyMine: true))
        .environment(Fixtures.myLibrary)
    },
    Route("browse/classic") {
      BrowseView(recipes: Fixtures.library.recipes, query: .init(sources: [.classic]))
    },
    Route("browse/stress") { BrowseView(recipes: Fixtures.stressRecipes()) },
    Route("catalog") {
      CatalogBrowseView(catalog: Fixtures.catalog, recipes: Fixtures.library.recipes)
    },
    Route("catalog/spirit") {
      CatalogBrowseView(
        catalog: Fixtures.catalog, category: .spirit, recipes: Fixtures.library.recipes)
    },
    Route("catalog/item/cat.campari") { CatalogItemRoute(id: "cat.campari") },
    Route("catalog/item/cat.juice.lime") { CatalogItemRoute(id: "cat.juice.lime") },
    Route("browse/iba.mai-tai") {
      // Pin ml: the pushed detail reads the unit from app storage, not the simulator's defaults.
      BrowseView(
        recipes: Fixtures.library.recipes, book: Fixtures.makeEmptyBook(),
        path: [Fixtures.recipe("iba.mai-tai")]
      )
      .defaultAppStorage(DetailRoute.defaults(unit: .ml))
    },
    Route("detail/iba.negroni") { DetailRoute("iba.negroni") },
    Route("detail/common.gin-and-tonic") { DetailRoute("common.gin-and-tonic") },
    Route("detail/common.gin-and-tonic/method") {
      DetailRoute("common.gin-and-tonic", startingAt: .method)
    },
    Route("detail/iba.negroni/in-book") {
      DetailRoute("iba.negroni", book: Fixtures.makeBook())
    },
    Route("detail/iba.negroni/not-in-book") { DetailRoute("iba.negroni") },
    Route("detail/iba.negroni/bars") { DetailRoute("iba.negroni", bars: .threeBars()) },
    Route("detail/iba.mojito") { DetailRoute("iba.mojito") },
    Route("detail/iba.fernandito") { DetailRoute("iba.fernandito") },
    Route("detail/iba.zombie") { DetailRoute("iba.zombie") },
    Route("detail/iba.mai-tai") { DetailRoute("iba.mai-tai") },
    Route("detail/iba.mai-tai/oz-x2") { DetailRoute("iba.mai-tai", unit: .oz, servings: 2) },
    Route("detail/iba.monkey-gland/ingredients") {
      DetailRoute("iba.monkey-gland", startingAt: .ingredients)
    },
    Route("detail/iba.monkey-gland/ingredients-oz") {
      DetailRoute("iba.monkey-gland", unit: .oz, startingAt: .ingredients)
    },
    Route("detail/iba.zombie/method") {
      DetailRoute("iba.zombie", startingAt: .method)
    },
    Route("makeit/iba.negroni") { MakeItRoute("iba.negroni") },
    Route("makeit/iba.negroni/gather") { MakeItRoute("iba.negroni", gathering: true) },
    Route("makeit/iba.negroni/step3") { MakeItRoute("iba.negroni", completedSteps: 2) },
    Route("makeit/iba.negroni/cheers") { MakeItRoute("iba.negroni", completedSteps: 4) },
    Route("activity/lockscreen") {
      LiveActivityPreview("iba.negroni", completedSteps: 1, layout: .lockScreen)
    },
    Route("activity/lockscreen/cheers") {
      LiveActivityPreview("iba.negroni", completedSteps: 4, layout: .lockScreen)
    },
    Route("activity/island") {
      LiveActivityPreview("iba.negroni", completedSteps: 1, layout: .island)
    },
    Route("detail/iba.negroni/notes") {
      DetailRoute("iba.negroni", library: Fixtures.myLibrary, startingAt: .notes)
    },
    Route("detail/user.sample") { DetailRoute("user.sample", library: Fixtures.myLibrary) },
    Route("editor/new") { EditorRoute(.new(id: "user.new")) },
    Route("editor/remix/iba.negroni") {
      EditorRoute(.remix(of: Fixtures.recipe("iba.negroni"), id: "user.remix"))
    },
    Route("editor/user.sample") {
      EditorRoute(.edit(Fixtures.myLibrary.recipe(id: "user.sample")!))
    },
    Route("share-card/iba.negroni") { ShareCardRoute(.recipe(Fixtures.recipe("iba.negroni"))) },
    Route("share-card/user.sample") {
      ShareCardRoute(.recipe(Fixtures.myLibrary.recipe(id: "user.sample")!))
    },
    Route("share-card/iba.zombie") { ShareCardRoute(.recipe(Fixtures.recipe("iba.zombie"))) },
    Route("share-card/book") {
      ShareCardRoute(
        .book(
          title: ShareText.bookTitle(by: Fixtures.friendsName),
          recipes: Fixtures.friendsBookPayload.recipes), sharedBy: Fixtures.friendsName)
    },
    Route("import/recipe") {
      ShareImportView(
        model: .init(payload: Fixtures.friendsRecipePayload(), library: Fixtures.library))
    },
    Route("import/recipe/in-library") {
      ShareImportView(
        model: .init(payload: .recipe(Fixtures.recipe("iba.negroni")), library: Fixtures.library))
    },
    Route("import/recipe/update") {
      ShareImportView(
        model: .init(
          payload: Fixtures.friendsRecipePayload(revision: 2),
          library: Fixtures.libraryWithOlderImport()))
    },
    Route("import/book") {
      ShareImportView(model: .init(payload: Fixtures.friendsBookPayload, library: Fixtures.library))
    },
    Route("import/book/added") { ShareImportView(model: .importedBook()) },
    Route("import/recipe/opened") {
      DetailRoute(Fixtures.importedRecipe.id, library: Fixtures.importedLibrary)
    },
    Route("share/name-prompt") {
      SharingNameRoute(pending: .recipe(Fixtures.recipe("iba.negroni")))
    },
    Route("share/name-edit") { SharingNameRoute(pending: nil, name: "Hugo") },
    Route("procedural") { ProceduralContactSheet() },
    Route("drink25d/iba.negroni") { PaintedDrinkRoute("iba.negroni") },
    Route("drink25d/iba.old-fashioned") { PaintedDrinkRoute("iba.old-fashioned") },
    Route("drink25d/iba.dry-martini") { PaintedDrinkRoute("iba.dry-martini") },
    Route("drink25d/iba.daiquiri") { PaintedDrinkRoute("iba.daiquiri") },
    Route("drink25d/iba.french-75") { PaintedDrinkRoute("iba.french-75") },
    Route("drink25d/iba.mai-tai") { PaintedDrinkRoute("iba.mai-tai") },
    Route("drink25d/iba.pina-colada") { PaintedDrinkRoute("iba.pina-colada") },
    Route("drink25d/iba.moscow-mule") { PaintedDrinkRoute("iba.moscow-mule") },
    Route("drink25d/iba.mint-julep") { PaintedDrinkRoute("iba.mint-julep") },
    Route("drink25d/iba.irish-coffee") { PaintedDrinkRoute("iba.irish-coffee") },
    Route("drink25d/iba.spritz") { PaintedDrinkRoute("iba.spritz") },
    Route("drink25d/iba.pisco-sour") { PaintedDrinkRoute("iba.pisco-sour") },
    Route("drink25d/iba.iba-tiki") { PaintedDrinkRoute("iba.iba-tiki") },
    Route("drink25d/iba.espresso-martini") { PaintedDrinkRoute("iba.espresso-martini") },
    Route("drink25d/iba.mojito") { PaintedDrinkRoute("iba.mojito") },
    Route("drink25d/iba.tequila-sunrise") { PaintedDrinkRoute("iba.tequila-sunrise") },
    Route("drink25d/iba.three-dots-and-a-dash") { PaintedDrinkRoute("iba.three-dots-and-a-dash") },
    Route("drink25d/user.sample") {
      PaintedDrinkView(recipe: Fixtures.myLibrary.recipe(id: "user.sample")!, immediate: true)
        .ignoresSafeArea()
    },
    Route("drink25d-gallery") { PaintedDrinkGallery() },
    Route("drink25d-gallery/square") { PaintedDrinkGallery(square: true) },
    Route("drink25d-gallery/common") { PaintedDrinkGallery(ids: PaintedDrinkGallery.common) },
    Route("book-page/iba.negroni") {
      BookPageView(recipe: Fixtures.recipe("iba.negroni"), animatesGlow: false)
    },
    Route("book-page/iba.zombie") {
      BookPageView(recipe: Fixtures.recipe("iba.zombie"), animatesGlow: false)
    },
    Route("book-page/iba.mojito") {
      BookPageView(recipe: Fixtures.recipe("iba.mojito"), animatesGlow: false)
    },
    Route("book-page/iba.negroni/ax") {
      BookPageView(recipe: Fixtures.recipe("iba.negroni"), animatesGlow: false)
        .dynamicTypeSize(.accessibility1)
    },
    Route("mybar/empty") { MyBarView(model: .init(recipes: Fixtures.library.recipes)) },
    Route("mybar") { MyBarView(model: .init(recipes: Fixtures.library.recipes, bar: .homeBar)) },
    Route("mybar/negroni-trio") {
      MyBarView(
        model: .init(recipes: Fixtures.library.recipes, bar: ["gin", "campari", "sweet-vermouth"]))
    },
    Route("mybar/stocked") {
      MyBarView(model: .init(recipes: Fixtures.library.recipes, bar: .wellStocked))
    },
    Route("mybar/ingredients") {
      MyBarView(
        model: .init(recipes: Fixtures.library.recipes, bar: .homeBar, pane: .ingredients))
    },
    Route("mybar/switcher") {
      MyBarView(model: .init(recipes: Fixtures.library.recipes, bars: .threeBars(current: 1)))
    },
    Route("mybar/bars") {
      NavigationStack {
        BarsView(model: .init(recipes: Fixtures.library.recipes, bars: .threeBars()))
      }
    },
    Route("gallery") { GalleryIndex() },
    Route("gallery-tokens") { GalleryPage.tokens.view },
    Route("gallery-type") { GalleryPage.type.view },
    Route("gallery-controls") { GalleryPage.controls.view },
    Route("gallery-cards") { GalleryPage.cards.view },
    Route("gallery-browse") { GalleryPage.browse.view },
    Route("gallery-detail") { GalleryPage.detail.view },
    Route("gallery-detail-paper") { GalleryPage.detailPaper.view },
  ]

  public static func named(_ id: String) -> Route? { all.first { $0.id == id } }
}

/// `drink25d/<recipe>`: the painted drink, full screen.
struct PaintedDrinkRoute: View {
  let recipe: String

  init(_ recipe: String) { self.recipe = recipe }

  var body: some View {
    PaintedDrinkView(recipe: Fixtures.recipe(recipe), immediate: true)
      .ignoresSafeArea()
  }
}

extension BrowseQuery {
  /// `browse/filtered`: gin or rum, and strong.
  static let browseFiltered = BrowseQuery(spirits: [.gin, .rum], strengths: [.strong])
}

extension SearchInterpretation {
  /// "something bitter and stirred with gin"
  static let ginBitterStirred = SearchInterpretation(
    spirits: [.gin], flavors: [.bitter], techniques: [.stir])
}

extension BrowseQuery {
  /// `browse/interpreted`: a sentence the model read as Gin · Bitter · Stirred.
  static let browseInterpreted = BrowseQuery(
    text: "something bitter and stirred with gin", interpretation: .ginBitterStirred)
}
