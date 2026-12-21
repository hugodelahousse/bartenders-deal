import OSLog
import SwiftUI
import UIKit

extension ArtStyle {
  /// The home screen icon that goes with the style: an alternate icon in `App/`
  /// (`scripts/app-icons` draws them), or `nil` for the primary one (the riso coupe).
  var appIconName: String? {
    switch self {
    case .engraved: "AppIcon-Engraved"
    case .riso: nil
    }
  }
}

extension View {
  /// Switches the home screen icon when the user picks another art style. Only on a change, not
  /// at launch: iOS confirms every switch with an alert. The one exception: an icon the app no
  /// longer has (Painted's, dropped in 1.0) is put back to the style's.
  func appIconFollowsArtStyle() -> some View {
    onChange(of: Appearance.shared.artStyle) { _, style in AppIcon.show(style) }
      .task { AppIcon.replaceRetired(with: Appearance.shared.artStyle) }
  }
}

@MainActor
enum AppIcon {
  static func show(_ style: ArtStyle) {
    let app = UIApplication.shared
    guard app.supportsAlternateIcons, app.alternateIconName != style.appIconName else { return }
    app.setAlternateIconName(style.appIconName) { error in
      if let error { log.error("Couldn't switch the app icon: \(error.localizedDescription)") }
    }
  }

  /// Alternate icons earlier versions could set that the app doesn't ship anymore.
  static let retiredNames: Set<String> = ["AppIcon-Painted"]

  static func replaceRetired(with style: ArtStyle) {
    guard let current = UIApplication.shared.alternateIconName, retiredNames.contains(current)
    else { return }
    show(style)
  }

  nonisolated private static let log = Logger(subsystem: "BartendersDeal", category: "AppIcon")
}
