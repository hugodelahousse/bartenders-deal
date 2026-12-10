import Foundation
import SnapshotTesting
import Testing
import UIKit

@testable import AppFeatures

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

/// Renders `value` to an image. By default it doesn't compare pixels: it writes the PNG to
/// `$BD_SNAPSHOT_OUT/<TestFile>/` (`artifacts/snapshots/` under `scripts/test`) and only fails if
/// rendering fails (a crash fails the whole run). With `BD_STRICT_SNAPSHOTS=1`
/// (`scripts/test --strict-snapshots`) it's `assertSnapshot` against `__Snapshots__/` references.
@MainActor
func renderSnapshot<Value, Format>(
  of value: @autoclosure () throws -> Value,
  as strategy: Snapshotting<Value, Format>,
  named name: String? = nil,
  fileID: StaticString = #fileID,
  file filePath: StaticString = #filePath,
  testName: String = #function,
  line: UInt = #line,
  column: UInt = #column
) {
  // Draw in the default art style unless the value pins one (a route's `makeView()` does, inside
  // `value`), so a snapshot never inherits the previous test's style.
  Appearance.shared.override = .default
  let env = ProcessInfo.processInfo.environment
  if env["BD_STRICT_SNAPSHOTS"] == "1" {
    assertSnapshot(
      of: try value(), as: strategy, named: name, fileID: fileID, file: filePath,
      testName: testName, line: line, column: column)
    return
  }
  let outDir = URL(
    fileURLWithPath: env["BD_SNAPSHOT_OUT"]
      ?? FileManager.default.temporaryDirectory.appendingPathComponent("snapshots").path)
  let suite = URL(fileURLWithPath: "\(filePath)").deletingPathExtension().lastPathComponent
  // `route(_:style:)` → `route`, so files read `route.browse-light.png`.
  let shortName = String(testName.prefix { $0 != "(" })
  let message = verifySnapshot(
    of: try value(), as: strategy, named: name, record: .all,
    snapshotDirectory: outDir.appendingPathComponent(suite).path,
    fileID: fileID, file: filePath, testName: shortName, line: line, column: column)
  // With record: .all, success is the "Record mode is on…" message; anything else failed to render.
  if let message, !message.hasPrefix("Record mode is on") {
    Issue.record(
      Comment(rawValue: message),
      sourceLocation: SourceLocation(
        fileID: "\(fileID)", filePath: "\(filePath)", line: Int(line), column: Int(column)))
  }
}
