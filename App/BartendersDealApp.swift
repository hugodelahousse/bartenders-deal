import AppFeatures
import SwiftUI

@main
struct BartendersDealApp: App {
  init() {
    AutomationHarness.prepare()
  }

  var body: some Scene {
    WindowGroup {
      AppRoot()
    }
  }
}
