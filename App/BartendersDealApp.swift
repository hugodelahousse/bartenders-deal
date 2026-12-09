import AppFeatures
import SwiftUI

@main
struct BartendersDealApp: App {
  /// Opens the on-disk recipe store and imports the bundled IBA seed (idempotent).
  @State private var library: RecipeLibrary

  init() {
    AutomationHarness.prepare()
    _library = State(initialValue: RecipeLibrary.live())
  }

  var body: some Scene {
    WindowGroup {
      AppRoot(library: library)
    }
  }
}
