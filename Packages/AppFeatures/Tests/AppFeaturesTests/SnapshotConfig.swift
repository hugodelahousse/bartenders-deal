import SnapshotTesting
import UIKit

extension ViewImageConfig {
  /// iPhone 17 Pro geometry (402×874 pt) rendered at 2x to keep reference PNGs small.
  /// Tests run on the pinned simulator (scripts/lib.sh), so rendering matches across worktrees.
  static func phone(_ style: UIUserInterfaceStyle) -> ViewImageConfig {
    ViewImageConfig(
      safeArea: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0),
      size: CGSize(width: 402, height: 874),
      traits: UITraitCollection { traits in
        traits.displayScale = 2
        traits.userInterfaceStyle = style
        traits.userInterfaceIdiom = .phone
        traits.horizontalSizeClass = .compact
        traits.verticalSizeClass = .regular
      }
    )
  }
}
