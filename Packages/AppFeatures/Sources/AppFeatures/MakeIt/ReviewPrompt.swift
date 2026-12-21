import Foundation
import SwiftUI

/// When Last Word asks for an App Store rating (#186): only at a happy moment, after "Again" on
/// a finished drink, once you've made a few, and at most once per app version. Never on first
/// launch or mid-recipe. The system's `requestReview` still decides whether the prompt shows
/// (three times a year at most) and never shows it in TestFlight.
///
/// The live app sets it in the environment (`HomeView`); routes, previews and tests don't, so a
/// screenshot never asks.
@MainActor
final class ReviewPrompt {
  /// Finished drinks before the first ask: the third one, at the earliest.
  static let minimumDrinksMade = 3
  static let storageKey = "reviewPrompt.askedVersion"

  static let shared = ReviewPrompt(
    defaults: .standard,
    version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
  )

  private let defaults: UserDefaults
  private let version: String

  init(defaults: UserDefaults, version: String) {
    self.defaults = defaults
    self.version = version
  }

  /// Whether choosing `feedback`, with `drinksMade` drinks finished in all, is the moment to ask.
  func shouldAsk(after feedback: MadeDrinks.Feedback?, drinksMade: Int) -> Bool {
    feedback == .again && drinksMade >= Self.minimumDrinksMade
      && defaults.string(forKey: Self.storageKey) != version
  }

  /// Asks through `request` if it's the moment, and remembers this version asked.
  func askIfReady(after feedback: MadeDrinks.Feedback?, drinksMade: Int, request: () -> Void) {
    guard shouldAsk(after: feedback, drinksMade: drinksMade) else { return }
    defaults.set(version, forKey: Self.storageKey)
    request()
  }
}

extension EnvironmentValues {
  /// The live app's rating policy; `nil` (never ask) in routes, previews and tests.
  @Entry var reviewPrompt: ReviewPrompt? = nil
}
