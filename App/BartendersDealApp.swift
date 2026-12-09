import AppFeatures
import SwiftUI

@main
struct BartendersDealApp: App {
  /// Opens the on-disk recipe store and imports the bundled IBA seed (idempotent).
  /// Route launches (scripts/shot, scripts/perf) render fixture data, so they skip the on-disk store.
  @State private var library: RecipeLibrary

  init() {
    AutomationHarness.prepare()
    // As the AppFeatures test host, stay out of the way: no on-disk store, no seed import.
    let isTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    let library =
      LaunchOptions.current.route == nil && !isTestHost ? RecipeLibrary.live() : Fixtures.library
    _library = State(initialValue: library)
  }

  var body: some Scene {
    WindowGroup {
      AppRoot(library: library)
    }
  }
}
