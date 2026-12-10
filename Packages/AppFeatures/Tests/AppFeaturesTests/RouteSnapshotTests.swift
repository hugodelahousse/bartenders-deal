import SnapshotTesting
import SwiftUI
import Testing

@testable import AppFeatures

/// Snapshots every registered route in light and dark mode. New routes are covered automatically;
/// they render to `artifacts/snapshots/` (see `renderSnapshot`).
@MainActor
@Suite struct RouteSnapshotTests {
  @Test(arguments: Routes.all.map(\.id), [UIUserInterfaceStyle.light, .dark])
  func route(_ id: String, style: UIUserInterfaceStyle) async throws {
    let route = try #require(Routes.named(id))
    renderSnapshot(
      // Plates and catalog art draw on the spot: the snapshot is taken before a background load
      // could finish.
      of: UIHostingController(
        rootView: route.makeView().environment(\.plateRendersSynchronously, true)),
      as: .image(on: .phone(style), precision: 0.99, perceptualPrecision: 0.98),
      named: "\(id)-\(style == .dark ? "dark" : "light")"
    )
  }

}
