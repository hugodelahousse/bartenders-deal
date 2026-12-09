import Foundation
import SwiftData

/// A note a user keeps on a recipe ("a bit more lime"). Any recipe can have notes, seeded or not.
public struct RecipeNote: Hashable, Sendable, Identifiable {
  public var id: UUID
  public var recipeID: RecipeID
  public var text: String
  public var createdAt: Date
  public var updatedAt: Date

  public init(id: UUID, recipeID: RecipeID, text: String, createdAt: Date, updatedAt: Date) {
    self.id = id
    self.recipeID = recipeID
    self.text = text
    self.createdAt = createdAt
    self.updatedAt = updatedAt
  }

  public var isEdited: Bool { updatedAt > createdAt }
}

/// SwiftData row for a `RecipeNote`, in the iCloud-synced user store. Notes point at a recipe by ID
/// (no relationship), so they work for seeded recipes, which live in the local seed store.
/// CloudKit-compatible: no unique constraint, every attribute has a default.
@Model
public final class RecipeNoteRecord {
  public private(set) var id: UUID = UUID()
  public private(set) var recipeID: String = ""
  public fileprivate(set) var text: String = ""
  public private(set) var createdAt: Date = Date.distantPast
  public fileprivate(set) var updatedAt: Date = Date.distantPast

  public init(id: UUID = UUID(), recipeID: RecipeID, text: String, now: Date = .now) {
    self.id = id
    self.recipeID = recipeID
    self.text = text
    createdAt = now
    updatedAt = now
  }

  /// A note copied from an older store (`LegacyStoreMigration`), dates and all.
  init(id: UUID, recipeID: RecipeID, text: String, createdAt: Date, updatedAt: Date) {
    self.id = id
    self.recipeID = recipeID
    self.text = text
    self.createdAt = createdAt
    self.updatedAt = updatedAt
  }

  public var note: RecipeNote {
    RecipeNote(id: id, recipeID: recipeID, text: text, createdAt: createdAt, updatedAt: updatedAt)
  }
}

/// Notes CRUD. Text is trimmed; an empty note is never stored.
public enum RecipeNotes {
  /// Every note, grouped by recipe ID, newest first.
  public static func all(in context: ModelContext) throws -> [RecipeID: [RecipeNote]] {
    let descriptor = FetchDescriptor<RecipeNoteRecord>(
      sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
    return Dictionary(grouping: unique(try context.fetch(descriptor)), by: \.recipeID)
  }

  /// The notes on one recipe, newest first.
  public static func notes(for recipeID: RecipeID, in context: ModelContext) throws
    -> [RecipeNote]
  {
    let descriptor = FetchDescriptor<RecipeNoteRecord>(
      predicate: #Predicate { $0.recipeID == recipeID },
      sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
    return unique(try context.fetch(descriptor))
  }

  /// One note per ID, the last edited. Synced rows have no unique constraint, so a note could in
  /// theory arrive twice; readers never show it twice.
  private static func unique(_ records: [RecipeNoteRecord]) -> [RecipeNote] {
    var newest: [UUID: RecipeNote] = [:]
    var order: [UUID] = []
    for note in records.map(\.note) {
      if let kept = newest[note.id] {
        if note.updatedAt > kept.updatedAt { newest[note.id] = note }
      } else {
        newest[note.id] = note
        order.append(note.id)
      }
    }
    return order.compactMap { newest[$0] }
  }

  @discardableResult
  public static func add(
    _ text: String, to recipeID: RecipeID, id: UUID = UUID(), in context: ModelContext,
    now: Date = .now
  ) throws -> RecipeNote {
    let text = try cleaned(text)
    let record = RecipeNoteRecord(id: id, recipeID: recipeID, text: text, now: now)
    context.insert(record)
    try context.save()
    return record.note
  }

  @discardableResult
  public static func update(
    _ id: UUID, text: String, in context: ModelContext, now: Date = .now
  ) throws -> RecipeNote {
    let record = try self.record(id, in: context)
    let text = try cleaned(text)
    if record.text != text {
      record.text = text
      record.updatedAt = now
      try context.save()
    }
    return record.note
  }

  public static func delete(_ id: UUID, in context: ModelContext) throws {
    _ = try record(id, in: context)
    // Every copy, should sync ever have produced two.
    try context.delete(model: RecipeNoteRecord.self, where: #Predicate { $0.id == id })
    try context.save()
  }

  /// Deletes every note on a recipe (when the recipe itself is deleted). Doesn't save.
  static func deleteAll(for recipeID: RecipeID, in context: ModelContext) throws {
    try context.delete(model: RecipeNoteRecord.self, where: #Predicate { $0.recipeID == recipeID })
  }

  private static func record(_ id: UUID, in context: ModelContext) throws -> RecipeNoteRecord {
    let descriptor = FetchDescriptor<RecipeNoteRecord>(predicate: #Predicate { $0.id == id })
    guard let record = try context.fetch(descriptor).first else {
      throw RecipeEditError.noteNotFound(id)
    }
    return record
  }

  private static func cleaned(_ text: String) throws -> String {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { throw RecipeEditError.emptyNote }
    return text
  }
}

public enum RecipeEditError: Error, Equatable {
  /// Only `user.*` recipes can be saved or deleted; seeded ones are remixed instead.
  case notAUserRecipe(RecipeID)
  case recipeNotFound(RecipeID)
  case emptyName
  case emptyNote
  case noteNotFound(UUID)
}
