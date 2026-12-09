import Foundation
import RecipeKit
import SwiftData
import Testing

@testable import AppFeatures

/// #108: what existing users have survives the move to the synced store, and preferences follow
/// the user through iCloud's key-value store.
@MainActor
struct UserDataMigrationTests {
  /// The store a pre-#108 build wrote (RecipeKit's migration fixture), read from the source tree.
  static let fixture = URL(filePath: #filePath)
    .deletingLastPathComponent()
    .appending(path: "../../../RecipeKit/Tests/RecipeKitTests/Fixtures/LegacyStoreV1")
    .standardized

  @Test func upgradeKeepsRecipesNotesBookAndBars() throws {
    let directory = FileManager.default.temporaryDirectory
      .appending(path: "UserDataMigrationTests-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try FileManager.default.copyItem(
      at: Self.fixture.appending(path: "default.store"),
      to: RecipeStore.legacyStoreURL(in: directory))
    let suite = "UserDataMigrationTests.\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(
      try Data(contentsOf: Self.fixture.appending(path: "recipeBook.entries.json")),
      forKey: RecipeBook.legacyStorageKey)
    let home = Bar(name: "Home", emoji: "🏠", ingredients: ["gin", "campari", "sweet-vermouth"])
    let cabin = Bar(name: "Cabin", ingredients: ["rum", "lime"])
    defaults.set(
      try JSONEncoder().encode(BarStore.Snapshot(bars: [home, cabin], currentID: cabin.id)),
      forKey: BarStorage.key)
    defaults.set(VolumeUnit.oz.rawValue, forKey: VolumeUnit.storageKey)

    do {
      let library = RecipeLibrary.live(directory: directory, defaults: defaults, sync: .off)
      #expect(library.recipes.count == Fixtures.library.recipes.count + 3)
      #expect(
        library.userRecipes.map(\.name) == ["Garden Collins", "Mezcal Negroni", "Steven's Sour"])
      #expect(
        library.notes(for: "iba.negroni").map(\.text) == ["Stir 30 seconds", "A bit more orange"])
      #expect(library.book.entries.map(\.recipeID).first == "iba.negroni")
      #expect(library.book.entries.count == 3)
      let bars = BarStore.live(context: library.container.mainContext, defaults: defaults)
      #expect(bars.bars == [home, cabin])
      #expect(bars.current == cabin)
      #expect(defaults.bool(forKey: UserDataMigration.doneKey))
      // An edit after the upgrade.
      try library.deleteNote(try #require(library.notes(for: "iba.negroni").last?.id))
    }

    // Next launch: not migrated again (the deleted note stays deleted), everything still there.
    let again = RecipeLibrary.live(directory: directory, defaults: defaults, sync: .off)
    #expect(again.userRecipes.count == 3)
    #expect(again.notes(for: "iba.negroni").map(\.text) == ["Stir 30 seconds"])
    #expect(again.book.entries.count == 3)
    #expect(defaults.string(forKey: VolumeUnit.storageKey) == "oz")
  }

  @Test func newInstallHasNothingToMigrate() throws {
    let directory = FileManager.default.temporaryDirectory
      .appending(path: "UserDataMigrationTests-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    let suite = "UserDataMigrationTests.\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let library = RecipeLibrary.live(directory: directory, defaults: defaults, sync: .off)
    #expect(library.recipes.count == Fixtures.library.recipes.count)
    #expect(library.userRecipes.isEmpty)
    #expect(library.book.entries.isEmpty)
    #expect(try BarRecords.all(in: library.container.mainContext).isEmpty)
  }
}

@MainActor
final class FakeKeyValueStore: SyncedKeyValueStore {
  var values: [String: Any] = [:]
  func object(forKey key: String) -> Any? { values[key] }
  func set(_ value: Any?, forKey key: String) { values[key] = value }
  func synchronize() -> Bool { true }
}

@MainActor
struct PreferenceSyncTests {
  let key = VolumeUnit.storageKey
  let defaults: UserDefaults

  init() throws {
    let suite = "PreferenceSyncTests.\(UUID())"
    defaults = try #require(UserDefaults(suiteName: suite))
  }

  @Test func uploadsLocalChoicesOnFirstRun() {
    defaults.set("oz", forKey: key)
    let cloud = FakeKeyValueStore()
    PreferenceSync(defaults: defaults, cloud: cloud).push()
    #expect(cloud.values[key] as? String == "oz")
  }

  @Test func neverUploadsWhatThisDeviceDidNotSet() {
    let cloud = FakeKeyValueStore()
    let sync = PreferenceSync(defaults: defaults, cloud: cloud)
    sync.pull(nil, initial: true)
    sync.push()
    #expect(cloud.values.isEmpty)
  }

  @Test func anotherDevicesChoiceWins() {
    defaults.set("ml", forKey: key)
    let cloud = FakeKeyValueStore()
    cloud.values[key] = "oz"
    var remoteChanges = 0
    let sync = PreferenceSync(defaults: defaults, cloud: cloud) { remoteChanges += 1 }
    sync.pull(nil, initial: true)
    sync.push()
    #expect(defaults.string(forKey: key) == "oz")
    #expect(cloud.values[key] as? String == "oz")
    #expect(remoteChanges == 0)

    // Later, the other device switches to ml.
    cloud.values[key] = "ml"
    sync.pull([key])
    #expect(defaults.string(forKey: key) == "ml")
    #expect(remoteChanges == 1)

    // And a local edit goes up; clearing a value clears it everywhere.
    defaults.set("oz", forKey: key)
    sync.push()
    #expect(cloud.values[key] as? String == "oz")
    defaults.removeObject(forKey: key)
    sync.push()
    #expect(cloud.values[key] == nil)
  }
}
