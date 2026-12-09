import SwiftUI

/// A screen that `scripts/shot <id>` can open directly and that `RouteSnapshotTests` snapshots
/// in light and dark mode. Register every screen worth looking at in `Routes.all`.
///
/// Route builders must be deterministic: build the screen from seeded data, never from the
/// network, the clock, or on-device state.
public struct Route: Identifiable, Sendable {
  public let id: String
  private let build: @MainActor @Sendable () -> AnyView

  public init<Content: View>(
    _ id: String, @ViewBuilder _ build: @escaping @MainActor @Sendable () -> Content
  ) {
    self.id = id
    self.build = { AnyView(build()) }
  }

  @MainActor public func makeView() -> AnyView { build() }
}

public enum Routes {
  /// The single registry of routes. Keep one `Route("…")` per line: `scripts/shot --list` greps it.
  public static let all: [Route] = [
    Route("home") { HomeView(items: DemoData.items) },
    Route("detail") { NavigationStack { DemoDetailView(item: DemoData.items[0]) } },
    Route("gallery") { GalleryIndex() },
    Route("gallery-tokens") { GalleryPage.tokens.view },
    Route("gallery-type") { GalleryPage.type.view },
    Route("gallery-controls") { GalleryPage.controls.view },
    Route("gallery-cards") { GalleryPage.cards.view },
    Route("gallery-browse") { GalleryPage.browse.view },
    Route("gallery-detail") { GalleryPage.detail.view },
    Route("gallery-detail-paper") { GalleryPage.detailPaper.view },
  ]

  /// The screen shown on a normal launch.
  public static let initial = "home"

  public static func named(_ id: String) -> Route? { all.first { $0.id == id } }
}
