import CloudKit
import CoreData
import Foundation
import OSLog
import Observation
import RecipeKit
import SwiftUI

/// iCloud sync of the user store, as the UI sees it: whether it's syncing, and a callback when
/// another device's changes arrive. SwiftData's CloudKit mirroring does the syncing itself; this
/// only watches it. Nothing here blocks the UI: it starts after the first frame and every check is
/// async.
@MainActor
@Observable
public final class CloudSync {
  public enum Status: Equatable, Sendable {
    /// Not known yet (just launched).
    case checking
    /// Signed in to iCloud: changes sync with the user's other devices.
    case syncing
    /// Signed out of iCloud, or iCloud is off for the app: everything stays on this device.
    case off
    /// The store couldn't be set up with iCloud on this launch: local only.
    case unavailable

    /// The settings line: "Syncing with iCloud", "iCloud off".
    public var title: String {
      switch self {
      case .checking, .syncing: String(localized: "Syncing with iCloud")
      case .off: String(localized: "iCloud off", comment: "Settings: iCloud sync is turned off")
      case .unavailable: String(localized: "iCloud unavailable")
      }
    }

    public var detail: String? {
      switch self {
      case .checking, .syncing: nil
      case .off, .unavailable:
        String(localized: "Saved on this device", comment: "Settings: recipes aren't synced")
      }
    }

    public var systemImage: String {
      switch self {
      case .checking, .syncing: "checkmark.icloud"
      case .off, .unavailable: "icloud.slash"
      }
    }
  }

  public private(set) var status: Status
  @ObservationIgnored private var observers: [any NSObjectProtocol] = []
  @ObservationIgnored private var pendingReload: Task<Void, Never>?
  @ObservationIgnored private var onRemoteChange: (@MainActor () -> Void)?

  public init(status: Status) {
    self.status = status
  }

  /// Starts watching the account and incoming changes. Idempotent.
  func start(onRemoteChange: @escaping @MainActor () -> Void) {
    guard observers.isEmpty else { return }
    self.onRemoteChange = onRemoteChange
    let center = NotificationCenter.default
    // A CloudKit import finished: another device's changes are in the store.
    observers.append(
      center.addObserver(
        forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main
      ) { [weak self] note in
        let event =
          note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
          as? NSPersistentCloudKitContainer.Event
        guard let event, event.endDate != nil else { return }
        let imported = event.type == .import && event.succeeded
        if let error = event.error { Self.log.error("CloudKit \(event.type.rawValue): \(error)") }
        MainActor.assumeIsolated {
          if imported { self?.scheduleReload() }
        }
      })
    // Any store change made outside this context (the mirroring's own context included).
    observers.append(
      center.addObserver(forName: .NSPersistentStoreRemoteChange, object: nil, queue: .main) {
        [weak self] _ in
        MainActor.assumeIsolated { self?.scheduleReload() }
      })
    observers.append(
      center.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.refreshAccountStatus() }
      })
    refreshAccountStatus()
  }

  /// Coalesces bursts of notifications (an import is several) into one reload.
  private func scheduleReload() {
    pendingReload?.cancel()
    pendingReload = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(400))
      guard !Task.isCancelled else { return }
      self?.onRemoteChange?()
    }
  }

  private func refreshAccountStatus() {
    guard status != .unavailable else { return }
    Task { [weak self] in
      let container = CKContainer(identifier: RecipeStore.cloudKitContainerID)
      let account = try? await container.accountStatus()
      self?.status = account == .available ? .syncing : .off
    }
  }

  nonisolated private static let log = Logger(subsystem: "BartendersDeal", category: "CloudSync")
}

#if DEBUG || AUTOMATION
/// `ingredients/foot/sync*` routes: the foot of Ingredients, whose About shows the sharing name and
/// the iCloud line. A library over the fixture store with a fixed status (nothing is watched or
/// synced) and an offline sharer.
struct SyncStatusRoute: View {
  @State private var library: RecipeLibrary
  @State private var sharer = Sharer(client: OfflineShareClient(), defaults: Self.defaults)

  init(status: CloudSync.Status) {
    _library = State(
      initialValue: RecipeLibrary(
        container: Fixtures.library.container, sync: CloudSync(status: status)))
  }

  var body: some View {
    IngredientsView(
      model: MyBarModel(recipes: library.recipes, bars: BarStore(home: .homeBar)),
      startsAtEnd: true
    )
    .environment(library)
    .environment(\.sharer, sharer)
  }

  private static var defaults: UserDefaults {
    let suite = "routes.sync-status"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    defaults.set("Hugo", forKey: Sharer.nameKey)
    return defaults
  }
}
#endif
