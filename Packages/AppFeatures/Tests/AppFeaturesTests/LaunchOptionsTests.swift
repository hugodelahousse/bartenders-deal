import Testing
import UIKit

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

  @Test func parsesBookTurnPerfMode() {
    let options = LaunchOptions(arguments: ["App", "-route", "book/stress", "-perf", "book-turns"])
    #expect(options.route == "book/stress")
    #expect(options.perf == .bookTurns)
  }

  @Test func collectsRepeatedDoActionsInOrder() {
    let options = LaunchOptions(arguments: [
      "App", "-route", "browse", "-do", "tap:Spirit", "-do", "type:search=lime", "-do",
    ])
    #expect(options.actions == ["tap:Spirit", "type:search=lime"])
  }

  @MainActor @Test func parsesDriverActions() throws {
    #expect(try UIDriver.Action("tap:Gin") == .tap("Gin"))
    #expect(try UIDriver.Action("type:search=lime=x") == .type(target: "search", text: "lime=x"))
    #expect(try UIDriver.Action("type:=lime") == .type(target: nil, text: "lime"))
    #expect(try UIDriver.Action("type:lime") == .type(target: nil, text: "lime"))
    #expect(try UIDriver.Action("wait:0.5") == .wait(0.5))
    #expect(try UIDriver.Action("dismiss") == .dismiss)
    #expect(throws: UIDriver.Failure.self) { try UIDriver.Action("swipe:up") }
    #expect(throws: UIDriver.Failure.self) { try UIDriver.Action("tap") }
  }

  @Test func routeIdsAreUnique() {
    let ids = Routes.all.map(\.id)
    #expect(Set(ids).count == ids.count)
  }

  @MainActor @Test func driverReadsIdentifierWithoutProtocolConformance() {
    let node = AccessibilityNode()
    #expect(UIDriver.identifier(node) == "detail.book-toggle")
    node.accessibilityIdentifier = ""
    #expect(UIDriver.identifier(node) == nil)
    #expect(UIDriver.identifier(NSObject()) == nil)
  }
}

private final class AccessibilityNode: NSObject {
  @objc var accessibilityIdentifier = "detail.book-toggle"
}
