import Foundation
import Observation
import SwiftData

/// The user's favorites (♥): the ordered recipe IDs they love. Membership is independent of seed
/// revisions. Called the book in code and in the share format, Favorites in the app.
///
/// Stored as `BookEntryRecord`s in the user store (synced with iCloud), or kept in memory when
/// there's no context (routes, previews). Every change re-reads the store first, so an entry that
/// just arrived from another device is kept. Entries whose recipe isn't in the library (yet: it
/// may still be syncing) stay stored but hidden.
@MainActor
@Observable
public final class RecipeBook {
  public struct Entry: Codable, Hashable, Sendable, Identifiable {
    public let recipeID: RecipeID
    public let addedAt: Date
    public var id: RecipeID { recipeID }

    public init(recipeID: RecipeID, addedAt: Date) {
      self.recipeID = recipeID
      self.addedAt = addedAt
    }
  }

  /// Where versions before #108 kept the book (`[Entry]` as JSON in `UserDefaults.standard`).
  nonisolated public static let legacyStorageKey = "recipeBook.entries"

  @ObservationIgnored private let context: ModelContext?
  private var storedEntries: [Entry]
  private var knownRecipeIDs: Set<RecipeID>

  /// Omit `context` for an empty, in-memory book.
  public init(knownRecipeIDs: Set<RecipeID>, context: ModelContext? = nil) {
    self.context = context
    self.knownRecipeIDs = knownRecipeIDs
    storedEntries = []
    storedEntries = read()
  }

  public var entries: [Entry] { storedEntries.filter { knownRecipeIDs.contains($0.recipeID) } }

  /// Updates which stored entries are visible when the recipe library changes.
  public func updateKnownRecipeIDs(_ ids: Set<RecipeID>) {
    knownRecipeIDs = ids
  }

  /// Re-reads the store (after changes synced from another device).
  public func reload() {
    let fresh = read()
    if fresh != storedEntries { storedEntries = fresh }
  }

  /// The visible favorites' IDs.
  public var ids: Set<RecipeID> { Set(entries.map(\.recipeID)) }

  public func contains(_ id: RecipeID) -> Bool {
    knownRecipeIDs.contains(id) && storedEntries.contains { $0.recipeID == id }
  }

  public func add(_ id: RecipeID, at date: Date = .now) {
    reload()
    guard knownRecipeIDs.contains(id), !contains(id) else { return }
    storedEntries.append(Entry(recipeID: id, addedAt: date))
    guard let context else { return }
    let last = (try? context.fetch(BookEntries.ordered))?.last?.position ?? -1
    context.insert(BookEntryRecord(recipeID: id, addedAt: date, position: last + 1))
    BookEntries.save(context)
  }

  public func remove(_ id: RecipeID) {
    reload()
    guard storedEntries.contains(where: { $0.recipeID == id }) else { return }
    storedEntries.removeAll { $0.recipeID == id }
    guard let context else { return }
    try? context.delete(model: BookEntryRecord.self, where: #Predicate { $0.recipeID == id })
    BookEntries.save(context)
  }

  /// Adds the recipe, or removes it.
  public func toggle(_ id: RecipeID) {
    if contains(id) { remove(id) } else { add(id) }
  }

  /// Moves a recipe to its final index among visible entries.
  public func move(_ id: RecipeID, to index: Int) {
    reload()
    let slots = storedEntries.indices.filter { knownRecipeIDs.contains(storedEntries[$0].recipeID) }
    var visible = slots.map { storedEntries[$0] }
    guard visible.indices.contains(index),
      let source = visible.firstIndex(where: { $0.recipeID == id }), source != index
    else { return }
    let entry = visible.remove(at: source)
    visible.insert(entry, at: index)
    for (slot, value) in zip(slots, visible) { storedEntries[slot] = value }
    guard let context, let records = try? context.fetch(BookEntries.ordered) else { return }
    let positions = Dictionary(
      storedEntries.enumerated().map { ($1.recipeID, Double($0)) }, uniquingKeysWith: { a, _ in a })
    for record in records {
      if let position = positions[record.recipeID], record.position != position {
        record.position = position
      }
    }
    BookEntries.save(context)
  }

  private func read() -> [Entry] {
    guard let context else { return storedEntries }
    guard let records = try? context.fetch(BookEntries.ordered) else { return storedEntries }
    var seen = Set<RecipeID>()
    return records.compactMap { record in
      seen.insert(record.recipeID).inserted
        ? Entry(recipeID: record.recipeID, addedAt: record.addedAt) : nil
    }
  }
}

enum BookEntries {
  static var ordered: FetchDescriptor<BookEntryRecord> {
    FetchDescriptor(sortBy: [SortDescriptor(\.position), SortDescriptor(\.addedAt)])
  }

  static func save(_ context: ModelContext) {
    guard context.hasChanges else { return }
    do { try context.save() } catch { context.rollback() }
  }
}
