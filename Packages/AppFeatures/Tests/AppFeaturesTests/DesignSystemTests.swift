import Foundation
import Testing

@testable import AppFeatures

/// Contrast and token checks for direction C and its riso skin. The numbers here are the ones
/// quoted in docs/art-direction/README.md; keep them in sync.
struct DesignSystemTests {
  static let skins: [(String, Theme.ColorRoles)] = [
    ("lowLight", .lowLight), ("riso", .riso),
  ]

  @Test(arguments: skins)
  func textRolesPassAAOnPageAndSurface(_ skin: String, _ c: Theme.ColorRoles) {
    let roles = [
      ("textPrimary", c.textPrimary), ("textSecondary", c.textSecondary),
      ("textTertiary", c.textTertiary), ("accent", c.accent), ("action", c.action),
      ("destructive", c.destructive),
    ]
    for (name, color) in roles {
      #expect(color.contrast(on: c.background) >= 4.5, "\(skin) \(name) on background")
      #expect(color.contrast(on: c.surface) >= 4.5, "\(skin) \(name) on surface")
    }
  }

  @Test(arguments: skins)
  func filledControlsPassAA(_ skin: String, _ c: Theme.ColorRoles) {
    #expect(c.onAction.contrast(on: c.action) >= 4.5, "\(skin)")
    #expect(c.onSelection.contrast(on: c.selection) >= 4.5, "\(skin)")
  }

  /// The scrim must carry text even when the art is pure white (worst case for #13).
  @Test(arguments: skins)
  func scrimKeepsTextLegibleOnWhiteArt(_ skin: String, _ c: Theme.ColorRoles) {
    let white = RGBA(hex: 0xFFFFFF)
    let atTextTop = Palette.black.opacity(LegibilityScrim.textFloor).over(white)
    #expect(c.textPrimary.contrast(on: atTextTop) >= 4.5, "\(skin)")
    #expect(c.accent.contrast(on: atTextTop) >= 4.5, "\(skin)")
    // Meta lines sit lower, where the scrim is at least halfway to `edge`.
    let lower = Palette.black.opacity((LegibilityScrim.textFloor + LegibilityScrim.edge) / 2)
      .over(white)
    #expect(c.textSecondary.contrast(on: lower) >= 4.5, "\(skin)")
  }

  /// The user's style persists; a pinned one (routes, tests) doesn't.
  @Test func artStylePersistsButOverrideDoesNot() throws {
    let suite = "DesignSystemTests.artStyle"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    let appearance = Appearance(defaults: defaults)
    #expect(appearance.current == .default)
    appearance.artStyle = .riso
    appearance.override = .engraved
    #expect(appearance.current == .engraved)
    #expect(Appearance(defaults: defaults).current == .riso)
    // Painted was dropped in 1.0: anyone who had it opens in the default style.
    defaults.set("painted", forKey: ArtStyle.storageKey)
    #expect(Appearance(defaults: defaults).current == .default)
    #expect(ArtStyle.riso.skin == .riso && ArtStyle.engraved.skin == .lowLight)
  }

  @Test func contrastMathMatchesWCAG() {
    #expect(abs(RGBA(hex: 0xFFFFFF).contrast(on: RGBA(hex: 0x000000)) - 21) < 0.01)
    #expect(abs(RGBA(hex: 0x777777).contrast(on: RGBA(hex: 0xFFFFFF)) - 4.48) < 0.01)
  }

  @Test func movementStopsWithReduceMotion() {
    let snappy = Theme.Motion.snappy
    #expect(Theme.Motion.unlessReduced(snappy, reduceMotion: true) == nil)
    #expect(Theme.Motion.unlessReduced(snappy, reduceMotion: false) == snappy)
  }

  @Test func placeholderArtIsStablePerSeed() {
    #expect(PlaceholderArt(seed: "Negroni") == PlaceholderArt(seed: "Negroni"))
    let names = ["Negroni", "Daiquiri", "Last Word", "Paloma", "Sazerac", "Martini"]
    #expect(Set(names.map { PlaceholderArt(seed: $0) }).count > 1)
  }

  @Test func typeStylesAreUniqueAndOnGrid() {
    #expect(Set(TextStyle.all.map(\.name)).count == TextStyle.all.count)
    #expect(TextStyle.all.allSatisfy { $0.style.size >= 11 })
    #expect(TextStyle.all.allSatisfy { $0.style.skinned(.riso).size >= 11 })
  }

  /// Riso swaps names and labels for the plates' faces, and leaves reading text alone.
  @Test func risoSkinsNamesAndLabelsOnly() {
    #expect(TextStyle.displayLarge.skinned(.riso).face == .condensed)
    #expect(TextStyle.eyebrow.skinned(.riso).face == .mono)
    #expect(TextStyle.body.skinned(.riso).face == .sfPro)
    #expect(TextStyle.step.skinned(.riso).face == .sfPro)
    #expect(TextStyle.title.skinned(.lowLight).face == .newYork)
  }
}
