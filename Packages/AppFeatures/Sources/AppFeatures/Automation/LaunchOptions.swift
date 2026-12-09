import Foundation

/// Launch arguments used by scripts/shot and scripts/perf (`-route home -ready-file /tmp/x`).
public struct LaunchOptions: Equatable, Sendable {
  public enum PerfMode: String, Sendable {
    /// Report process-start → first-frame time, then idle.
    case launch
    /// Also auto-scroll the largest scroll view on screen and report the hitch ratio.
    case scroll
    case bookTurns = "book-turns"
  }

  /// Route id from `Routes.all` to open instead of the normal home screen.
  public var route: String?
  /// Host path to touch once the screen is rendered and idle (screenshot mode).
  public var readyFile: String?
  public var perf: PerfMode?
  /// Host path for the perf JSON result.
  public var perfOutput: String?
  /// UI steps to perform before signalling ready (`-do tap:Gin -do type:search=lime`). See UIDriver.
  public var actions: [String]

  public static let current = LaunchOptions(arguments: ProcessInfo.processInfo.arguments)

  public init(arguments: [String]) {
    func value(_ flag: String) -> String? {
      guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else {
        return nil
      }
      return arguments[index + 1]
    }
    route = value("-route")
    readyFile = value("-ready-file")
    perf = value("-perf").flatMap(PerfMode.init(rawValue:))
    perfOutput = value("-perf-out")
    actions = arguments.indices.dropLast().filter { arguments[$0] == "-do" }.map {
      arguments[$0 + 1]
    }
  }

  public var isScreenshot: Bool { readyFile != nil }
}
