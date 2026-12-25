import CatalogKit
import RecipeKit
import SwiftUI

#if DEBUG || AUTOMATION

/// A screen that `scripts/shot <id>` can open directly and that `RouteSnapshotTests` snapshots
/// in light and dark mode. Register every screen worth looking at in `Routes.all`.
///
/// Route builders must be deterministic: build the screen from `Fixtures` (the bundled seed in an
/// in-memory store), never from the network, the clock, or on-device state.
///
/// Naming: `<screen>` or `<screen>/<variant>`, where a variant is a recipe ID (`detail/iba.negroni`),
/// a data shape (`browse/stress`) or an art style (`browse/riso`).
///
/// A route draws in `style` (the default `ArtStyle` when nil), whatever the user picked, so
/// screenshots and snapshots don't depend on the simulator's settings.
public struct Route: Identifiable, Sendable {
  public let id: String
  public let style: ArtStyle?
  private let build: @MainActor @Sendable () -> AnyView

  public init<Content: View>(
    _ id: String, style: ArtStyle? = nil,
    @ViewBuilder _ build: @escaping @MainActor @Sendable () -> Content
  ) {
    self.id = id
    self.style = style
    // Themed here as well as in AppRoot, so snapshot tests see what scripts/shot sees.
    self.build = { AnyView(build().lowLightTheme()) }
  }

  @MainActor public func makeView() -> AnyView {
    Appearance.shared.override = style ?? .default
    return build()
  }
}

public enum Routes {
  /// The single registry of routes. Keep one `Route("…")` per line: `scripts/shot --list` greps it.
  public static let all: [Route] = [
    Route("home") { navigationFixture() },
    Route("home/riso", style: .riso) { navigationFixture() },
    Route("home/engraved", style: .engraved) { navigationFixture() },
    Route("recipes/shortcut") {
      let navigator = AppNavigator()
      navigator.open(.recipe("iba.negroni"))
      return navigationFixture(selection: .ingredients, navigator: navigator)
    },
    Route("recipes") {
      let recipes = Fixtures.groupedRecipes
      RecipesView(recipes: recipes, model: .init(recipes: recipes, bar: Fixtures.groupingDemoBar))
        .environment(Fixtures.library)
    },
    Route("recipes/empty-bar") {
      let recipes = Fixtures.library.recipes
      RecipesView(recipes: recipes, model: .init(recipes: recipes))
        .environment(Fixtures.library)
        .environment(AppNavigator())
    },
    Route("recipes/first-bottle") {
      let recipes = Fixtures.library.recipes
      RecipesView(recipes: recipes, model: .init(recipes: recipes, bar: ["basil"]))
        .environment(Fixtures.library)
    },
    Route("recipes/substitutes") {
      let recipes = Fixtures.substitutesRecipes
      RecipesView(
        recipes: recipes, model: .init(recipes: recipes, bar: Fixtures.substitutesDemoBar)
      )
      .environment(Fixtures.library)
    },
    Route("recipes/home") {
      let recipes = Fixtures.library.recipes
      RecipesView(recipes: recipes, model: .init(recipes: recipes, bar: Fixtures.homeBar))
        .environment(Fixtures.library)
        .environment(ShoppingList.preview(["lager"]))
    },
    // Favorites on Recipes: the chip narrows every section to them, the far ones in "Missing more".
    Route("recipes/favorites") {
      let recipes = Fixtures.library.recipes
      RecipesView(
        recipes: recipes, model: .init(recipes: recipes, bar: Fixtures.homeBar), mood: .favorites
      )
      .environment(Fixtures.library)
      .environment(ShoppingList.preview())
      .environment(\.recipeBook, Fixtures.makeBook())
    },
    Route("recipes/favorites/empty") {
      let recipes = Fixtures.library.recipes
      RecipesView(
        recipes: recipes, model: .init(recipes: recipes, bar: Fixtures.homeBar), mood: .favorites
      )
      .environment(Fixtures.library)
      .environment(\.recipeBook, Fixtures.makeEmptyBook())
    },
    // Three bars: `scripts/shot recipes/bars --do tap:bar.menu` opens the bar switcher.
    Route("recipes/bars") {
      let recipes = Fixtures.library.recipes
      RecipesView(recipes: recipes, model: .init(recipes: recipes, bars: .threeBars()))
        .environment(Fixtures.library)
        .environment(ShoppingList.preview())
    },
    Route("recipes/stress") {
      // Recipes only lists what's close, so a full home bar keeps the list long enough to scroll.
      let recipes = Fixtures.stressRecipes()
      RecipesView(recipes: recipes, model: .init(recipes: recipes, bar: Fixtures.homeBar))
    },
    Route("ingredients") { navigationFixture(selection: .ingredients) },
    Route("ingredients/foot") {
      IngredientsView(
        model: MyBarModel(recipes: Fixtures.library.recipes, bars: BarStore(home: .homeBar)),
        startsAtEnd: true)
    },
    // The sharing name and iCloud status (#108, #194), in About:
    // `scripts/shot ingredients/foot/sync --do touch:ingredients.about`.
    Route("ingredients/foot/sync") { SyncStatusRoute(status: .syncing) },
    Route("ingredients/foot/sync-off") { SyncStatusRoute(status: .off) },
    Route("ingredients/shopping") {
      navigationFixture(selection: .ingredients, shopping: .preview(Fixtures.shoppingItems))
    },
    // The list itself; `--do tap:shopping.tick.aperol` ticks one into the basket.
    Route("shopping") { ShoppingListRoute(items: Fixtures.shoppingItems) },
    Route("shopping/basket") {
      ShoppingListRoute(items: Fixtures.shoppingItems, basket: ["soda-water", "lager"])
    },
    Route("shopping/empty") { ShoppingListRoute(items: []) },
    Route("ingredients/search") {
      navigationFixture(selection: .ingredients, ingredientSearch: "rum")
    },
    Route("ingredients/picker") {
      IngredientPicker(
        initialText: "lemon", recipes: Fixtures.library.recipes, focusesSearch: false
      ) { _ in }
    },
    // The picker searching the ingredients that recipes name in several forms (#192).
    Route("ingredients/picker/lime") { ingredientPicker("lime") },
    Route("ingredients/picker/mint") { ingredientPicker("mint") },
    Route("ingredients/picker/sugar") { ingredientPicker("sugar") },
    Route("ingredients/picker/cherry") { ingredientPicker("cherry") },
    Route("ingredients/riso", style: .riso) { navigationFixture(selection: .ingredients) },
    Route("ingredients/aperitifs", style: .riso) {
      navigationFixture(selection: .ingredients, ingredientSearch: "aperitif")
    },
    Route("ingredients/picker/riso", style: .riso) {
      IngredientPicker(
        initialText: "lemon", recipes: Fixtures.library.recipes, focusesSearch: false
      ) { _ in }
    },
    Route("search") { navigationFixture(selection: .search, query: .init(text: "lime")) },
    // Journey 6: Explore, the Search tab before typing. Day one (the bar only), after loving a
    // few drinks, and a plain-language taste search.
    Route("search/explore") { navigationFixture(selection: .search) },
    Route("search/explore/riso", style: .riso) { navigationFixture(selection: .search) },
    Route("search/explore/learned") {
      navigationFixture(
        selection: .search,
        favorites: ["iba.negroni", "iba.paper-plane", "common.old-pal", "iba.americano"])
    },
    // Share Favorites on the Favorites chip's count line (#194).
    Route("search/favorites") {
      navigationFixture(
        selection: .search, query: .init(favoritesOnly: true),
        favorites: ["iba.negroni", "iba.paper-plane", "common.old-pal", "iba.americano"])
    },
    Route("search/taste") {
      navigationFixture(selection: .search, query: .init(text: "like a negroni but lighter"))
    },
    // Journey 2: a drink found by another name shows that name.
    Route("search/alias") {
      navigationFixture(selection: .search, query: .init(text: "aperol spritz"))
    },
    // A misspelled drink, and a description that names a spirit and a method (#233).
    Route("search/typo") { navigationFixture(selection: .search, query: .init(text: "margerita")) },
    Route("search/named") {
      navigationFixture(selection: .search, query: .init(text: "bitter and stirred with gin"))
    },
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
    Route("browse/favorites") {
      BrowseView(
        recipes: Fixtures.library.recipes, query: .init(favoritesOnly: true),
        book: Fixtures.makeBook())
    },
    Route("browse/favorites/empty") {
      BrowseView(
        recipes: Fixtures.library.recipes, query: .init(favoritesOnly: true),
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
    Route("browse/stress/riso", style: .riso) { BrowseView(recipes: Fixtures.stressRecipes()) },
    Route("browse/riso", style: .riso) {
      BrowseView(recipes: Fixtures.library.recipes, book: Fixtures.makeBook())
    },
    Route("browse/engraved", style: .engraved) {
      BrowseView(recipes: Fixtures.library.recipes, book: Fixtures.makeBook())
    },
    Route("catalog/item/cat.campari") { CatalogItemRoute(id: "cat.campari") },
    Route("catalog/item/cat.cocktail-onions") { CatalogItemRoute(id: "cat.cocktail-onions") },
    Route("catalog/item/cat.blue-curacao") { CatalogItemRoute(id: "cat.blue-curacao") },
    Route("catalog/item/cat.campari/riso", style: .riso) { CatalogItemRoute(id: "cat.campari") },
    Route("catalog/item/cat.lime") { CatalogItemRoute(id: "cat.lime") },
    Route("catalog/item/cat.lime/riso", style: .riso) { CatalogItemRoute(id: "cat.lime") },
    Route("catalog/item/cat.juice.lime") { CatalogItemRoute(id: "cat.juice.lime") },
    Route("catalog/item/cat.lime/unlocks") {
      CatalogItemRoute(id: "cat.lime", bars: BarStore(home: Fixtures.limelessBar))
    },
    // #163: brands and what it's behind (owned), what it would unlock (not owned).
    Route("catalog/item/cat.vermouth.sweet/owned") {
      CatalogItemRoute(id: "cat.vermouth.sweet", bars: BarStore(home: .homeBar))
    },
    Route("catalog/item/cat.vermouth.sweet/unlocks") {
      CatalogItemRoute(
        id: "cat.vermouth.sweet", bars: BarStore(home: Set.homeBar.subtracting(["sweet-vermouth"])))
    },
    Route("catalog/item/cat.lime/owned") {
      CatalogItemRoute(id: "cat.lime", bars: BarStore(home: .homeBar))
    },
    Route("catalog/item/cat.whiskey.rye/unlocks") {
      CatalogItemRoute(id: "cat.whiskey.rye", bars: BarStore(home: Fixtures.substitutesDemoBar))
    },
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
    Route("detail/iba.negroni/favorite") {
      DetailRoute("iba.negroni", book: Fixtures.makeBook())
    },

    Route("detail/iba.negroni/bars") { DetailRoute("iba.negroni", bars: .threeBars()) },
    Route("detail/iba.negroni/elsewhere") {
      DetailRoute("iba.negroni", bars: .threeBars(current: 2)).environment(ShoppingList.preview())
    },
    Route("detail/iba.whiskey-sour/coverage") {
      DetailRoute(
        "iba.whiskey-sour", startingAt: .ingredients,
        bars: BarStore(home: Fixtures.substitutesDemoBar))
    },
    Route("detail/iba.daiquiri/coverage") {
      DetailRoute(
        "iba.daiquiri", startingAt: .ingredients, bars: BarStore(home: Fixtures.substitutesDemoBar))
    },
    Route("detail/iba.americano/missing") {
      DetailRoute(
        "iba.americano", bars: BarStore(home: Fixtures.homeBar.subtracting(["tonic-water"]))
      )
      .environment(ShoppingList.preview())
      .environment(ShoppingList.preview())
    },
    Route("detail/iba.manhattan/substitute") {
      DetailRoute("iba.manhattan", bars: BarStore(home: Fixtures.homeBar))
        .environment(ShoppingList.preview())
    },
    Route("detail/iba.mojito") { DetailRoute("iba.mojito") },
    // #202's drinks, for the plate colours and garnish they added.
    Route("detail/common.limoncello-spritz") { DetailRoute("common.limoncello-spritz") },
    Route("detail/common.blue-lagoon") { DetailRoute("common.blue-lagoon") },
    Route("detail/common.strawberry-daiquiri") { DetailRoute("common.strawberry-daiquiri") },
    Route("detail/common.gibson") { DetailRoute("common.gibson") },
    // "Like this, but…" under the method (journey 6); it needs the app's navigator.
    Route("detail/iba.negroni/like-but") {
      DetailRoute("iba.negroni", startingAt: .method).environment(AppNavigator())
    },
    Route("detail/iba.negroni/riso", style: .riso) { DetailRoute("iba.negroni") },
    Route("detail/iba.negroni/engraved", style: .engraved) { DetailRoute("iba.negroni") },
    Route("detail/iba.mojito/riso", style: .riso) { DetailRoute("iba.mojito") },
    Route("detail/iba.negroni/method/riso", style: .riso) {
      DetailRoute("iba.negroni", startingAt: .method)
    },
    Route("makeit/common.gimlet/engraved", style: .engraved) { MakeItRoute("common.gimlet") },
    Route("makeit/common.gimlet/strain/engraved", style: .engraved) {
      MakeItRoute("common.gimlet", completedSteps: 2)
    },
    Route("makeit/iba.negroni/stir/engraved", style: .engraved) {
      MakeItRoute("iba.negroni", completedSteps: 2)
    },
    Route("makeit/common.gimlet/oz/riso", style: .riso) {
      MakeItRoute("common.gimlet", unit: .oz)
    },
    Route("makeit/iba.daiquiri/shake/riso", style: .riso) {
      MakeItRoute("iba.daiquiri", completedSteps: 1)
    },
    Route("makeit/common.gimlet/strain/riso", style: .riso) {
      MakeItRoute("common.gimlet", completedSteps: 2)
    },
    Route("makeit/iba.old-fashioned/riso", style: .riso) { MakeItRoute("iba.old-fashioned") },
    Route("makeit/iba.mojito/riso", style: .riso) { MakeItRoute("iba.mojito") },
    Route("makeit/iba.negroni/garnish/riso", style: .riso) {
      MakeItRoute("iba.negroni", completedSteps: 3)
    },
    Route("makeit/iba.negroni/riso", style: .riso) { MakeItRoute("iba.negroni") },
    Route("makeit/iba.negroni/step2/riso", style: .riso) {
      MakeItRoute("iba.negroni", completedSteps: 1)
    },
    Route("detail/common.gin-and-tonic/oz") {
      DetailRoute("common.gin-and-tonic", unit: .oz, startingAt: .ingredients)
    },
    Route("makeit/common.gin-and-tonic/oz") {
      MakeItRoute("common.gin-and-tonic", completedSteps: 1, unit: .oz)
    },
    Route("detail/iba.bramble/ingredients-oz") {
      DetailRoute("iba.bramble", unit: .oz, startingAt: .ingredients)
    },
    Route("makeit/iba.bramble/oz") { MakeItRoute("iba.bramble", unit: .oz) },
    Route("detail/iba.hemingway-special") { DetailRoute("iba.hemingway-special") },
    Route("detail/iba.fernandito") { DetailRoute("iba.fernandito") },
    Route("detail/iba.zombie") { DetailRoute("iba.zombie") },
    Route("detail/iba.mai-tai") { DetailRoute("iba.mai-tai") },
    Route("detail/iba.mai-tai/oz-x2") { DetailRoute("iba.mai-tai", unit: .oz, servings: 2) },
    Route("detail/iba.mai-tai/method-oz-x2") {
      DetailRoute("iba.mai-tai", unit: .oz, servings: 2, startingAt: .method)
    },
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
    Route("makeit/iba.negroni/oz-x2") {
      MakeItRoute("iba.negroni", completedSteps: 1, servings: 2, unit: .oz)
    },
    Route("makeit/iba.zombie") { MakeItRoute("iba.zombie") },
    Route("makeit/iba.dry-martini/stir") { MakeItRoute("iba.dry-martini", completedSteps: 1) },
    Route("activity/lockscreen") {
      LiveActivityPreview("iba.negroni", completedSteps: 1, layout: .lockScreen)
    },
    Route("activity/lockscreen/cheers") {
      LiveActivityPreview("iba.negroni", completedSteps: 4, layout: .lockScreen)
    },
    Route("activity/island") {
      LiveActivityPreview("iba.negroni", completedSteps: 1, layout: .island)
    },
    Route("activity/island/oz-x2") {
      LiveActivityPreview("iba.negroni", completedSteps: 1, layout: .island, servings: 2, unit: .oz)
    },
    Route("activity/island/no-pour") {
      LiveActivityPreview("iba.negroni", completedSteps: 0, layout: .island)
    },
    Route("activity/lockscreen/iba.mojito") {
      LiveActivityPreview("iba.mojito", completedSteps: 0, layout: .lockScreen)
    },
    Route("activity/lockscreen/iba.zombie") {
      LiveActivityPreview("iba.zombie", completedSteps: 0, layout: .lockScreen)
    },
    Route("detail/iba.negroni/notes") {
      DetailRoute("iba.negroni", library: Fixtures.myLibrary, startingAt: .notes)
    },
    Route("detail/user.sample") { DetailRoute("user.sample", library: Fixtures.myLibrary) },
    Route("editor/new") { EditorRoute(.new(id: "user.new")) },
    Route("editor/remix/iba.negroni") {
      EditorRoute(.remix(of: Fixtures.recipe("iba.negroni"), id: "user.remix"))
    },
    // Remixed by someone who pours in ounces: the page's measures, not converted ml.
    Route("editor/remix/iba.daiquiri/oz") {
      EditorRoute(.remix(of: Fixtures.recipe("iba.daiquiri"), id: "user.remix", in: .oz))
    },
    Route("editor/remix/common.gin-and-tonic/oz") {
      EditorRoute(.remix(of: Fixtures.recipe("common.gin-and-tonic"), id: "user.remix", in: .oz))
    },
    // "+" → the editor; its "describe it" sheet reads free text or dictation into the form.
    Route("editor/menu/results") {
      NavigationStack { MenuScanView(entries: MenuScanRoute.entries) }
        .environment(Fixtures.myLibrary)
    },
    Route("editor/menu/draft") {
      RecipeEditorView(
        draft: .init(menuDrink: MenuScanRoute.drinks[0], id: "user.menu", volumeUnit: .ml)
      )
      .environment(Fixtures.myLibrary)
    },
    Route("editor/menu/draft/oz") {
      RecipeEditorView(
        draft: .init(menuDrink: MenuScanRoute.drinks[0], id: "user.menu", volumeUnit: .oz)
      )
      .environment(Fixtures.myLibrary)
    },
    Route("editor/describe") { EditorRoute(.new(id: "user.new"), describing: .init()) },
    Route("editor/describe/typed") {
      EditorRoute(.new(id: "user.new"), describing: .init(text: FreeformRoute.sample))
    },
    // A link in "describe it": typed, refused by the site, and the page read for review.
    Route("editor/link") {
      EditorRoute(.new(id: "user.new"), describing: .init(text: URLImportRoute.link))
    },
    Route("editor/link/blocked") {
      EditorRoute(.new(id: "user.new"), describing: URLImportRoute.blocked)
    },
    Route("editor/link/draft") { EditorRoute(URLImportRoute.draft()) },
    Route("editor/link/draft/ingredients") {
      EditorRoute(URLImportRoute.draft(), startsAt: .ingredients)
    },
    // The share extension's own screen (ShareInboxKit).
    Route("share-extension") { ShareExtensionRoute(state: .saved(host: "example.com")) },
    Route("share-extension/failed") { ShareExtensionRoute(state: .failed) },
    // Filled in from text after the name and glass were set by hand: those are kept.
    Route("editor/describe/kept") { EditorRoute(FreeformRoute.keptDraft()) },
    Route("editor/freeform/parsed") { EditorRoute(FreeformRoute.parsedDraft()) },
    Route("editor/freeform/parsed/ingredients") {
      EditorRoute(FreeformRoute.parsedDraft(), startsAt: .ingredients)
    },
    // The taste input: the guess from the ingredients (new), and a curated taste (remix).
    Route("editor/taste") { EditorRoute(FreeformRoute.parsedDraft(), startsAt: .taste) },
    Route("editor/taste/remix") {
      EditorRoute(
        .remix(of: Fixtures.recipe("common.gin-and-tonic"), id: "user.remix"), startsAt: .taste)
    },
    Route("editor/preview") { EditorRoute(FreeformRoute.parsedDraft(), startsAt: .preview) },
    Route("editor/method") { EditorRoute(FreeformRoute.parsedDraft(), startsAt: .method) },
    Route("editor/freeform/fallback") { EditorRoute(FreeformRoute.fallbackDraft()) },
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
    Route("about") { AboutView(version: "1.0.0 (412)") },
    Route("about/riso", style: .riso) { AboutView(version: "1.0.0 (412)") },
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
    Route("mybar/switcher") {
      navigationFixture(selection: .ingredients, bars: .threeBars(current: 1))
    },
    Route("mybar/bars") {
      NavigationStack {
        BarsView(model: .init(recipes: Fixtures.library.recipes, bars: .threeBars()))
      }
    },
    Route("siri/what-can-i-make") {
      SiriSnippetRoute {
        WhatCanIMakeSnippet(answer: .fixture("Home", .homeBar), barTitle: "🏠 Home")
      }
    },
    Route("siri/what-can-i-make/missing-one") {
      SiriSnippetRoute {
        WhatCanIMakeSnippet(
          answer: .fixture("Cabin", ["gin", "sweet-vermouth", "lemon", "soda-water"]),
          barTitle: "🏕️ Cabin")
      }
    },
    Route("siri/what-can-i-make/empty") {
      SiriSnippetRoute { WhatCanIMakeSnippet(answer: .fixture("Home", []), barTitle: "🏠 Home") }
    },
    Route("siri/how-to/iba.negroni") {
      SiriSnippetRoute { HowToSnippet(recipe: Fixtures.recipe("iba.negroni"), volumeUnit: .ml) }
    },
    Route("siri/how-to/iba.mojito") {
      SiriSnippetRoute { HowToSnippet(recipe: Fixtures.recipe("iba.mojito"), volumeUnit: .ml) }
    },
    Route("mybar/scan") { BarScanView(model: ScanFixtures.choosing()) },
    Route("mybar/scan/review") { BarScanView(model: ScanFixtures.review()) },
    Route("mybar/scan/review/riso", style: .riso) { BarScanView(model: ScanFixtures.review()) },
    Route("mybar/scan/none") { BarScanView(model: ScanFixtures.nothingFound()) },
    Route("mybar/scan/no-camera") { CameraPicker(access: .denied) { _ in } },
    // The first-run onboarding (#157): welcome, your shelf, drinks you love. `bar` is a new
    // user part way through; `bar/existing` someone who already stocked a bar.
    Route("onboarding/welcome") { OnboardingRoute() },
    // The whole flow over the app, from a fresh flag and an empty bar: drive it with
    // `--do tap:onboarding.start --do "tap:onboarding.kit.Starting out" --do tap:onboarding.next`.
    Route("home/onboarding") {
      navigationFixture(
        bars: BarStore(), onboarding: OnboardingGate(defaults: .fresh("routes.onboarding")))
    },
    Route("onboarding/bar") { OnboardingRoute(step: .bar, bar: OnboardingRoute.partWay) },
    Route("onboarding/bar/empty") { OnboardingRoute(step: .bar) },
    Route("onboarding/bar/existing") { OnboardingRoute(step: .bar, bar: .homeBar) },
    Route("onboarding/bar/more") {
      OnboardingRoute(step: .bar, bar: OnboardingRoute.partWay, showsAll: true)
    },
    Route("onboarding/taste") {
      OnboardingRoute(
        step: .taste, bar: OnboardingRoute.partWay,
        favorites: ["iba.negroni", "iba.old-fashioned", "iba.whiskey-sour"])
    },
    Route("onboarding/taste/empty") { OnboardingRoute(step: .taste) },
    // Where it ends: Recipes after "Starting out".
    Route("onboarding/landing") {
      let recipes = Fixtures.library.recipes
      RecipesView(
        recipes: recipes, model: .init(recipes: recipes, bar: StarterKit.startingOut.keys)
      )
      .environment(Fixtures.library)
    },
    Route("gallery") { GalleryIndex() },
    Route("gallery-tokens") { GalleryPage.tokens.view },
    Route("gallery-type") { GalleryPage.type.view },
    Route("gallery-type/riso", style: .riso) { GalleryPage.type.view },
    Route("gallery-controls/riso", style: .riso) { GalleryPage.controls.view },
    Route("gallery-controls") { GalleryPage.controls.view },
    Route("gallery-cards") { GalleryPage.cards.view },
    Route("gallery-browse") { GalleryPage.browse.view },
    Route("gallery-detail") { GalleryPage.detail.view },
    Route("gallery-detail-paper") { GalleryPage.detailPaper.view },
  ]

  public static func named(_ id: String) -> Route? { all.first { $0.id == id } }

  @MainActor
  private static func ingredientPicker(_ search: String) -> some View {
    IngredientPicker(initialText: search, recipes: Fixtures.library.recipes, focusesSearch: false) {
      _ in
    }
  }

  @MainActor
  private static func navigationFixture(
    selection: HomeView.Destination = .recipes, query: BrowseQuery = .init(),
    ingredientSearch: String = "", bars: BarStore = BarStore(home: .homeBar),
    navigator: AppNavigator? = nil, favorites: [String] = [],
    shopping: ShoppingList = .preview(), onboarding: OnboardingGate? = nil
  ) -> some View {
    let library = Fixtures.library
    let myBar = MyBarModel(recipes: library.recipes, bars: bars)
    myBar.search = ingredientSearch
    let suite = "routes.navigation-sharing"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return HomeView(
      library: library, myBar: myBar,
      selection: selection, searchQuery: query, interpreter: NoSearchInterpreter(),
      book: Fixtures.makeBook(favorites),
      sharer: Sharer(client: OfflineShareClient(), defaults: defaults),
      navigator: navigator, shoppingList: shopping,
      onboardingGate: onboarding
    )
    .defaultAppStorage(DetailRoute.defaults(unit: .ml))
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
  /// `browse/interpreted`: a sentence the model read as Gin · Bitter · Stirred, typed in the
  /// interface's language.
  static var browseInterpreted: BrowseQuery {
    let text =
      RecipeTranslations.current.language == "fr"
      ? "un cocktail amer et remué au gin" : "something bitter and stirred with gin"
    return BrowseQuery(text: text, interpretation: .ginBitterStirred)
  }
}

extension UserDefaults {
  /// An empty suite, cleared each time: device-free state for a route.
  static func fresh(_ name: String) -> UserDefaults {
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
  }
}

/// The shopping list on the home bar, as Ingredients pushes it.
struct ShoppingListRoute: View {
  @State private var model = MyBarModel(
    recipes: Fixtures.library.recipes, bars: BarStore(home: .homeBar))
  @State private var list: ShoppingList

  init(items: [IngredientKey], basket: Set<IngredientKey> = []) {
    _list = State(initialValue: .preview(items, basket: basket))
  }

  var body: some View {
    NavigationStack {
      ShoppingListView(model: model, list: list)
        .catalogRecipeDestinations(recipes: model.recipes)
    }
    .environment(\.bars, model.bars)
    .environment(list)
    .defaultAppStorage(DetailRoute.defaults(unit: .ml))
  }
}

#endif
