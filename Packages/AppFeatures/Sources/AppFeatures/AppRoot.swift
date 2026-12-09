import SwiftUI

/// Root view of the app. Opens `LaunchOptions.route` when launched by scripts/shot or scripts/perf.
public struct AppRoot: View {
  private let options: LaunchOptions

  public init(options: LaunchOptions = .current) {
    self.options = options
  }

  public var body: some View {
    let id = options.route ?? Routes.initial
    Group {
      if let route = Routes.named(id) {
        route.makeView()
      } else {
        ContentUnavailableView(
          "Unknown route “\(id)”",
          systemImage: "questionmark.square.dashed",
          description: Text(Routes.all.map(\.id).joined(separator: ", "))
        )
      }
    }
    .lowLightTheme()
    .automationHarness(options)
  }
}
