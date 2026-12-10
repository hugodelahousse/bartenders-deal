import Foundation
import Observation
import RecipeKit

/// What the app's screens and its App Intents share in one process: the live recipe library, the
/// user's bars, and a way for an intent to open a screen.
///
/// Siri and Shortcuts run intents in the app's process (launched in the background if needed), so
/// an intent that adds Aperol to a bar edits the same `BarStore` the Ingredients tab shows.
/// Created on first use, so route launches (`-route`), which never touch it, don't open the
/// on-disk store.
@MainActor
public final class AppServices {
  public static let shared = make()

  public let library: RecipeLibrary
  let bars: BarStore
  let navigator = AppNavigator()
  /// Called when recipes or bars change: the app refreshes its App Shortcut phrases (which name
  /// recipes, bars and ingredients) here. Spotlight is re-indexed by `entitiesDidChange()`.
  public var onEntitiesChange: @MainActor () -> Void = {}

  private static func make() -> AppServices {
    let library = RecipeLibrary.live()
    return AppServices(library: library, bars: .live(context: library.container.mainContext))
  }

  init(library: RecipeLibrary, bars: BarStore) {
    self.library = library
    self.bars = bars
  }

  /// Re-indexes recipes in Spotlight and refreshes App Shortcut parameters.
  func entitiesDidChange() {
    onEntitiesChange()
    let recipes = library.recipes
    Task { await RecipeEntity.indexForSpotlight(recipes) }
  }
}

/// A screen an intent asked the app to show. `HomeView` presents it and clears it.
@MainActor
@Observable
final class AppNavigator {
  enum Destination: Equatable {
    /// Recipe detail, pushed on the Recipes tab.
    case recipe(RecipeID)
    /// "Make it" for a recipe, full screen (its Live Activity starts with it).
    case makeIt(RecipeID)
    /// The recipe editor, prefilled for review ("Add a recipe by voice"). Never saved silently.
    case editor(RecipeDraft)
    /// The Search tab with this text: "like a Negroni but lighter" from a recipe (journey 6).
    case search(String)
  }

  var pending: Destination?

  func open(_ destination: Destination) { pending = destination }
}
