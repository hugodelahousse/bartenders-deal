import CatalogKit
import Foundation
import Observation

/// What to buy next: bottles added from "One ingredient away" (journey 1) or a recipe's missing
/// line (journey 2). Never the bar itself; "Got it" in Ingredients moves an item into the bar.
/// Kept on this device, newest last.
@MainActor
@Observable
final class ShoppingList {
  static let shared = ShoppingList(defaults: .standard)
  static let storageKey = "shoppingList"

  @ObservationIgnored private let defaults: UserDefaults
  private(set) var items: [IngredientKey]

  init(defaults: UserDefaults) {
    self.defaults = defaults
    items = (defaults.stringArray(forKey: Self.storageKey) ?? []).map { IngredientKey($0) }
  }

  /// An empty list that saves nowhere: routes, tests and previews.
  static func preview(_ items: [IngredientKey] = []) -> ShoppingList {
    let name = "preview.shoppingList.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    let list = ShoppingList(defaults: defaults)
    for item in items { list.add(item) }
    return list
  }

  func contains(_ key: IngredientKey) -> Bool { items.contains(key) }

  func add(_ key: IngredientKey) {
    guard !items.contains(key) else { return }
    items.append(key)
    save()
  }

  func remove(_ key: IngredientKey) {
    items.removeAll { $0 == key }
    save()
  }

  func toggle(_ key: IngredientKey) {
    if contains(key) { remove(key) } else { add(key) }
  }

  private func save() {
    defaults.set(items.map(\.rawValue), forKey: Self.storageKey)
  }
}
