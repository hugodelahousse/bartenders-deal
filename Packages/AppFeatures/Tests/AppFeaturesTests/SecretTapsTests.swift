import Testing

@testable import AppFeatures

/// The Recipes title's hidden art style gesture (#151): seven quick taps, never ordinary ones.
struct SecretTapsTests {
  let start = ContinuousClock.now

  @Test func sevenQuickTapsOpen() {
    var taps = SecretTaps()
    let results = (0..<7).map { taps.tap(at: start + .milliseconds(300 * $0)) }
    #expect(results == Array(repeating: false, count: 6) + [true])
    #expect(taps.taps == 0)
  }

  @Test func aSlowTapStartsOver() {
    var taps = SecretTaps()
    for i in 0..<6 { _ = taps.tap(at: start + .milliseconds(500 * i)) }
    let late = start + .milliseconds(2500) + .seconds(2.5)
    let opensLate = taps.tap(at: late)
    #expect(!opensLate)
    #expect(taps.taps == 1)
    let opened = (1...6).map { taps.tap(at: late + .milliseconds(400 * $0)) }
    #expect(opened.last == true)
  }

  @Test func sparseTapsNeverOpen() {
    var taps = SecretTaps()
    let opened = (0..<20).contains { taps.tap(at: start + .seconds(3 * $0)) }
    #expect(!opened)
  }
}
