import Foundation
import OSLog

/// The key-value store small preferences sync through. `NSUbiquitousKeyValueStore` in the app; a
/// dictionary in tests.
@MainActor
protocol SyncedKeyValueStore: AnyObject {
  func object(forKey key: String) -> Any?
  func set(_ value: Any?, forKey key: String)
  @discardableResult func synchronize() -> Bool
}

extension NSUbiquitousKeyValueStore: SyncedKeyValueStore {}

/// Mirrors a few small preferences between `UserDefaults` and iCloud's key-value store, so the
/// unit (oz/ml), the sharing name, the current bar and the shopping list follow the user across devices. Views keep
/// reading `UserDefaults` (`@AppStorage`); this only copies values both ways, last writer wins.
///
/// First run on a device: values already in iCloud win (another device chose them), and local
/// values iCloud doesn't have yet are uploaded. A key this device never set is never uploaded, so
/// a new device's defaults don't overwrite the user's choices.
@MainActor
final class PreferenceSync {
  static let keys = [
    VolumeUnit.storageKey, Sharer.nameKey, BarStorage.currentKey, ShoppingList.storageKey,
  ]

  private let defaults: UserDefaults
  private let cloud: any SyncedKeyValueStore
  private let keys: [String]
  /// Called after values arrived from another device.
  private let onRemoteChange: () -> Void
  private var observers: [any NSObjectProtocol] = []
  /// What the mirror last saw in `defaults`, to tell local edits from its own writes.
  private var mirrored: [String: String] = [:]

  init(
    defaults: UserDefaults = .standard,
    cloud: any SyncedKeyValueStore = NSUbiquitousKeyValueStore.default,
    keys: [String] = PreferenceSync.keys, onRemoteChange: @escaping () -> Void = {}
  ) {
    self.defaults = defaults
    self.cloud = cloud
    self.keys = keys
    self.onRemoteChange = onRemoteChange
  }

  /// Merges once, then keeps both sides in step. Idempotent.
  func start() {
    guard observers.isEmpty else { return }
    let center = NotificationCenter.default
    observers.append(
      center.addObserver(
        forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil,
        queue: .main
      ) { [weak self] note in
        let changed = note.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String]
        MainActor.assumeIsolated { self?.pull(changed) }
      })
    observers.append(
      center.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) {
        [weak self] _ in
        MainActor.assumeIsolated { self?.push() }
      })
    cloud.synchronize()
    pull(nil, initial: true)
    push()
  }

  /// Copies iCloud's values into `defaults` (`keys`: the ones that changed; `nil`: all).
  func pull(_ changed: [String]?, initial: Bool = false) {
    var didChange = false
    for key in keys where changed?.contains(key) ?? true {
      guard let value = cloud.object(forKey: key) as? String else { continue }
      mirrored[key] = value
      if defaults.string(forKey: key) != value {
        defaults.set(value, forKey: key)
        didChange = true
      }
    }
    if didChange, !initial { onRemoteChange() }
  }

  /// Uploads local values that changed since the mirror last saw them.
  func push() {
    var didChange = false
    for key in keys {
      let value = defaults.string(forKey: key)
      if let value {
        guard mirrored[key] != value else { continue }
        mirrored[key] = value
        cloud.set(value, forKey: key)
      } else {
        // Cleared here after being synced (e.g. the sharing name removed): clear it everywhere.
        guard mirrored[key] != nil else { continue }
        mirrored[key] = nil
        cloud.set(nil, forKey: key)
      }
      didChange = true
    }
    if didChange { cloud.synchronize() }
  }
}
