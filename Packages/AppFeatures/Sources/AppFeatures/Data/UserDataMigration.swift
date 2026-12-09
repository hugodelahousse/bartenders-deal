import Foundation
import OSLog
import RecipeKit
import SwiftData

/// Moves what the user had before #108 into the synced user store, once per device:
/// their recipes and notes (old `default.store`), My book and bars (`UserDefaults`), and the
/// current bar (into the synced preferences).
///
/// Every step is idempotent and nothing old is deleted, so a crash halfway just runs it again on
/// the next launch, and a downgrade still finds the old data. `doneKey` is set only once every
/// step has saved.
enum UserDataMigration {
  static let doneKey = "userData.migratedToSyncedStore"

  @MainActor
  static func runIfNeeded(legacyStore: URL, defaults: UserDefaults, into context: ModelContext) {
    guard !defaults.bool(forKey: doneKey) else { return }
    do {
      let result = try LegacyStoreMigration.migrate(
        legacyStore: legacyStore, bookDefaults: defaults, into: context)
      let bars = try BarStorage.migrateLegacy(from: defaults, into: context)
      defaults.set(true, forKey: doneKey)
      log.notice(
        "Migrated \(result.recipes) recipes, \(result.notes) notes, \(result.bookEntries) book entries, \(bars) bars"
      )
    } catch {
      // Not marked done: tried again next launch. The old data is untouched either way.
      log.fault("Migrating to the synced store failed: \(error)")
    }
  }

  private static let log = Logger(subsystem: "BartendersDeal", category: "Migration")
}
