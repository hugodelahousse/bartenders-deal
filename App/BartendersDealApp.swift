import AppFeatures
import SwiftUI

@main
struct BartendersDealApp: App {
  @UIApplicationDelegateAdaptor(OrientationDelegate.self) private var orientations

  init() {
    AutomationHarness.prepare()
  }

  var body: some Scene {
    WindowGroup {
      AppRoot()
    }
  }
}
