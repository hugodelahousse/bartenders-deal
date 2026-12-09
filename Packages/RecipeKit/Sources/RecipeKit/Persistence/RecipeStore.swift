import Foundation
import SwiftData

/// The app's SwiftData container: two stores in one container.
///
/// - **Seed** (`seed.store`): `RecipeRecord`s imported from the bundled seeds on every launch. Local
///   to the device, never synced: each device imports the same seed itself.
/// - **User** (`user.store`): everything the user makes: their recipes (`UserRecipeRecord`), notes,
///   My book and bars. With `sync: .iCloud` this store mirrors to the user's CloudKit private
///   database, so its models follow CloudKit's rules (`RecipeStoreTests` checks them).
///
/// A model type belongs to exactly one store, so seed rows can't land in the synced store.
/// Before #108 everything lived in one local `default.store`; `LegacyStoreMigration` copies the
/// user's data out of it once.
public enum RecipeStore {
  public static let seedModels: [any PersistentModel.Type] = [RecipeRecord.self]
  public static let userModels: [any PersistentModel.Type] = [
    UserRecipeRecord.self, RecipeNoteRecord.self, BookEntryRecord.self, BarRecord.self,
  ]
  public static let schema = Schema(seedModels + userModels)

  public static let seedConfigurationName = "Seed"
  public static let userConfigurationName = "User"
  /// The CloudKit container the user store syncs with (see project.yml's entitlements).
  public static let cloudKitContainerID = "iCloud.com.hugodelahousse.BartendersDeal"

  public enum Sync: Sendable, Equatable {
    /// Local only (tests, previews, or when iCloud can't be set up).
    case off
    /// The user store mirrors to the CloudKit private database `cloudKitContainerID`.
    case iCloud
  }

  /// Where the on-disk stores live by default (Application Support, like SwiftData's default).
  public static var defaultDirectory: URL { URL.applicationSupportDirectory }

  public static func seedStoreURL(in directory: URL) -> URL {
    directory.appending(path: "seed.store")
  }

  public static func userStoreURL(in directory: URL) -> URL {
    directory.appending(path: "user.store")
  }

  /// The single store every version before #108 used (SwiftData's default URL).
  public static func legacyStoreURL(in directory: URL) -> URL {
    directory.appending(path: "default.store")
  }

  /// Builds the app's model container. Pass `inMemory: true` for tests and previews.
  public static func makeContainer(
    inMemory: Bool = false, directory: URL? = nil, sync: Sync = .off
  ) throws -> ModelContainer {
    let seedSchema = Schema(seedModels)
    let userSchema = Schema(userModels)
    let seed: ModelConfiguration
    let user: ModelConfiguration
    if inMemory {
      seed = ModelConfiguration(
        seedConfigurationName, schema: seedSchema, isStoredInMemoryOnly: true,
        cloudKitDatabase: .none)
      user = ModelConfiguration(
        userConfigurationName, schema: userSchema, isStoredInMemoryOnly: true,
        cloudKitDatabase: .none)
    } else {
      let directory = directory ?? defaultDirectory
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      seed = ModelConfiguration(
        seedConfigurationName, schema: seedSchema, url: seedStoreURL(in: directory),
        cloudKitDatabase: .none)
      user = ModelConfiguration(
        userConfigurationName, schema: userSchema, url: userStoreURL(in: directory),
        cloudKitDatabase: sync == .iCloud ? .private(cloudKitContainerID) : .none)
    }
    return try ModelContainer(for: schema, configurations: seed, user)
  }
}
