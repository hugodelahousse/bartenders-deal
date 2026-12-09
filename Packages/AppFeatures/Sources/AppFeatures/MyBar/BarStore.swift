import Foundation
import Observation
import RecipeKit

/// A named bar ("Home", "Steven's") and what's in it.
struct Bar: Identifiable, Hashable, Codable, Sendable {
  var id: UUID
  var name: String
  /// Optional emoji shown before the name ("🏠").
  var emoji: String?
  var ingredients: Set<IngredientKey>

  init(
    id: UUID = UUID(), name: String, emoji: String? = nil, ingredients: Set<IngredientKey> = []
  ) {
    self.id = id
    self.name = name
    self.emoji = emoji
    self.ingredients = ingredients
  }

  /// "🏠 Home", or just "Home".
  var title: String {
    guard let emoji, !emoji.isEmpty else { return name }
    return "\(emoji) \(name)"
  }
}

/// The user's bars, in their order, and which one is current. Never empty: deleting the last bar
/// leaves an empty "Home". Every change is passed to `save` (`BarStorage.save` in the app).
@MainActor
@Observable
final class BarStore {
  struct Snapshot: Equatable, Codable, Sendable {
    var bars: [Bar]
    var currentID: UUID
  }

  private(set) var bars: [Bar] {
    didSet { if bars != oldValue { persist() } }
  }
  private(set) var currentID: UUID {
    didSet { if currentID != oldValue { persist() } }
  }

  @ObservationIgnored private let save: (Snapshot) -> Void

  init(_ snapshot: Snapshot, save: @escaping (Snapshot) -> Void = { _ in }) {
    let bars = snapshot.bars.isEmpty ? [Bar(name: "Home")] : snapshot.bars
    self.bars = bars
    currentID = bars.contains { $0.id == snapshot.currentID } ? snapshot.currentID : bars[0].id
    self.save = save
  }

  /// One bar holding `ingredients`: the single-bar case, for routes and tests.
  convenience init(
    home ingredients: Set<IngredientKey> = [], save: @escaping (Snapshot) -> Void = { _ in }
  ) {
    let home = Bar(name: "Home", emoji: "🏠", ingredients: ingredients)
    self.init(Snapshot(bars: [home], currentID: home.id), save: save)
  }

  var snapshot: Snapshot { Snapshot(bars: bars, currentID: currentID) }

  var current: Bar { bars.first { $0.id == currentID } ?? bars[0] }

  /// What's in the current bar; setting it edits the current bar.
  var currentIngredients: Set<IngredientKey> {
    get { current.ingredients }
    set { update(currentID) { $0.ingredients = newValue } }
  }

  /// Replaces what's in one bar (Siri edits a bar by name, not only the current one).
  func setIngredients(_ ingredients: Set<IngredientKey>, of id: Bar.ID) {
    update(id) { $0.ingredients = ingredients }
  }

  func select(_ id: Bar.ID) {
    guard bars.contains(where: { $0.id == id }) else { return }
    currentID = id
  }

  /// Adds an empty bar at the end and makes it current.
  @discardableResult
  func add(name: String, emoji: String? = nil) -> Bar {
    let bar = Bar(name: Self.clean(name) ?? "New bar", emoji: Self.clean(emoji))
    bars.append(bar)
    currentID = bar.id
    return bar
  }

  /// Copies a bar's ingredients into a new bar right after it ("Home copy") and makes it current.
  @discardableResult
  func duplicate(_ id: Bar.ID, name: String? = nil) -> Bar? {
    guard let index = bars.firstIndex(where: { $0.id == id }) else { return nil }
    let source = bars[index]
    let copy = Bar(
      name: Self.clean(name) ?? "\(source.name) copy", emoji: source.emoji,
      ingredients: source.ingredients)
    bars.insert(copy, at: index + 1)
    currentID = copy.id
    return copy
  }

  func rename(_ id: Bar.ID, to name: String, emoji: String? = nil) {
    guard let name = Self.clean(name) else { return }
    update(id) {
      $0.name = name
      $0.emoji = Self.clean(emoji)
    }
  }

  /// Removes a bar. The last bar can't be deleted; if the current one goes, the next one (or the
  /// one before it) becomes current.
  func delete(_ id: Bar.ID) {
    guard bars.count > 1, let index = bars.firstIndex(where: { $0.id == id }) else { return }
    bars.remove(at: index)
    if currentID == id { currentID = bars[min(index, bars.count - 1)].id }
  }

  func move(fromOffsets source: IndexSet, toOffset destination: Int) {
    bars.move(fromOffsets: source, toOffset: destination)
  }

  private func update(_ id: Bar.ID, _ change: (inout Bar) -> Void) {
    guard let index = bars.firstIndex(where: { $0.id == id }) else { return }
    change(&bars[index])
  }

  private func persist() { save(snapshot) }

  private static func clean(_ text: String?) -> String? {
    let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return trimmed.isEmpty ? nil : trimmed
  }
}

extension BarStore {
  /// The app's bars: stored on device, saved on every change.
  static func live() -> BarStore {
    BarStore(BarStorage.load(), save: BarStorage.save)
  }
}

/// The bars on device, as JSON in `UserDefaults`: small (a few bars of a few dozen strings) and
/// per device, so they don't need the recipe store.
///
/// Before #56 there was one bar, stored as a string array under `legacyKey`. Loading without
/// `key` migrates it into a bar named "Home" (and keeps the old key, so a downgrade still works).
enum BarStorage {
  static let key = "myBar.bars"
  static let legacyKey = "myBar.ingredients"

  static func load(from defaults: UserDefaults = .standard) -> BarStore.Snapshot {
    if let data = defaults.data(forKey: key),
      let snapshot = try? JSONDecoder().decode(BarStore.Snapshot.self, from: data),
      !snapshot.bars.isEmpty
    {
      return snapshot
    }
    let legacy = Set((defaults.stringArray(forKey: legacyKey) ?? []).map { IngredientKey($0) })
    let home = Bar(name: "Home", emoji: "🏠", ingredients: legacy)
    return BarStore.Snapshot(bars: [home], currentID: home.id)
  }

  static func save(_ snapshot: BarStore.Snapshot) { save(snapshot, to: .standard) }

  static func save(_ snapshot: BarStore.Snapshot, to defaults: UserDefaults) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    guard let data = try? encoder.encode(snapshot) else { return }
    defaults.set(data, forKey: key)
  }
}
