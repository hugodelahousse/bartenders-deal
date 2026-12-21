import Foundation
import RecipeKit

/// What you made and how you liked it: one tap at the end of make mode (journey 3), the signal
/// "Your taste" learns from (journey 6). Kept on this device for now, in `defaults`.
@MainActor
final class MadeDrinks {
  enum Feedback: String, Codable, CaseIterable, Sendable {
    case again, fine, notForMe

    var title: String {
      switch self {
      case .again: "Again"
      case .fine: "Fine"
      case .notForMe: "Not for me"
      }
    }

    var systemImage: String {
      switch self {
      case .again: "hand.thumbsup"
      case .fine: "hand.raised"
      case .notForMe: "hand.thumbsdown"
      }
    }
  }

  struct Entry: Codable, Equatable, Sendable {
    var timesMade = 0
    var feedback: Feedback?
  }

  static let shared = MadeDrinks(defaults: .standard)
  static let storageKey = "madeDrinks"

  private let defaults: UserDefaults
  private(set) var entries: [RecipeID: Entry]

  init(defaults: UserDefaults) {
    self.defaults = defaults
    entries =
      defaults.data(forKey: Self.storageKey)
      .flatMap { try? JSONDecoder().decode([RecipeID: Entry].self, from: $0) } ?? [:]
  }

  /// Every drink finished, all recipes together.
  var totalMade: Int { entries.values.reduce(0) { $0 + $1.timesMade } }

  func recordMade(_ id: RecipeID) {
    entries[id, default: Entry()].timesMade += 1
    save()
  }

  func setFeedback(_ feedback: Feedback?, for id: RecipeID) {
    entries[id, default: Entry()].feedback = feedback
    save()
  }

  private func save() {
    defaults.set(try? JSONEncoder().encode(entries), forKey: Self.storageKey)
  }
}
