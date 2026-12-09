import AppFeatures
import SwiftUI

@main
struct BartendersDealApp: App {
  init() {
    AutomationHarness.prepare()
    // Siri phrases name recipes, bars and ingredients: refresh them when those change.
    if LaunchOptions.current.route == nil {
      AppServices.shared.onEntitiesChange = {
        BartendersDealShortcuts.updateAppShortcutParameters()
      }
    }
  }

  var body: some Scene {
    WindowGroup {
      AppRoot()
    }
  }
}
