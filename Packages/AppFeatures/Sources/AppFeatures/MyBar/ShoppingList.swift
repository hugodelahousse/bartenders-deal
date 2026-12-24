import CatalogKit
import Foundation
import Observation

/// What to buy next: bottles added from "One ingredient away" (journey 1), a recipe's missing
/// line (journey 2), an ingredient's page or Explore's "Buy next" (journey 6). Never the bar
/// itself: at the shop you tick what's in the basket, then "Add to bar" moves those into the
/// current bar and off the list. A bottle that reaches the bar some other way (a scan, its page)
/// leaves the list on its own (`HomeView`).
///
/// Newest last. Kept in `defaults` as one JSON string, which `PreferenceSync` mirrors through
/// iCloud, so the list you made on the couch is on the phone you take to the shop.
@MainActor
@Observable
final class ShoppingList {
  static let shared = ShoppingList(defaults: .standard)
  static let storageKey = "shoppingList.v2"
  /// Before the basket: a plain string array of keys.
  static let legacyStorageKey = "shoppingList"

  @ObservationIgnored private let defaults: UserDefaults
  private(set) var items: [IngredientKey]
  /// Items ticked off at the shop, not yet in the bar. Always a subset of `items`.
  private(set) var basket: Set<IngredientKey>

  private struct Stored: Codable, Equatable {
    var items: [String]
    var basket: [String]
  }

  /// Reads nothing observed, so a view that makes one in its body doesn't start tracking it.
  init(defaults: UserDefaults) {
    self.defaults = defaults
    var (items, basket) = Self.read(defaults)
    if items.isEmpty, let legacy = defaults.stringArray(forKey: Self.legacyStorageKey) {
      items = Self.unique(legacy.map { IngredientKey($0) })
      defaults.removeObject(forKey: Self.legacyStorageKey)
      if !items.isEmpty { Self.write(items: items, basket: basket, to: defaults) }
    }
    self.items = items
    self.basket = basket
  }

  /// An empty list that saves nowhere: routes, tests and previews.
  static func preview(_ items: [IngredientKey] = [], basket: Set<IngredientKey> = [])
    -> ShoppingList
  {
    let name = "preview.shoppingList.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    let items = unique(items)
    write(items: items, basket: basket.intersection(items), to: defaults)
    return ShoppingList(defaults: defaults)
  }

  var isEmpty: Bool { items.isEmpty }
  /// Items still to find, in list order.
  var toBuy: [IngredientKey] { items.filter { !basket.contains($0) } }
  /// Ticked items, in list order.
  var inBasket: [IngredientKey] { items.filter(basket.contains) }

  func contains(_ key: IngredientKey) -> Bool { items.contains(key) }
  func isInBasket(_ key: IngredientKey) -> Bool { basket.contains(key) }

  func add(_ key: IngredientKey) {
    guard !items.contains(key) else { return }
    items.append(key)
    save()
  }

  func remove(_ key: IngredientKey) {
    remove([key])
  }

  func remove(_ keys: some Collection<IngredientKey>) {
    let keys = Set(keys)
    guard items.contains(where: keys.contains) else { return }
    items.removeAll(where: keys.contains)
    basket.subtract(keys)
    save()
  }

  func toggle(_ key: IngredientKey) {
    if contains(key) { remove(key) } else { add(key) }
  }

  /// Ticks or unticks an item on the list; does nothing for keys not on it.
  func setInBasket(_ key: IngredientKey, _ inBasket: Bool) {
    guard items.contains(key), basket.contains(key) != inBasket else { return }
    if inBasket { basket.insert(key) } else { basket.remove(key) }
    save()
  }

  func toggleBasket(_ key: IngredientKey) { setInBasket(key, !isInBasket(key)) }

  /// Takes the ticked items off the list and returns them, for the bar.
  @discardableResult func checkOut() -> [IngredientKey] {
    let bought = inBasket
    remove(bought)
    return bought
  }

  func untickAll() {
    guard !basket.isEmpty else { return }
    basket = []
    save()
  }

  func clear() {
    guard !items.isEmpty else { return }
    items = []
    basket = []
    save()
  }

  /// The current bar changed: what it gained was bought some other way (a scan, its page, Siri),
  /// so it comes off the list. Switching to another bar buys nothing.
  func barChanged(from old: Bar, to new: Bar) {
    guard old.id == new.id else { return }
    remove(new.ingredients.subtracting(old.ingredients))
  }

  /// The list and basket as they are, for undo.
  struct Snapshot: Equatable, Sendable {
    var items: [IngredientKey]
    var basket: Set<IngredientKey>
  }

  var snapshot: Snapshot { Snapshot(items: items, basket: basket) }

  func restore(_ snapshot: Snapshot) {
    guard snapshot != self.snapshot else { return }
    items = snapshot.items
    basket = snapshot.basket.intersection(snapshot.items)
    save()
  }

  /// Rereads `defaults`, after iCloud brought another device's list.
  func reload() {
    let (items, basket) = Self.read(defaults)
    if items != self.items { self.items = items }
    if basket != self.basket { self.basket = basket }
  }

  /// The list as plain text for Messages or Notes: a title, then one line per item still to buy,
  /// with what to look for when the bottle has a usual pick.
  func text(name: (IngredientKey) -> String, hint: (IngredientKey) -> String? = { _ in nil })
    -> String
  {
    let lines = toBuy.map { key in
      "• " + name(key) + (hint(key).map { " (\($0))" } ?? "")
    }
    let title = String(localized: "Shopping list", comment: "Title of the shared shopping list")
    return ([title] + lines).joined(separator: "\n")
  }

  private static func read(_ defaults: UserDefaults) -> ([IngredientKey], Set<IngredientKey>) {
    guard let string = defaults.string(forKey: storageKey),
      let stored = try? JSONDecoder().decode(Stored.self, from: Data(string.utf8))
    else { return ([], []) }
    let items = unique(stored.items.map { IngredientKey($0) })
    return (items, Set(stored.basket.map { IngredientKey($0) }).intersection(items))
  }

  private func save() {
    Self.write(items: items, basket: basket, to: defaults)
  }

  /// The basket in list order, so the stored string doesn't change with set order.
  private static func write(
    items: [IngredientKey], basket: Set<IngredientKey>, to defaults: UserDefaults
  ) {
    let stored = Stored(
      items: items.map(\.rawValue), basket: items.filter(basket.contains).map(\.rawValue))
    guard let data = try? JSONEncoder().encode(stored) else { return }
    defaults.set(String(decoding: data, as: UTF8.self), forKey: storageKey)
  }

  private static func unique(_ keys: [IngredientKey]) -> [IngredientKey] {
    var seen: Set<IngredientKey> = []
    return keys.filter { seen.insert($0).inserted }
  }
}
