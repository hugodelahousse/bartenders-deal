import Foundation
import SwiftData

/// What opening a share would do to the library, recipe by recipe. Build it with
/// `ShareImporter.plan(_:in:)`, show it, then `ShareImporter.apply(_:in:)` once the user confirms.
public struct ShareImportPlan: Hashable, Sendable {
  public enum Status: Hashable, Sendable {
    /// Not in the library yet: becomes a new `user.<uuid>` recipe.
    case new
    /// Already here: a seeded recipe, the user's own recipe, or a copy imported from this
    /// recipe at the same or a newer revision. The associated ID is the local recipe.
    case inLibrary(RecipeID)
    /// Imported before, and the share has a newer revision of it. The ID is the local copy.
    case update(RecipeID)
  }

  public struct Item: Hashable, Sendable, Identifiable {
    /// The recipe as shared (the sender's ID).
    public let recipe: Recipe
    public let status: Status
    public var id: RecipeID { recipe.id }
  }

  public let payload: SharePayload
  /// In share order (book order for a book).
  public let items: [Item]

  public var newCount: Int { items.count { $0.status == .new } }
  public var updateCount: Int {
    items.count {
      if case .update = $0.status { true } else { false }
    }
  }
  /// Nothing to write: every recipe is already in the library.
  public var isAlreadyImported: Bool { newCount == 0 && updateCount == 0 }
}

/// Turns a `SharePayload` into user recipes. Shared recipes never keep the sender's ID: each new
/// one gets a fresh `user.<uuid>` and remembers where it came from (`Recipe.importedFrom`), so
/// opening the same link twice finds the copy, and a newer revision can update it.
public enum ShareImporter {
  public static func plan(_ payload: SharePayload, in context: ModelContext) throws
    -> ShareImportPlan
  {
    let index = try LibraryIndex(context)
    let items = payload.recipes.map { incoming in
      ShareImportPlan.Item(recipe: incoming, status: index.status(of: incoming))
    }
    return ShareImportPlan(payload: payload, items: items)
  }

  /// Saves the plan's new recipes and, if `includingUpdates`, its updates. Returns the local ID
  /// of every shared recipe (sender ID → local ID), e.g. to add a book's entries to My book.
  @discardableResult
  public static func apply(
    _ plan: ShareImportPlan, includingUpdates: Bool = true, in context: ModelContext,
    now: Date = .now
  ) throws -> [RecipeID: RecipeID] {
    let index = try LibraryIndex(context)
    var localIDs: [RecipeID: RecipeID] = [:]
    for item in plan.items {
      switch item.status {
      case .new: localIDs[item.id] = UserRecipes.newID()
      case .inLibrary(let id), .update(let id): localIDs[item.id] = id
      }
    }
    for item in plan.items {
      let shouldWrite =
        switch item.status {
        case .new: true
        case .update: includingUpdates
        case .inLibrary: false
        }
      guard shouldWrite, let localID = localIDs[item.id] else { continue }
      var copy = item.recipe
      copy.id = localID
      copy.source = .user
      copy.ibaCategory = nil
      copy.image = nil
      // Links in a share are untrusted; seeded recipes keep theirs in the seed.
      copy.sourceURL = nil
      copy.revision = 1
      copy.importedFrom = ShareOrigin(
        recipeID: item.id, revision: item.recipe.revision, sharedBy: plan.payload.sharedBy)
      if let parent = copy.remixedFrom {
        // A parent shared alongside (or imported earlier) points at its local copy; a seeded
        // parent keeps its ID; anything else stays as-is and simply doesn't resolve.
        copy.remixedFrom = localIDs[parent] ?? index.importedCopies[parent]?.id ?? parent
      }
      try UserRecipes.save(copy, in: context, now: now)
    }
    return localIDs
  }

  /// Every stored recipe by ID, and imported copies by the sender's recipe ID.
  private struct LibraryIndex {
    var recipes: [RecipeID: Recipe] = [:]
    var importedCopies: [RecipeID: Recipe] = [:]

    init(_ context: ModelContext) throws {
      for record in try context.fetch(FetchDescriptor<RecipeRecord>()) {
        guard let recipe = try? record.recipe() else { continue }
        recipes[recipe.id] = recipe
        if let origin = recipe.importedFrom {
          // Keep the newest copy if the same recipe was somehow imported twice.
          if (importedCopies[origin.recipeID]?.importedFrom?.revision ?? .min) < origin.revision {
            importedCopies[origin.recipeID] = recipe
          }
        }
      }
    }

    func status(of incoming: Recipe) -> ShareImportPlan.Status {
      if recipes[incoming.id] != nil { return .inLibrary(incoming.id) }
      if let copy = importedCopies[incoming.id], let origin = copy.importedFrom {
        return origin.revision >= incoming.revision ? .inLibrary(copy.id) : .update(copy.id)
      }
      return .new
    }
  }
}
