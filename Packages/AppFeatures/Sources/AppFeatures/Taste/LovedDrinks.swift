import Foundation
import Observation
import RecipeKit

/// Drinks the user said they love: Explore's day-one row ("Tap drinks you already love"), the
/// strongest signal "Your taste" learns from (journey 6). Kept on this device, like what they made.
@MainActor
@Observable
final class LovedDrinks {
  static let shared = LovedDrinks(defaults: .standard)
  static let storageKey = "lovedDrinks"

  @ObservationIgnored private let defaults: UserDefaults
  private(set) var ids: Set<RecipeID>

  init(defaults: UserDefaults) {
    self.defaults = defaults
    ids = Set(defaults.stringArray(forKey: Self.storageKey) ?? [])
  }

  /// A store that saves nowhere: routes, tests and previews.
  static func preview(_ ids: Set<RecipeID> = []) -> LovedDrinks {
    let name = "preview.lovedDrinks.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    let loved = LovedDrinks(defaults: defaults)
    for id in ids { loved.toggle(id) }
    return loved
  }

  func contains(_ id: RecipeID) -> Bool { ids.contains(id) }

  func toggle(_ id: RecipeID) {
    if ids.contains(id) { ids.remove(id) } else { ids.insert(id) }
    defaults.set(ids.sorted(), forKey: Self.storageKey)
  }
}
