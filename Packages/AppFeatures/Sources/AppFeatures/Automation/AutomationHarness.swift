import SwiftUI
import UIKit

/// Hooks for scripts/shot and scripts/perf. Inert unless launched with their arguments.
@MainActor
public enum AutomationHarness {
  /// Call from `App.init`.
  public static func prepare(_ options: LaunchOptions = .current) {
    if options.isScreenshot {
      UIView.setAnimationsEnabled(false)
    }
  }
}

extension View {
  func automationHarness(_ options: LaunchOptions) -> some View {
    modifier(AutomationModifier(options: options))
  }

  /// Holds `scripts/shot` until `pending` is false, e.g. `.screenshotPending(isLoading)`.
  public func screenshotPending(_ pending: Bool) -> some View {
    modifier(ScreenshotPendingModifier(pending: pending))
  }
}

private struct AutomationModifier: ViewModifier {
  let options: LaunchOptions
  @State private var bookTurnProbe: BookTurnProbe?

  init(options: LaunchOptions) {
    self.options = options
    _bookTurnProbe = State(initialValue: options.perf == .bookTurns ? BookTurnProbe() : nil)
  }

  func body(content: Content) -> some View {
    content
      .environment(\.bookTurnProbe, bookTurnProbe)
      .transaction { transaction in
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
                FileManager.default.createFile(
                  atPath: file, contents: Data("error: \(error)\n".utf8))
              }
            }
          }
        }
        if let mode = options.perf {
          PerfHarness.start(mode, output: options.perfOutput, bookTurnProbe: bookTurnProbe)
        }
      }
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

/// Calls `onFrame` on every display refresh until it returns false.
@MainActor
final class FrameTicker: NSObject {
  private let onFrame: @MainActor (CADisplayLink) -> Bool

  init(
    preferredFrameRateRange: CAFrameRateRange? = nil,
    onFrame: @escaping @MainActor (CADisplayLink) -> Bool
  ) {
    self.onFrame = onFrame
    super.init()
    let link = CADisplayLink(target: self, selector: #selector(tick))
    if let preferredFrameRateRange { link.preferredFrameRateRange = preferredFrameRateRange }
    link.add(to: .main, forMode: .common)
  }

  @objc private func tick(_ link: CADisplayLink) {
    if !onFrame(link) { link.invalidate() }
  }
}
