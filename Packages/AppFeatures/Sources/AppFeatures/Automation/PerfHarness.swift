import Darwin
import Foundation
import UIKit

/// Measures launch time and scroll hitches in-process for scripts/perf.
///
/// - launch: wall time from process start (kernel) to the first display refresh after the root
///   view appears.
/// - scroll: drives the largest on-screen UIScrollView at a constant speed with a display link and
///   sums frame overruns (hitch time ratio, ms of hitch per second of scrolling, as Instruments).
@MainActor
enum PerfHarness {
  struct Result: Codable {
    var launchMs: Double
    var scroll: ScrollResult?
    var pageTurns: BookTurnProbe.Result?
  }

  struct ScrollResult: Codable {
    var hitchRatioMsPerS: Double
    var hitchCount: Int
    var frames: Int
    var durationS: Double
    var distancePt: Double
  }

  static func start(
    _ mode: LaunchOptions.PerfMode, output: String?, bookTurnProbe: BookTurnProbe?
  ) {
    // The display link retains the ticker until the closure returns false.
    _ = FrameTicker { _ in
      let launchMs = (Date().timeIntervalSince1970 - processStartTime()) * 1000
      var result = Result(launchMs: launchMs)
      switch mode {
      case .launch:
        write(result, to: output)
      case .scroll:
        // Let the first screen settle before scrolling.
        Task { @MainActor in
          try? await Task.sleep(for: .seconds(1))
          guard let scrollView = largestScrollView() else {
            write(result, to: output)
            return
          }
          ScrollProbe(scrollView: scrollView) { scroll in
            result.scroll = scroll
            write(result, to: output)
          }.start()
        }
      case .bookTurns:
        Task { @MainActor in
          try? await Task.sleep(for: .seconds(1))
          guard let bookTurnProbe else {
            write(result, to: output)
            return
          }
          bookTurnProbe.start { turns in
            result.pageTurns = turns
            write(result, to: output)
          }
        }
      }
      return false
    }
  }

  private static func write(_ result: Result, to path: String?) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    guard let data = try? encoder.encode(result) else { return }
    if let path {
      FileManager.default.createFile(atPath: path, contents: data)
    } else {
      print(String(decoding: data, as: UTF8.self))
    }
  }

  private static func processStartTime() -> TimeInterval {
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
    guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0 else { return 0 }
    let start = info.kp_proc.p_un.__p_starttime
    return TimeInterval(start.tv_sec) + TimeInterval(start.tv_usec) / 1_000_000
  }

  private static func largestScrollView() -> UIScrollView? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
    var best: UIScrollView?
    func visit(_ view: UIView) {
      if let scrollView = view as? UIScrollView,
        scrollView.contentSize.height > scrollView.bounds.height * 2,
        scrollView.bounds.height > (best?.bounds.height ?? 0)
      {
        best = scrollView
      }
      view.subviews.forEach(visit)
    }
    windows.forEach(visit)
    return best
  }
}

@MainActor
private final class ScrollProbe {
  private let scrollView: UIScrollView
  private let completion: (PerfHarness.ScrollResult) -> Void
  private let speed: CGFloat = 3000  // pt/s, a brisk fling
  private let maxDuration: CFTimeInterval = 8
  private var ticker: FrameTicker?
  private var startTime: CFTimeInterval?
  private var lastTime: CFTimeInterval = 0
  private var startOffset: CGFloat = 0
  private var hitchTime: CFTimeInterval = 0
  private var hitchCount = 0
  private var frames = 0

  init(scrollView: UIScrollView, completion: @escaping (PerfHarness.ScrollResult) -> Void) {
    self.scrollView = scrollView
    self.completion = completion
  }

  func start() {
    ticker = FrameTicker { [self] link in tick(link) }
  }

  private func tick(_ link: CADisplayLink) -> Bool {
    defer { lastTime = link.timestamp }
    guard let startTime else {
      startTime = link.timestamp
      startOffset = scrollView.contentOffset.y
      return true
    }
    let delta = link.timestamp - lastTime
    let expected = link.targetTimestamp - link.timestamp
    frames += 1
    if delta > expected * 1.5 {
      hitchCount += 1
      hitchTime += delta - expected
    }
    let maxY =
      scrollView.contentSize.height - scrollView.bounds.height
      + scrollView.adjustedContentInset.bottom
    let nextY = min(scrollView.contentOffset.y + speed * delta, maxY)
    scrollView.contentOffset.y = nextY
    let elapsed = link.timestamp - startTime
    guard nextY >= maxY || elapsed >= maxDuration else { return true }
    completion(
      .init(
        hitchRatioMsPerS: elapsed > 0 ? hitchTime * 1000 / elapsed : 0,
        hitchCount: hitchCount,
        frames: frames,
        durationS: elapsed,
        distancePt: nextY - startOffset
      ))
    ticker = nil
    return false
  }
}
