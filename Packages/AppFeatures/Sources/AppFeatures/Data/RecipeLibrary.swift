import Foundation
import OSLog
import Observation
import RecipeKit
import SwiftData

/// The recipes the app shows, read from RecipeKit's SwiftData container: seeded recipes from the
/// local seed store, the user's own recipes, notes and book from the user store (synced with
/// iCloud on a normal launch, see `RecipeStore`).
///
/// The app uses `RecipeLibrary.live()` (on-disk stores, seed imported on launch). Routes, tests and
/// previews use `Fixtures.library` (in-memory stores with the same bundled seed), so they are
/// deterministic and never touch device state or iCloud.
@MainActor
@Observable
public final class RecipeLibrary {
  /// The SwiftData container, for views that want `@Query` (`.modelContainer(library.container)`).
  public let container: ModelContainer
  public let book: RecipeBook
  /// iCloud sync, when the user store syncs (`nil`: local only, e.g. routes and tests).
  public let sync: CloudSync?
  /// Every stored recipe, sorted by name.
  public private(set) var recipes: [Recipe] = []
  /// Notes on any recipe, by recipe ID, newest first. Edit them with `addNote(_:to:)` and friends.
  public internal(set) var notes: [RecipeID: [RecipeNote]] = [:]
  /// Bumped after changes arrive from another device, so state kept outside the library (bars)
  /// can re-read the store.
  public private(set) var remoteChanges = 0

  public init(container: ModelContainer, sync: CloudSync? = nil) {
    self.container = container
    self.sync = sync
    book = RecipeBook(knownRecipeIDs: [], context: container.mainContext)
    reload()
  }

  /// Re-reads `recipes`, notes and the book from the store.
  public func reload() {
    do {
      let fresh = try StoredRecipes.all(in: container.mainContext) { id, error in
        Self.log.error("Skipping unreadable recipe \(id): \(error)")
      }
      if fresh != recipes { recipes = fresh }
    } catch {
      Self.log.error("Recipe fetch failed: \(error)")
      recipes = []
    }
    book.updateKnownRecipeIDs(Set(recipes.map(\.id)))
    reloadNotes()
  }

  public func recipe(id: RecipeID) -> Recipe? { recipes.first { $0.id == id } }

  /// Starts watching iCloud (account status, changes from other devices). Call after the first
  /// frame: nothing here blocks the UI.
  public func startSync() {
    sync?.start { [weak self] in self?.applyRemoteChanges() }
  }

  /// Changes arrived from another device: re-read everything.
  func applyRemoteChanges() {
    reload()
    book.reload()
    remoteChanges += 1
  }

  /// Imports the bundled seed into `container` (idempotent) and returns a library over it.
  public static func seeded(container: ModelContainer, sync: CloudSync? = nil) throws
    -> RecipeLibrary
  {
    try SeedImporter.importBundledSeed(into: container.mainContext)
    return RecipeLibrary(container: container, sync: sync)
  }

  /// The app's library: the on-disk stores, the bundled seed imported when it changed (the
  /// importer only writes new or updated seed recipes), and the user store synced with iCloud.
  ///
  /// If the iCloud store can't be set up (no entitlement, a CloudKit error), the same files open
  /// local only, so nothing the user has is hidden or lost; sync resumes on a later launch. Only if
  /// the files can't be opened at all does it fall back to an in-memory store showing the seed.
  ///
  /// Tests pass a scratch `directory` and `defaults`, and `sync: .off`.
  public static func live(
    directory: URL = RecipeStore.defaultDirectory, defaults: UserDefaults = .standard,
    sync syncMode: RecipeStore.Sync = .iCloud
  ) -> RecipeLibrary {
    #if DEBUG
    // simless (scripts/peek) runs the app unsigned: CloudKit traps without its entitlement.
    let isSimless = ProcessInfo.processInfo.environment["SIMLESS_HEADLESS"] != nil
    let syncMode = isSimless ? .off : syncMode
    #endif
    let container: ModelContainer
    var sync: CloudSync?
    do {
      container = try RecipeStore.makeContainer(directory: directory, sync: syncMode)
      sync = syncMode == .iCloud ? CloudSync(status: .checking) : nil
    } catch {
      log.fault("Opening the iCloud user store failed, opening it local only: \(error)")
      do {
        container = try RecipeStore.makeContainer(directory: directory, sync: .off)
        sync = CloudSync(status: .unavailable)
      } catch {
        log.fault("Opening the recipe stores failed, using an in-memory store: \(error)")
        return inMemory()
      }
    }
    LaunchTrace.mark("stores opened")
    UserDataMigration.runIfNeeded(
      legacyStore: RecipeStore.legacyStoreURL(in: directory), defaults: defaults,
      into: container.mainContext)
    LaunchTrace.mark("user data migrated")
    do {
      try SeedImporter.importBundledSeedIfChanged(into: container.mainContext, defaults: defaults)
    } catch {
      log.fault("Importing the seed failed: \(error)")
    }
    LaunchTrace.mark("seed checked")
    defer { LaunchTrace.mark("recipes read") }
    return RecipeLibrary(container: container, sync: sync)
  }

  /// A fresh in-memory store with the bundled seed. Prefer the shared `Fixtures.library`.
  public static func inMemory() -> RecipeLibrary {
    do {
      return try seeded(container: RecipeStore.makeContainer(inMemory: true))
    } catch {
      fatalError("The bundled RecipeKit seed failed to load: \(error)")
    }
  }

  static let log = Logger(subsystem: "BartendersDeal", category: "RecipeLibrary")
}
