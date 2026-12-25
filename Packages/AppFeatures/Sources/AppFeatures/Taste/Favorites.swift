import RecipeKit
import SwiftUI

/// Favorites (♥), the drinks you love: one list everywhere (docs/user-journeys.md, "Favorites").
/// Kept in `RecipeBook` (synced with iCloud) and the strongest signal "Your taste" learns from.
/// You heart a drink in onboarding, Explore, a recipe, a Recipes row (swipe) or a Search card
/// (long-press), and "Again" after making one adds it.
enum Favorites {
  static func title(isFavorite: Bool) -> String {
    isFavorite
      ? String(localized: "Remove from Favorites") : String(localized: "Add to Favorites")
  }

  static func systemImage(isFavorite: Bool) -> String {
    isFavorite ? "heart.slash" : "heart"
  }
}

/// Moves the hearts that versions before Favorites kept on the device (`lovedDrinks` in
/// `UserDefaults`, from onboarding and Explore) into the synced favorites, once.
enum LovedDrinksMigration {
  static let storageKey = "lovedDrinks"

  @MainActor
  static func run(defaults: UserDefaults, into book: RecipeBook) {
    guard let ids = defaults.stringArray(forKey: storageKey) else { return }
    for id in ids.sorted() where !book.contains(id) { book.add(id) }
    defaults.removeObject(forKey: storageKey)
  }
}

/// The small heart after a favorite's name in a list row: glyph-sized, on the baseline, in the
/// accent. Read as "Favorite" by VoiceOver.
struct FavoriteGlyph: View {
  var body: some View {
    Image(systemName: "heart.fill")
      .imageScale(.small)
      .font(.footnote.weight(.semibold))
      .foregroundStyle(.accent)
      .accessibilityLabel("Favorite")
  }
}
