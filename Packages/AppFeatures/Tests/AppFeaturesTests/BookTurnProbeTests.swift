import Testing

@testable import AppFeatures

struct BookTurnProbeTests {
  @Test func reportsExcessFrameTimeAsHitchRatio() {
    var frames = FrameMetrics()
    frames.record(delta: 0.01, expected: 0.01)
    frames.record(delta: 0.014, expected: 0.01)
    frames.record(delta: 0.03, expected: 0.01)

    let result = frames.result(duration: 2, turns: 1)
    #expect(result.frames == 3)
    #expect(result.hitchCount == 1)
    #expect(abs(result.hitchRatioMsPerS - 10) < 0.001)
    #expect(result.turns == 1)
  }
}
