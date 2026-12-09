import Foundation
import SwiftData

/// One recipe in My book, in the iCloud-synced user store. `position` orders the book; a move
/// rewrites positions. CloudKit-compatible: no unique constraint (readers keep one entry per
/// recipe), every attribute has a default.
@Model
public final class BookEntryRecord {
  public internal(set) var recipeID: String = ""
  public internal(set) var addedAt: Date = Date.distantPast
  public internal(set) var position: Double = 0

  public init(recipeID: RecipeID, addedAt: Date, position: Double) {
    self.recipeID = recipeID
    self.addedAt = addedAt
    self.position = position
  }
}

/// A bar ("Home", "Steven's") and its ingredient keys, in the iCloud-synced user store. AppFeatures'
/// `BarStore` owns the logic; this is just its storage. CloudKit-compatible.
@Model
public final class BarRecord {
  public var id: UUID = UUID()
  public var name: String = ""
  public var emoji: String?
  /// `IngredientKey` raw values, sorted.
  public var ingredients: [String] = []
  public var position: Double = 0
  public var updatedAt: Date = Date.distantPast

  public init(
    id: UUID, name: String, emoji: String?, ingredients: [String], position: Double,
    updatedAt: Date
  ) {
    self.id = id
    self.name = name
    self.emoji = emoji
    self.ingredients = ingredients
    self.position = position
    self.updatedAt = updatedAt
  }
}

/// Reads and writes bars as plain values. Writes are per bar: saving a list upserts those bars and
/// never deletes the others (a bar that just arrived from another device must survive an edit made
/// before this device saw it); deleting is its own call.
public enum BarRecords {
  public struct StoredBar: Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var emoji: String?
    public var ingredients: [String]

    public init(id: UUID, name: String, emoji: String?, ingredients: [String]) {
      self.id = id
      self.name = name
      self.emoji = emoji
      self.ingredients = ingredients
    }
  }

  /// Every bar, in order, one per ID (the last edited, should sync ever produce two).
  public static func all(in context: ModelContext) throws -> [StoredBar] {
    let records = try context.fetch(
      FetchDescriptor<BarRecord>(sortBy: [SortDescriptor(\.position), SortDescriptor(\.name)]))
    var newest: [UUID: BarRecord] = [:]
    var order: [UUID] = []
    for record in records {
      if let kept = newest[record.id] {
        if record.updatedAt > kept.updatedAt { newest[record.id] = record }
      } else {
        newest[record.id] = record
        order.append(record.id)
      }
    }
    return order.compactMap { newest[$0] }.map {
      StoredBar(id: $0.id, name: $0.name, emoji: $0.emoji, ingredients: $0.ingredients)
    }
  }

  /// Inserts or updates `bars` and gives them positions in list order. Rows that already match
  /// aren't touched, so an edit to one bar syncs one record.
  public static func save(_ bars: [StoredBar], in context: ModelContext, now: Date = .now) throws {
    let existing = Dictionary(
      grouping: try context.fetch(FetchDescriptor<BarRecord>()), by: \.id)
    for (index, bar) in bars.enumerated() {
      let position = Double(index)
      let ingredients = bar.ingredients.sorted()
      let rows = existing[bar.id] ?? []
      if rows.isEmpty {
        context.insert(
          BarRecord(
            id: bar.id, name: bar.name, emoji: bar.emoji, ingredients: ingredients,
            position: position, updatedAt: now))
        continue
      }
      for row in rows
      where row.name != bar.name || row.emoji != bar.emoji || row.ingredients != ingredients
        || row.position != position
      {
        row.name = bar.name
        row.emoji = bar.emoji
        row.ingredients = ingredients
        row.position = position
        row.updatedAt = now
      }
    }
    if context.hasChanges { try context.save() }
  }

  public static func delete(_ id: UUID, in context: ModelContext) throws {
    try context.delete(model: BarRecord.self, where: #Predicate { $0.id == id })
    try context.save()
  }
}
