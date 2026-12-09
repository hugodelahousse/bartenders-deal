import SwiftUI

/// Root view of the app. A normal launch shows the home screen over `library`; scripts/shot and
/// scripts/perf pass `-route <id>` to open a registered route (fixture data) instead.
public struct AppRoot: View {
  private let library: RecipeLibrary
  private let options: LaunchOptions

  public init(library: RecipeLibrary, options: LaunchOptions = .current) {
    self.library = library
    self.options = options
  }

  public var body: some View {
    Group {
      if let id = options.route {
        if let route = Routes.named(id) {
          route.makeView()
        } else {
          ContentUnavailableView(
            "Unknown route “\(id)”",
            systemImage: "questionmark.square.dashed",
            description: Text(Routes.all.map(\.id).joined(separator: ", "))
          )
        }
      } else {
        HomeView(library: library)
          .environment(\.recipeBook, library.book)
      }
    }
    .lowLightTheme()
    .automationHarness(options)
  }
}
