import SnapshotTesting
import SwiftUI
import UIKit

extension ViewImageConfig {
  /// iPhone 17 Pro geometry (402×874 pt). Images render at the simulator's scale (3x).
  /// Tests run on the pinned simulator (scripts/lib.sh), so rendering matches across worktrees.
  static func phone(_ style: UIUserInterfaceStyle) -> ViewImageConfig {
    ViewImageConfig(
      safeArea: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0),
      size: CGSize(width: 402, height: 874),
      traits: UITraitCollection { traits in
        traits.userInterfaceStyle = style
        traits.userInterfaceIdiom = .phone
        traits.horizontalSizeClass = .compact
        traits.verticalSizeClass = .regular
      }
    )
  }
}

/// The test bundle's NSPrincipalClass (project.yml), created once when the bundle loads, before
/// any test. Tests start the moment the host app finishes launching; glass captured before the
/// app's first frames settle comes out in one of two slightly different tints, depending on the
/// launch. Letting the run loop turn for a second first makes glass snapshots deterministic.
@objc(HostSettle)
final class HostSettle: NSObject {
  override init() {
    super.init()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
  }
}

// Snapshot strategies for this repo. Use these instead of `.image(...)`: they draw through the
// host app's key window (`drawHierarchyInKeyWindow`), the only path where Liquid Glass renders.
// The tests run inside the app (TEST_HOST in project.yml), so there is always a key window.

extension Snapshotting where Value == UIViewController, Format == UIImage {
  /// A full screen on the pinned iPhone geometry.
  static func screen(_ style: UIUserInterfaceStyle) -> Snapshotting {
    .image(
      on: .phone(style), drawHierarchyInKeyWindow: true, precision: 0.99,
      perceptualPrecision: 0.98)
  }
}

extension Snapshotting where Value: SwiftUI.View, Format == UIImage {
  /// A component at its fitting size. Always pass traits, or the image follows the simulator's
  /// appearance.
  static func component(
    traits: UITraitCollection, layout: SwiftUISnapshotLayout = .sizeThatFits
  ) -> Snapshotting {
    .image(
      drawHierarchyInKeyWindow: true, precision: 0.99, perceptualPrecision: 0.98,
      layout: layout, traits: traits)
  }
}
