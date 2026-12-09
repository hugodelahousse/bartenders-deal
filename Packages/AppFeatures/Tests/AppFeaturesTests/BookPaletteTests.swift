import Testing

@testable import AppFeatures

struct BookPaletteTests {
  @Test func pageTextKeepsContrastInTheBrightestPaperRegion() {
    let paper = BookMaterials.paperHighlight
    #expect(BookMaterials.paperInk.contrast(on: paper) >= 4.5)
    #expect(BookMaterials.paperMutedInk.contrast(on: paper) >= 4.5)
    #expect(Theme.Colors.accent.contrast(on: paper) >= 4.5)
  }
}
