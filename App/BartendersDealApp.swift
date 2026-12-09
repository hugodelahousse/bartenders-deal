import AppFeatures
import SwiftUI

@main
struct BartendersDealApp: App {
  /// Opens the on-disk recipe store and imports the bundled IBA seed (idempotent).
  /// Route launches (scripts/shot, scripts/perf) render fixture data, so they skip the on-disk store.
  @State private var library: RecipeLibrary

  init() {
    AutomationHarness.prepare()
    let library = LaunchOptions.current.route == nil ? RecipeLibrary.live() : Fixtures.library
    _library = State(initialValue: library)
  }

  var body: some Scene {
    WindowGroup {
      AppRoot(library: library)
    }
  }
}
