import SwiftUI

/// Root view of the app. A normal launch shows the home screen over the live library and bars
/// (`AppServices.shared`, opened on first use); scripts/shot and scripts/perf pass `-route <id>` to
/// open a registered route (fixture data) instead, which never opens the on-disk store.
public struct AppRoot: View {
  #if DEBUG || AUTOMATION
  private let options: LaunchOptions

  public init(options: LaunchOptions = .current) {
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
        live
      }
    }
    .lowLightTheme()
    .automationHarness(options)
  }
  #else
  public init() {}

  public var body: some View {
    live.lowLightTheme()
  }
  #endif

  private var live: some View {
    LiveHome()
      .environment(\.preparationPlanner, .live)
      .environment(\.recipeBook, AppServices.shared.library.book)
      .appIconFollowsArtStyle()
  }
}

/// The home screen over the live services. A view of its own, with no inputs, so `AppRoot.body`
/// running again (it reads theme tokens, so it does on every art style change) doesn't rebuild
/// `HomeView`, whose init matches the whole library against the bar.
private struct LiveHome: View {
  var body: some View {
    HomeView(services: .shared)
  }
}
