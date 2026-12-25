import CryptoKit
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
  /// Where `entitiesDidChange()` keeps what it last gave the system.
  private let defaults: UserDefaults
  /// The last send to Spotlight, stopped when newer recipes replace it.
  private var indexing: Task<Void, Never>?

  private static func make() -> AppServices {
    let library = RecipeLibrary.live()
    defer { LaunchTrace.mark("bars loaded") }
    return AppServices(library: library, bars: .live(context: library.container.mainContext))
  }

  init(library: RecipeLibrary, bars: BarStore, defaults: UserDefaults = .standard) {
    self.library = library
    self.bars = bars
    self.defaults = defaults
  }

  /// Re-indexes recipes in Spotlight, only if what it shows changed since the last time (or the
  /// app was rebuilt). Called on launch and whenever recipes change.
  func entitiesDidChange() {
    let recipes = library.recipes
    let style = Appearance.shared.current
    let spotlight = EntityFingerprint.spotlight(recipes, style: style)
    if defaults.string(forKey: EntityFingerprint.spotlightKey) != spotlight {
      let defaults = defaults
      let previous = indexing
      previous?.cancel()
      indexing = Task(priority: .utility) {
        await previous?.value
        guard !Task.isCancelled else { return }
        if await RecipeEntity.indexForSpotlight(recipes, style: style) {
          defaults.set(spotlight, forKey: EntityFingerprint.spotlightKey)
        }
      }
    }
  }
}

/// A stable hash of what the system was last given for Spotlight, with the app build
/// (a new build may name ingredients differently, or change what an entity shows).
enum EntityFingerprint {
  static let spotlightKey = "entities.spotlight"

  /// What `RecipeEntity` puts in Spotlight. The language too: its keywords and subtitles are
  /// localized.
  static func spotlight(_ recipes: [Recipe], style: ArtStyle = .default) -> String {
    hash(
      [[style.rawValue, Locale.current.identifier]]
        + recipes.map {
          [
            $0.id, $0.searchNames().joined(separator: ","), $0.summary,
            RecipeFormatting.subtitle($0),
            $0.mixIngredients.map(\.name).joined(separator: ","), $0.isUserRecipe ? "mine" : "",
          ]
        })
  }

  static func hash(_ rows: [[String]], build: String = buildStamp) -> String {
    var hasher = SHA256()
    hasher.update(data: Data(build.utf8))
    for row in rows {
      for field in row { hasher.update(data: Data((field + "\u{1F}").utf8)) }
      hasher.update(data: Data("\u{1E}".utf8))
    }
    return hasher.finalize().prefix(16).map { String(format: "%02x", $0) }.joined()
  }

  /// The app's version and its executable's date: changes with every build, release or not.
  static let buildStamp: String = {
    let info = Bundle.main.infoDictionary
    let version = [info?["CFBundleShortVersionString"], info?["CFBundleVersion"]]
      .compactMap { $0 as? String }.joined(separator: "-")
    let date =
      (try? Bundle.main.executableURL?.resourceValues(forKeys: [.contentModificationDateKey]))?
      .contentModificationDate?.timeIntervalSince1970 ?? 0
    return "\(version)@\(date)"
  }()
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
    /// The Ingredients tab: "Pick bottles one by one" on an empty bar's Recipes.
    case ingredients
  }

  var pending: Destination?

  func open(_ destination: Destination) { pending = destination }
}
