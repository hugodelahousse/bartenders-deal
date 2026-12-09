import Foundation
import OSLog
import Observation
import RecipeKit
import SwiftData

/// The recipes the app shows, read from RecipeKit's SwiftData store.
///
/// The app uses `RecipeLibrary.live()` (on-disk store, seed imported on launch). Routes, tests and
/// previews use `Fixtures.library` (in-memory store with the same bundled seed), so they are
/// deterministic and never touch device state.
@MainActor
@Observable
public final class RecipeLibrary {
  /// The SwiftData container, for views that want `@Query` (`.modelContainer(library.container)`).
  public let container: ModelContainer
  /// Every stored recipe, sorted by name.
  public private(set) var recipes: [Recipe] = []
  /// Notes on any recipe, by recipe ID, newest first. Edit them with `addNote(_:to:)` and friends.
  public internal(set) var notes: [RecipeID: [RecipeNote]] = [:]

  public init(container: ModelContainer) {
    self.container = container
    reload()
  }

  /// Re-reads `recipes` from the store.
  public func reload() {
    let descriptor = FetchDescriptor<RecipeRecord>(sortBy: [SortDescriptor(\.name)])
    do {
      recipes = try container.mainContext.fetch(descriptor).compactMap { record in
        do {
          return try record.recipe()
        } catch {
          Self.log.error("Skipping unreadable recipe \(record.id): \(error)")
          return nil
        }
      }
    } catch {
      Self.log.error("Recipe fetch failed: \(error)")
      recipes = []
    }
    reloadNotes()
  }

  public func recipe(id: RecipeID) -> Recipe? { recipes.first { $0.id == id } }

  /// Imports the bundled seed into `container` (idempotent) and returns a library over it.
  public static func seeded(container: ModelContainer) throws -> RecipeLibrary {
    try SeedImporter.importBundledSeed(into: container.mainContext)
    return RecipeLibrary(container: container)
  }

  /// The app's library: the on-disk store, with the bundled seed imported on every launch (the
  /// importer only writes new or updated seed recipes). Falls back to an in-memory store if the
  /// on-disk one can't be opened, so the app still shows the seed.
  public static func live() -> RecipeLibrary {
    do {
      return try seeded(container: RecipeStore.makeContainer())
    } catch {
      log.fault("Opening the recipe store failed, using an in-memory store: \(error)")
      return inMemory()
    }
  }

  /// A fresh in-memory store with the bundled seed. Prefer the shared `Fixtures.library`.
  public static func inMemory() -> RecipeLibrary {
    do {
      return try seeded(container: RecipeStore.makeContainer(inMemory: true))
    } catch {
      fatalError("The bundled RecipeKit seed failed to load: \(error)")
    }
  }

  private static let log = Logger(subsystem: "BartendersDeal", category: "RecipeLibrary")
}
