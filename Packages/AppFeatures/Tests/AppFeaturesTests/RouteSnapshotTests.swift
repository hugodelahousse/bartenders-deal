import SnapshotTesting
import SwiftUI
import Testing

@testable import AppFeatures

/// Snapshots every registered route in light and dark mode. New routes are covered automatically;
/// record them with `scripts/test --record`.
@MainActor
@Suite struct RouteSnapshotTests {
  @Test(arguments: Routes.all.map(\.id), [UIUserInterfaceStyle.light, .dark])
  func route(_ id: String, style: UIUserInterfaceStyle) throws {
    let route = try #require(Routes.named(id))
    assertSnapshot(
      of: UIHostingController(rootView: route.makeView()),
      as: .image(on: .phone(style), precision: 0.99, perceptualPrecision: 0.98),
      named: "\(id)-\(style == .dark ? "dark" : "light")"
    )
  }

  /// Component snapshots: always pass `traits`, or the image follows the simulator's appearance.
  @Test func recipeRow() {
    let row = RecipeRow(recipe: Fixtures.recipe("iba.negroni")).padding().frame(width: 402)
    assertSnapshot(
      of: row,
      as: .image(
        precision: 0.99, perceptualPrecision: 0.98, layout: .sizeThatFits,
        traits: .init(userInterfaceStyle: .light)))
  }
}
