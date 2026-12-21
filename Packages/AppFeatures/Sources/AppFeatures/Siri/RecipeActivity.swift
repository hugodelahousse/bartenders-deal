import AppIntents
import Foundation
import RecipeKit
import SwiftUI

/// The recipe on screen, told to the system (#186): Siri and Apple Intelligence know which drink
/// "this" is (the activity names its `RecipeEntity`), Spotlight ranks the drinks you open, and
/// Handoff opens the same recipe on another device. The recipe itself is in Spotlight already
/// (`RecipeEntity.indexForSpotlight`), so the activity isn't indexed a second time.
enum RecipeActivity {
  /// Listed in `NSUserActivityTypes` (`project.yml`).
  static let type = "com.hugodelahousse.BartendersDeal.recipe"
  static let recipeKey = "recipe"

  static func describe(_ activity: NSUserActivity, recipe: Recipe) {
    activity.title = recipe.name
    activity.userInfo = [recipeKey: recipe.id]
    activity.requiredUserInfoKeys = [recipeKey]
    activity.targetContentIdentifier = recipe.id
    activity.isEligibleForHandoff = true
    activity.isEligibleForSearch = false
    activity.isEligibleForPrediction = false
    activity.appEntityIdentifier = EntityIdentifier(for: RecipeEntity.self, identifier: recipe.id)
  }

  /// The recipe a continued activity (Handoff) points at.
  static func recipeID(in activity: NSUserActivity) -> RecipeID? {
    activity.userInfo?[recipeKey] as? RecipeID
  }
}

extension View {
  /// Advertises `recipe` as what's on screen while this view is visible.
  func recipeActivity(_ recipe: Recipe) -> some View {
    userActivity(RecipeActivity.type, element: recipe) { recipe, activity in
      RecipeActivity.describe(activity, recipe: recipe)
    }
  }
}
