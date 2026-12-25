import Foundation
import OSLog
import Observation
import RecipeKit

/// A share link the app was opened with.
struct ShareImportRequest: Identifiable, Hashable {
  let id: String
}

/// Opening a share link: download the payload, work out what's new, import on confirmation.
@MainActor
@Observable
final class ShareImportModel {
  enum Phase {
    case loading
    case ready(ShareImportPlan)
    /// Imported. `localIDs` maps each shared recipe to the library's copy.
    case imported(ShareImportPlan, localIDs: [RecipeID: RecipeID])
    case failed(String)
  }

  private(set) var phase: Phase
  let library: RecipeLibrary
  @ObservationIgnored private let shareID: String?
  @ObservationIgnored private let client: (any ShareClient)?

  init(shareID: String, library: RecipeLibrary, client: any ShareClient) {
    self.shareID = shareID
    self.library = library
    self.client = client
    phase = .loading
  }

  /// Starts at a known payload (routes, tests): no download.
  init(payload: SharePayload, library: RecipeLibrary) {
    shareID = nil
    client = nil
    self.library = library
    phase = .loading
    plan(payload)
  }

  func load() async {
    guard case .loading = phase, let shareID, let client else { return }
    do {
      plan(try await client.payload(id: shareID))
    } catch is URLError {
      phase = .failed(String(localized: "Check your connection, then open the link again."))
    } catch {
      Self.log.error("Opening share \(shareID) failed: \(error)")
      phase = .failed(error.localizedDescription)
    }
  }

  private func plan(_ payload: SharePayload) {
    do {
      phase = .ready(try ShareImporter.plan(payload, in: library.container.mainContext))
    } catch {
      phase = .failed(error.localizedDescription)
    }
  }

  /// Saves new recipes (and updates, unless `includingUpdates` is false); a book's recipes are
  /// also added to Favorites, in the sender's order.
  func importShare(includingUpdates: Bool = true, now: Date = .now) {
    guard case .ready(let plan) = phase else { return }
    do {
      let localIDs = try ShareImporter.apply(
        plan, includingUpdates: includingUpdates, in: library.container.mainContext, now: now)
      library.reload()
      if let book = plan.payload.book {
        for entry in book.entries {
          if let id = localIDs[entry] { library.book.add(id, at: now) }
        }
      }
      phase = .imported(plan, localIDs: localIDs)
    } catch {
      Self.log.error("Importing a share failed: \(error)")
      phase = .failed(
        String(localized: "Couldn't save the recipes. \(error.localizedDescription)"))
    }
  }

  /// The share being opened, once downloaded.
  var payload: SharePayload? {
    switch phase {
    case .ready(let plan), .imported(let plan, _): plan.payload
    case .loading, .failed: nil
    }
  }

  /// The library's copy of a shared recipe, once it has one.
  func localRecipe(for item: ShareImportPlan.Item) -> Recipe? {
    let id: RecipeID? =
      switch phase {
      case .imported(_, let localIDs): localIDs[item.id]
      default:
        switch item.status {
        case .inLibrary(let id): id
        case .new, .update: nil
        }
      }
    return id.flatMap(library.recipe(id:))
  }

  private static let log = Logger(subsystem: "BartendersDeal", category: "Sharing")
}

#if DEBUG || AUTOMATION
extension ShareImportModel {
  /// `import/book/added`: the friend's book just added to a scratch library.
  static func importedBook() -> ShareImportModel {
    let model = ShareImportModel(
      payload: Fixtures.friendsBookPayload, library: Fixtures.scratchLibrary())
    model.importShare(now: Fixtures.day(6))
    return model
  }
}
#endif
