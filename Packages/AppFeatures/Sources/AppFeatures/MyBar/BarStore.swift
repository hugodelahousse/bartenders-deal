import CatalogKit
import Foundation
import OSLog
import Observation
import RecipeKit
import SwiftData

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

/// The user's bars, in their order, and which one is current. Never empty: with no bars stored it
/// shows an empty "Home" (only stored once it's edited, so a new device doesn't add a second
/// "Home" next to the synced one). Every change is passed to `save`, every deletion to `delete`
/// (`BarStorage` in the app).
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
  @ObservationIgnored private let deleteStored: (Bar.ID) -> Void
  @ObservationIgnored private var isApplying = false

  init(
    _ snapshot: Snapshot, save: @escaping (Snapshot) -> Void = { _ in },
    delete: @escaping (Bar.ID) -> Void = { _ in }
  ) {
    let bars = snapshot.bars.isEmpty ? [Self.newHome] : snapshot.bars
    self.bars = bars
    currentID = bars.contains { $0.id == snapshot.currentID } ? snapshot.currentID : bars[0].id
    self.save = save
    deleteStored = delete
  }

  /// Shows bars that changed elsewhere (another device), without saving them back.
  func apply(_ snapshot: Snapshot) {
    isApplying = true
    defer { isApplying = false }
    if !snapshot.bars.isEmpty {
      bars = snapshot.bars
    } else if bars.count > 1 || bars.first?.ingredients.isEmpty == false {
      // Every bar was deleted elsewhere: back to an empty Home.
      bars = [Self.newHome]
    }
    currentID = bars.contains { $0.id == snapshot.currentID } ? snapshot.currentID : bars[0].id
  }

  /// The empty bar shown when there are none.
  private static var newHome: Bar {
    Bar(name: String(localized: "Home", comment: "Name of the bar created on first launch"))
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
    let bar = Bar(
      name: Self.clean(name)
        ?? String(localized: "New bar", comment: "Name of a bar added without a name"),
      emoji: Self.clean(emoji))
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
      name: Self.clean(name)
        ?? String(
          localized: "\(source.name) copy", comment: "Default name of a duplicated bar"),
      emoji: source.emoji,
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
    deleteStored(id)
  }

  func move(fromOffsets source: IndexSet, toOffset destination: Int) {
    bars.move(fromOffsets: source, toOffset: destination)
  }

  private func update(_ id: Bar.ID, _ change: (inout Bar) -> Void) {
    guard let index = bars.firstIndex(where: { $0.id == id }) else { return }
    change(&bars[index])
  }

  private func persist() {
    guard !isApplying else { return }
    save(snapshot)
  }

  private static func clean(_ text: String?) -> String? {
    let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return trimmed.isEmpty ? nil : trimmed
  }
}

extension BarStore {
  /// The app's bars, from the synced user store; saved on every change.
  static func live(context: ModelContext, defaults: UserDefaults = .standard) -> BarStore {
    BarStore(
      BarStorage.load(from: context, defaults: defaults),
      save: { BarStorage.save($0, to: context, defaults: defaults) },
      delete: { BarStorage.delete($0, from: context) })
  }
}

/// The bars in the synced user store (`BarRecord`s), and the current bar's ID in `UserDefaults`
/// (`currentKey`, mirrored to iCloud by `PreferenceSync`).
///
/// Before #108 bars were JSON in `UserDefaults` (`key`), and before #56 there was one bar, a
/// string array under `legacyKey`. `migrateLegacy` moves either into the store once; the old keys
/// are kept so a downgrade still works.
enum BarStorage {
  static let currentKey = "myBar.currentID"
  static let key = "myBar.bars"
  static let legacyKey = "myBar.ingredients"
  private static let log = Logger(subsystem: "BartendersDeal", category: "Bars")

  static func load(from context: ModelContext, defaults: UserDefaults) -> BarStore.Snapshot {
    let stored = (try? BarRecords.all(in: context)) ?? []
    let bars = stored.map {
      Bar(
        id: $0.id, name: $0.name, emoji: $0.emoji,
        ingredients: Set($0.ingredients.map { IngredientKey($0) }))
    }
    let current = defaults.string(forKey: currentKey).flatMap(UUID.init(uuidString:))
    let fallback = bars.first?.id ?? UUID()
    return BarStore.Snapshot(bars: bars, currentID: current ?? fallback)
  }

  static func save(_ snapshot: BarStore.Snapshot, to context: ModelContext, defaults: UserDefaults)
  {
    let stored = snapshot.bars.map {
      BarRecords.StoredBar(
        id: $0.id, name: $0.name, emoji: $0.emoji, ingredients: $0.ingredients.map(\.rawValue))
    }
    do {
      try BarRecords.save(stored, in: context)
    } catch {
      log.error("Saving bars failed: \(error)")
      context.rollback()
    }
    if defaults.string(forKey: currentKey) != snapshot.currentID.uuidString {
      defaults.set(snapshot.currentID.uuidString, forKey: currentKey)
    }
  }

  static func delete(_ id: Bar.ID, from context: ModelContext) {
    do {
      try BarRecords.delete(id, in: context)
    } catch {
      log.error("Deleting a bar failed: \(error)")
      context.rollback()
    }
  }

  /// The bars a pre-#108 build kept in `defaults`, or `nil` if it never stored any (a device that
  /// never edited its bar: nothing to move, so a synced "Home" isn't doubled).
  static func legacySnapshot(from defaults: UserDefaults) -> BarStore.Snapshot? {
    if let data = defaults.data(forKey: key),
      let snapshot = try? JSONDecoder().decode(BarStore.Snapshot.self, from: data),
      !snapshot.bars.isEmpty
    {
      return snapshot
    }
    guard let legacy = defaults.stringArray(forKey: legacyKey) else { return nil }
    let home = Bar(
      name: String(localized: "Home", comment: "Name of the bar created on first launch"),
      emoji: "🏠", ingredients: Set(legacy.map { IngredientKey($0) }))
    return BarStore.Snapshot(bars: [home], currentID: home.id)
  }

  /// Moves pre-#108 bars into the store, unless the store already has bars. Returns how many.
  static func migrateLegacy(from defaults: UserDefaults, into context: ModelContext) throws -> Int {
    guard let snapshot = legacySnapshot(from: defaults),
      try BarRecords.all(in: context).isEmpty
    else { return 0 }
    try BarRecords.save(
      snapshot.bars.map {
        BarRecords.StoredBar(
          id: $0.id, name: $0.name, emoji: $0.emoji, ingredients: $0.ingredients.map(\.rawValue))
      }, in: context)
    if defaults.string(forKey: currentKey) == nil {
      defaults.set(snapshot.currentID.uuidString, forKey: currentKey)
    }
    return snapshot.bars.count
  }
}
