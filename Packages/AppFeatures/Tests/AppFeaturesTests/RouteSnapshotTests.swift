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
    let config = ViewImageConfig.phone(style)
    let requests: [BookTextureRequest] =
      switch id {
      case "book-art": BookArtGallery.requests
      case "book-art/page": BookArtPage.requests(viewportWidth: try #require(config.size).width)
      default: []
      }
    var textures: BookTextures?
    if !requests.isEmpty {
      let loaded = await BookTextures.load(requests, scale: 3)
      try #require(loaded.images.count == requests.count)
      textures = loaded
    }
    renderSnapshot(
      of: UIHostingController(
        rootView: route.makeView().environment(\.preloadedBookTextures, textures)),
      as: .image(on: config, precision: 0.99, perceptualPrecision: 0.98),
      named: "\(id)-\(style == .dark ? "dark" : "light")"
    )
  }

}
