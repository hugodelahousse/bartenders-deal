import Foundation
import Observation

/// The ordered recipe IDs in a user's book. Membership is independent of seed revisions.
@MainActor
@Observable
public final class RecipeBook {
  public struct Entry: Codable, Hashable, Sendable, Identifiable {
    public let recipeID: RecipeID
    public let addedAt: Date
    public var id: RecipeID { recipeID }
  }

  private static let storageKey = "recipeBook.entries"
  private let defaults: UserDefaults?
  private var storedEntries: [Entry]
  private var knownRecipeIDs: Set<RecipeID>

  /// Omit defaults for an empty, in-memory book.
  public init(knownRecipeIDs: Set<RecipeID>, defaults: UserDefaults? = nil) {
    self.defaults = defaults
    self.knownRecipeIDs = knownRecipeIDs
    storedEntries =
      defaults?.data(forKey: Self.storageKey)
      .flatMap { try? JSONDecoder().decode([Entry].self, from: $0) } ?? []
  }

  public var entries: [Entry] { storedEntries.filter { knownRecipeIDs.contains($0.recipeID) } }

  /// Updates which stored entries are visible when the recipe library changes.
  public func updateKnownRecipeIDs(_ ids: Set<RecipeID>) {
    knownRecipeIDs = ids
  }

  public func contains(_ id: RecipeID) -> Bool {
    knownRecipeIDs.contains(id) && storedEntries.contains { $0.recipeID == id }
  }

  public func add(_ id: RecipeID, at date: Date = .now) {
    guard knownRecipeIDs.contains(id), !contains(id) else { return }
    storedEntries.append(Entry(recipeID: id, addedAt: date))
    save()
  }

  public func remove(_ id: RecipeID) {
    guard let index = storedEntries.firstIndex(where: { $0.recipeID == id }) else { return }
    storedEntries.remove(at: index)
    save()
  }

  /// Moves a recipe to its final index among visible entries.
  public func move(_ id: RecipeID, to index: Int) {
    let slots = storedEntries.indices.filter { knownRecipeIDs.contains(storedEntries[$0].recipeID) }
    var visible = slots.map { storedEntries[$0] }
    guard visible.indices.contains(index),
      let source = visible.firstIndex(where: { $0.recipeID == id }), source != index
    else { return }
    let entry = visible.remove(at: source)
    visible.insert(entry, at: index)
    for (slot, value) in zip(slots, visible) { storedEntries[slot] = value }
    save()
  }

  private func save() {
    guard let defaults, let data = try? JSONEncoder().encode(storedEntries) else { return }
    defaults.set(data, forKey: Self.storageKey)
  }
}
