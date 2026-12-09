import Testing

@testable import AppFeatures

@Suite struct CardZoomTests {
  @Test(arguments: ["iba.negroni", "cat.campari"])
  func usesMatchingCardSource(id: String) {
    #expect(CardZoom.sourceID(matching: id, sourceID: id, reduceMotion: false) == id)
  }

  @Test(arguments: ["iba.americano", nil] as [String?])
  func fallsBackForDifferentOrMissingSource(sourceID: String?) {
    #expect(
      CardZoom.sourceID(matching: "iba.negroni", sourceID: sourceID, reduceMotion: false) == nil)
  }

  @Test func fallsBackWithReduceMotion() {
    #expect(
      CardZoom.sourceID(matching: "iba.negroni", sourceID: "iba.negroni", reduceMotion: true) == nil
    )
  }
}
