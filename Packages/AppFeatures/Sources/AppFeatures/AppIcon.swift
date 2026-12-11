import OSLog
import SwiftUI
import UIKit

extension ArtStyle {
  /// The home screen icon that goes with the style: an alternate icon in `App/`
  /// (`scripts/app-icons` draws the plate ones), or `nil` for the primary one (the riso coupe).
  var appIconName: String? {
    switch self {
    case .painted: "AppIcon-Painted"
    case .engraved: "AppIcon-Engraved"
    case .riso: nil
    }
  }
}

extension View {
  /// Switches the home screen icon when the user picks another art style. Only on a change, not
  /// at launch: iOS confirms every switch with an alert.
  func appIconFollowsArtStyle() -> some View {
    onChange(of: Appearance.shared.artStyle) { _, style in AppIcon.show(style) }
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

  nonisolated private static let log = Logger(subsystem: "BartendersDeal", category: "AppIcon")
}
