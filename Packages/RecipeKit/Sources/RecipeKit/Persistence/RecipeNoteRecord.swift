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

/// SwiftData row for a `RecipeNote`. Notes point at a recipe by ID (no relationship), so the seed
/// importer, which only writes `RecipeRecord`s, never touches them.
@Model
public final class RecipeNoteRecord {
  @Attribute(.unique) public private(set) var id: UUID
  public private(set) var recipeID: String
  public fileprivate(set) var text: String
  public private(set) var createdAt: Date
  public fileprivate(set) var updatedAt: Date

  public init(id: UUID = UUID(), recipeID: RecipeID, text: String, now: Date = .now) {
    self.id = id
    self.recipeID = recipeID
    self.text = text
    createdAt = now
    updatedAt = now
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
    return Dictionary(grouping: try context.fetch(descriptor).map(\.note), by: \.recipeID)
  }

  /// The notes on one recipe, newest first.
  public static func notes(for recipeID: RecipeID, in context: ModelContext) throws
    -> [RecipeNote]
  {
    let descriptor = FetchDescriptor<RecipeNoteRecord>(
      predicate: #Predicate { $0.recipeID == recipeID },
      sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
    return try context.fetch(descriptor).map(\.note)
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
    context.delete(try record(id, in: context))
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
