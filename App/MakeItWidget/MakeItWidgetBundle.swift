import AppIntents
import MakeItKit
import SwiftUI
import WidgetKit

// The widget extension is only the entry point: the Live Activity's views, attributes and intents
// live in Packages/MakeItKit, shared with the app.

@main
struct MakeItWidgetBundle: WidgetBundle {
  var body: some Widget {
    MakeItLiveActivity()
  }
}

/// Registers MakeItKit's intents (the Live Activity's buttons) with this extension.
struct MakeItWidgetIntents: AppIntentsPackage {
  static var includedPackages: [any AppIntentsPackage.Type] { [MakeItKitIntents.self] }
}
