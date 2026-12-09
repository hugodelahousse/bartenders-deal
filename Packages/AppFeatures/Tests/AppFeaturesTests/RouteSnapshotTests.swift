import SnapshotTesting
import SwiftUI
import Testing

@testable import AppFeatures

/// Snapshots every registered route in light and dark mode. New routes are covered automatically;
/// they render to `artifacts/snapshots/` (see `renderSnapshot`).
@MainActor
@Suite(.serialized) struct RouteSnapshotTests {
  @Test(arguments: Routes.all.map(\.id), [UIUserInterfaceStyle.light, .dark])
  func route(_ id: String, style: UIUserInterfaceStyle) async throws {
    let route = try #require(Routes.named(id))
    if id == "catalog" || id.hasPrefix("catalog/") {
      let catalog = try #require(Fixtures.catalog)
      for url in catalog.items.compactMap(CatalogThumbnails.url(for:)) {
        _ = await CatalogThumbnails.load(url)
      }
    }
    let image = await captureReadySnapshot(of: route.makeView(), config: .phone(style))
    renderSnapshot(
      of: image,
      as: .image(precision: 0.99, perceptualPrecision: 0.98),
      named: "\(id)-\(style == .dark ? "dark" : "light")"
    )
  }

}
