import Testing

@testable import AppFeatures

struct LaunchOptionsTests {
  @Test func parsesAutomationArguments() {
    let options = LaunchOptions(arguments: [
      "App", "-route", "home", "-ready-file", "/tmp/ready", "-perf", "scroll", "-perf-out",
      "/tmp/p",
    ])
    #expect(options.route == "home")
    #expect(options.readyFile == "/tmp/ready")
    #expect(options.perf == .scroll)
    #expect(options.perfOutput == "/tmp/p")
    #expect(options.isScreenshot)
  }

  @Test func plainLaunchHasNoAutomation() {
    let options = LaunchOptions(arguments: ["App", "-route"])
    #expect(options == LaunchOptions(arguments: []))
    #expect(!options.isScreenshot)
  }

  @Test func routeIdsAreUniqueAndInitialExists() {
    let ids = Routes.all.map(\.id)
    #expect(Set(ids).count == ids.count)
    #expect(Routes.named(Routes.initial) != nil)
  }
}
