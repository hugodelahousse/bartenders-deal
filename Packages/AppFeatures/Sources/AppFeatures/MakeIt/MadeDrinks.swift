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
      case .again: String(localized: "Again", comment: "Make it, finish: I'd make this drink again")
      case .fine: String(localized: "Fine", comment: "Make it, finish: the drink was all right")
      case .notForMe: String(localized: "Not for me", comment: "Make it, finish: didn't like it")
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

  /// The finish page's question for one make of a drink. It starts unanswered, so a second make
  /// asks again; the last make's answer stands until this one gets its own.
  struct Question {
    private let earlier: Feedback?
    private(set) var answer: Feedback?

    init(earlier: Feedback?) { self.earlier = earlier }

    /// Chooses `option`, or takes it back if it's the answer.
    mutating func tap(_ option: Feedback) {
      answer = answer == option ? nil : option
    }

    /// What to remember: this make's answer, or the last one's when there's none.
    var recorded: Feedback? { answer ?? earlier }
  }

  func question(for id: RecipeID) -> Question { Question(earlier: entries[id]?.feedback) }

  private func save() {
    defaults.set(try? JSONEncoder().encode(entries), forKey: Self.storageKey)
  }
}
