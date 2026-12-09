import SwiftUI
import UIKit

@MainActor
@Observable
final class BookTurnProbe {
  struct Result: Codable {
    let hitchRatioMsPerS: Double
    let hitchCount: Int
    let frames: Int
    let durationS: Double
    let turns: Int
  }

  static let forwardTurns = 8
  static let totalTurns = 12
  private(set) var request = 0
  private var completed = 0

  var direction: BookPageState.Direction {
    request <= Self.forwardTurns ? .next : .previous
  }

  func didTurn() {
    guard completed < request else { return }
    completed += 1
  }

  func start(completion: @escaping (Result?) -> Void) {
    var first: CFTimeInterval?
    var last: CFTimeInterval = 0
    var frames = FrameMetrics()
    _ = FrameTicker(preferredFrameRateRange: .init(minimum: 60, maximum: 120, preferred: 120)) {
      [self] link in
      defer { last = link.timestamp }
      guard let first else {
        first = link.timestamp
        request = 1
        return true
      }
      frames.record(delta: link.timestamp - last, expected: link.targetTimestamp - link.timestamp)
      let duration = link.timestamp - first
      if completed == Self.totalTurns {
        completion(frames.result(duration: duration, turns: completed))
        return false
      }
      if duration >= 15 {
        completion(nil)
        return false
      }
      if request == completed { request += 1 }
      return true
    }
  }
}

struct FrameMetrics {
  private var frames = 0
  private var hitchCount = 0
  private var hitchTime: Double = 0

  mutating func record(delta: Double, expected: Double) {
    frames += 1
    if expected > 0, delta > expected * 1.5 {
      hitchCount += 1
      hitchTime += delta - expected
    }
  }

  func result(duration: Double, turns: Int) -> BookTurnProbe.Result {
    .init(
      hitchRatioMsPerS: duration > 0 ? hitchTime * 1000 / duration : 0,
      hitchCount: hitchCount, frames: frames, durationS: duration, turns: turns
    )
  }
}

extension EnvironmentValues {
  @Entry var bookTurnProbe: BookTurnProbe?
}
