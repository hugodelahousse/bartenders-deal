import Testing

@testable import AppFeatures

/// Contrast and token checks for direction C. The numbers here are the ones quoted in
/// docs/art-direction/README.md; keep them in sync.
struct DesignSystemTests {
  typealias C = Theme.Colors

  @Test(arguments: [
    ("textPrimary", C.textPrimary), ("textSecondary", C.textSecondary),
    ("textTertiary", C.textTertiary), ("accent", C.accent), ("action", C.action),
    ("destructive", C.destructive),
  ])
  func textRolesPassAAOnPageAndSurface(_ name: String, _ color: RGBA) {
    #expect(color.contrast(on: C.background) >= 4.5, "\(name) on background")
    #expect(color.contrast(on: C.surface) >= 4.5, "\(name) on surface")
  }

  @Test func filledControlsPassAA() {
    #expect(C.onAction.contrast(on: C.action) >= 4.5)
    #expect(C.onSelection.contrast(on: C.selection) >= 4.5)
  }

  /// The scrim must carry text even when the art is pure white (worst case for #13).
  @Test func scrimKeepsTextLegibleOnWhiteArt() {
    let white = RGBA(hex: 0xFFFFFF)
    let atTextTop = Palette.black.opacity(LegibilityScrim.textFloor).over(white)
    #expect(C.textPrimary.contrast(on: atTextTop) >= 4.5)
    #expect(C.accent.contrast(on: atTextTop) >= 4.5)
    // Meta lines sit lower, where the scrim is at least halfway to `edge`.
    let lower = Palette.black.opacity((LegibilityScrim.textFloor + LegibilityScrim.edge) / 2)
      .over(white)
    #expect(C.textSecondary.contrast(on: lower) >= 4.5)
  }

  @Test func contrastMathMatchesWCAG() {
    #expect(abs(RGBA(hex: 0xFFFFFF).contrast(on: RGBA(hex: 0x000000)) - 21) < 0.01)
    #expect(abs(RGBA(hex: 0x777777).contrast(on: RGBA(hex: 0xFFFFFF)) - 4.48) < 0.01)
  }

  @Test func placeholderArtIsStablePerSeed() {
    #expect(PlaceholderArt(seed: "Negroni") == PlaceholderArt(seed: "Negroni"))
    let names = ["Negroni", "Daiquiri", "Last Word", "Paloma", "Sazerac", "Martini"]
    #expect(Set(names.map { PlaceholderArt(seed: $0) }).count > 1)
  }

  @Test func typeStylesAreUniqueAndOnGrid() {
    #expect(Set(TextStyle.all.map(\.name)).count == TextStyle.all.count)
    #expect(TextStyle.all.allSatisfy { $0.style.size >= 11 })
  }
}
