import SwiftUI
import UIKit

// scripts/shot, scripts/test and scripts/perf drive the app through this file, `Routes` and
// `Fixtures`. They compile into Debug builds and builds with the `AUTOMATION` condition (the
// scripts' Release build for perf), never into the App Store archive (scripts/testflight).
#if DEBUG || AUTOMATION

/// Hooks for scripts/shot and scripts/perf. Inert unless launched with their arguments.
@MainActor
public enum AutomationHarness {
  /// Launched into a route (`-route <id>`): fixture data, never the live services.
  public static var isRouteLaunch: Bool { LaunchOptions.current.route != nil }
  /// Launched by scripts/shot: animations off.
  static var isScreenshot: Bool { LaunchOptions.current.isScreenshot }

  /// Call from `App.init`.
  public static func prepare(_ options: LaunchOptions = .current) {
    LaunchTrace.mark("app init")
    if options.isScreenshot {
      UIView.setAnimationsEnabled(false)
    }
  }
}

extension View {
  func automationHarness(_ options: LaunchOptions) -> some View {
    transaction { transaction in
      if options.isScreenshot { transaction.disablesAnimations = true }
    }
    .onAppear {
      if let file = options.readyFile {
        if options.actions.isEmpty {
          ScreenshotReadiness.shared.start(writingTo: file)
        } else {
          Task { @MainActor in
            await ScreenshotReadiness.shared.idle()
            do {
              try await UIDriver.run(options.actions)
              ScreenshotReadiness.shared.start(writingTo: file)
            } catch {
              // scripts/shot prints this instead of a screenshot.
              FileManager.default.createFile(atPath: file, contents: Data("error: \(error)\n".utf8))
            }
          }
        }
      }
      if let mode = options.perf {
        PerfHarness.start(mode, output: options.perfOutput)
      }
    }
  }

  /// Holds `scripts/shot` until `pending` is false, e.g. `.screenshotPending(isLoading)`.
  public func screenshotPending(_ pending: Bool) -> some View {
    modifier(ScreenshotPendingModifier(pending: pending))
  }
}

private struct ScreenshotPendingModifier: ViewModifier {
  let pending: Bool
  @State private var token = UUID()

  func body(content: Content) -> some View {
    content
      .onAppear { ScreenshotReadiness.shared.set(token, pending: pending) }
      .onChange(of: pending) { _, pending in ScreenshotReadiness.shared.set(token, pending: pending)
      }
      .onDisappear { ScreenshotReadiness.shared.set(token, pending: false) }
  }
}

/// Touches the ready file once nothing is pending and a few frames have rendered.
@MainActor
final class ScreenshotReadiness {
  static let shared = ScreenshotReadiness()
  private var pending: Set<UUID> = []
  private var ticker: FrameTicker?

  func set(_ token: UUID, pending isPending: Bool) {
    if isPending { pending.insert(token) } else { pending.remove(token) }
  }

  /// Returns once nothing is pending and a few frames have rendered.
  func idle() async {
    await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
      var idleFrames = 0
      _ = FrameTicker { [weak self] _ in  // the display link retains the ticker until false
        idleFrames = self?.pending.isEmpty ?? true ? idleFrames + 1 : 0
        guard idleFrames >= 3 else { return true }
        done.resume()
        return false
      }
    }
  }

  func start(writingTo path: String) {
    guard ticker == nil else { return }
    var idleFrames = 0
    ticker = FrameTicker { [weak self] _ in
      guard let self else { return false }
      idleFrames = pending.isEmpty ? idleFrames + 1 : 0
      guard idleFrames >= 3 else { return true }
      FileManager.default.createFile(atPath: path, contents: Data("ready\n".utf8))
      ticker = nil
      return false
    }
  }
}

#else

/// App Store builds (no `AUTOMATION`): no launch arguments, nothing to wait for.
@MainActor
public enum AutomationHarness {
  public static func prepare() {}
  public static var isRouteLaunch: Bool { false }
  static var isScreenshot: Bool { false }
}

extension View {
  @inline(__always) public func screenshotPending(_ pending: Bool) -> some View { self }
}

#endif
