import ImageIO
import RecipeKit
import SwiftUI
import Testing
import UniformTypeIdentifiers

@testable import AppFeatures

/// Exports the painted kit for the web viewer (tools/painted-drinks-web): every recipe as a card
/// and as a hero, plus a matrix of parametric variations (every glass × every ice,
/// every garnish, a range of liquid colors). Runs only when asked:
///
///     TEST_RUNNER_BD_PAINTED_EXPORT=/abs/out scripts/test --only AppFeaturesTests/PaintedDrinkExport
@MainActor
struct PaintedDrinkExport {
  nonisolated static let out = ProcessInfo.processInfo.environment["BD_PAINTED_EXPORT"]

  static let card = CGSize(width: 200, height: 300)
  static let hero = CGSize(width: 320, height: 480)

  @Test(.enabled(if: out != nil)) func export() throws {
    let root = URL(fileURLWithPath: Self.out!)
    let fm = FileManager.default
    try? fm.removeItem(at: root)
    for dir in ["cards", "heroes", "variations"] {
      try fm.createDirectory(
        at: root.appendingPathComponent(dir), withIntermediateDirectories: true)
    }
    var recipes: [[String: Any]] = []
    for recipe in Fixtures.library.recipes {
      let drink = PaintedDrink(recipe: recipe)
      try writeCard(drink, to: root.appendingPathComponent("cards/\(recipe.id).jpg"))
      let hero = try #require(PaintedDrinkRenderer.image(drink, size: Self.hero, framing: .hero))
      try write(
        hero, to: root.appendingPathComponent("heroes/\(recipe.id).jpg"), type: .jpeg, quality: 0.85
      )
      recipes.append([
        "id": recipe.id, "name": recipe.name, "glass": recipe.glass.rawValue,
        "vessel": "\(drink.vessel)", "ice": recipe.ice.rawValue,
        "technique": recipe.technique.rawValue,
        "garnishes": recipe.garnishes.map(\.name),
        "spirits": recipe.tags.baseSpirits.map(\.rawValue),
        "secondTone": drink.secondTone.map { if case .top = $0 { "top" } else { "bottom" } } ?? "",
      ])
    }

    var variations: [[String: Any]] = []
    func variation(_ group: String, _ name: String, _ drink: PaintedDrink, _ tags: [String: String])
      throws
    {
      let file = "variations/\(group)-\(variations.count).jpg"
      try writeCard(drink, to: root.appendingPathComponent(file))
      variations.append(["group": group, "name": name, "file": file, "tags": tags])
    }

    // Every glass × every ice, with one drink color.
    let amber = RGBA(hex: 0xB8641C, alpha: 0.85)
    let ices: [(ProceduralDrink.IceKind, String)] = [
      (.none, "No ice"), (.bigCube, "Big rock"), (.cubes, "Cubes"), (.cracked, "Cracked"),
      (.crushed, "Crushed"),
    ]
    for glass in PaintedGlass.allCases {
      for (ice, iceName) in ices {
        let base = ProceduralDrink(glass: .rocks, ice: ice, liquid: amber, seed: 7)
        try variation(
          "glass-ice", "\(glass) · \(iceName)", PaintedDrink(base: base, vessel: glass),
          ["glass": "\(glass)", "ice": iceName])
      }
    }

    // Every garnish, in a glass it suits.
    let garnishes:
      [(ProceduralDrink.Garnish, PaintedGlass, ProceduralDrink.IceKind, String, RGBA?)] = [
        (.twist(RGBA(hex: 0xF28A1E)), .oldFashioned, .bigCube, "Orange twist", nil),
        (.twist(RGBA(hex: 0xF5D63A)), .martini, .none, "Lemon twist", nil),
        (.wheel(RGBA(hex: 0xF28A1E)), .oldFashioned, .cubes, "Orange slice (in drink)", nil),
        (.wheel(RGBA(hex: 0x8CC63E)), .highball, .cubes, "Lime wheel (on rim)", nil),
        (.wedge(RGBA(hex: 0x8CC63E)), .doubleRocks, .cracked, "Lime wedge", nil),
        (.cherry, .coupe, .none, "Cherry (sunk)", nil),
        (.cherry, .hurricane, .crushed, "Cherry (on ice)", nil),
        (.olive, .martini, .none, "Olive pick", nil),
        (.mint, .julepCup, .crushed, "Mint sprig", nil),
        (.coffeeBeans, .coupe, .none, "Coffee beans", RGBA(hex: 0xC8A070)),
        (.nutmeg, .coupe, .none, "Nutmeg", RGBA(hex: 0xF2E8D6)),
        (.berries, .oldFashioned, .crushed, "Berries", nil),
        (.grapes, .wine, .none, "Grapes", nil),
        (.pineapple, .hurricane, .crushed, "Pineapple", nil),
        (.celery, .highball, .none, "Celery", nil),
        (.chili, .oldFashioned, .none, "Chili", nil),
        (.passionFruit, .copo, .crushed, "Passion fruit", nil),
      ]
    for (g, glass, ice, name, foam) in garnishes {
      let base = ProceduralDrink(
        glass: .rocks, ice: ice, liquid: RGBA(hex: 0xD86A2A, alpha: 0.8), foam: foam,
        garnishes: [g], seed: 11)
      try variation(
        "garnish", name, PaintedDrink(base: base, vessel: glass),
        ["garnish": name, "glass": "\(glass)"])
    }

    // Liquid colors, clarity and extras.
    let liquids: [(String, RGBA, RGBA?, Bool, PaintedDrink.Tone?)] = [
      ("Campari red", RGBA(hex: 0xC0141C, alpha: 0.9), nil, false, nil),
      ("Clear, gin", RGBA(hex: 0xE8E4D0, alpha: 0.3), nil, false, nil),
      ("Lime, hazy", RGBA(hex: 0xD8E6A0, alpha: 0.55), nil, false, nil),
      ("Amber, whiskey", RGBA(hex: 0xB8641C, alpha: 0.8), nil, false, nil),
      ("Espresso + crema", RGBA(hex: 0x1E0E06, alpha: 0.95), RGBA(hex: 0xC8A070), false, nil),
      ("Cream, opaque", RGBA(hex: 0xF2E8D6, alpha: 0.95), nil, false, nil),
      ("Blue curaçao", RGBA(hex: 0x1E7FD8, alpha: 0.75), nil, false, nil),
      ("Egg-white foam", RGBA(hex: 0xE0D890, alpha: 0.6), RGBA(hex: 0xF4EEE2), false, nil),
      ("Sparkling", RGBA(hex: 0xEEDC9A, alpha: 0.4), nil, true, nil),
      (
        "Sunk grenadine", RGBA(hex: 0xF5A030, alpha: 0.85), nil, false, .bottom(RGBA(hex: 0xC0142C))
      ),
      (
        "Floated rum", RGBA(hex: 0xEEDC9A, alpha: 0.6), nil, true,
        .top(RGBA(hex: 0x5A2A0A, alpha: 0.9))
      ),
      ("Salt rim", RGBA(hex: 0xD8E6A0, alpha: 0.5), nil, false, nil),
    ]
    for (i, l) in liquids.enumerated() {
      let glass: PaintedGlass = i < 8 ? .coupe : .highball
      let base = ProceduralDrink(
        glass: .rocks, ice: i < 8 ? .none : .cubes, liquid: l.1, foam: l.2, sparkling: l.3,
        rim: l.0 == "Salt rim", seed: 3)
      try variation(
        "liquid", l.0,
        PaintedDrink(base: base, vessel: l.0 == "Salt rim" ? .coupe : glass, secondTone: l.4),
        ["liquid": l.0])
    }

    let manifest: [String: Any] = [
      "kitVersion": PaintedDrinkRenderer.kitVersion,
      "card": [Self.card.width, Self.card.height], "hero": [Self.hero.width, Self.hero.height],
      "recipes": recipes, "variations": variations,
    ]
    let data = try JSONSerialization.data(
      withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: root.appendingPathComponent("manifest.json"))
  }

  func writeCard(_ drink: PaintedDrink, to url: URL) throws {
    let image = try #require(PaintedDrinkRenderer.image(drink, size: Self.card, framing: .card))
    try write(image, to: url, type: .jpeg, quality: 0.8)
  }

  func write(_ image: CGImage, to url: URL, type: UTType, quality: Double = 1) throws {
    let dest = try #require(
      CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(
      dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    #expect(CGImageDestinationFinalize(dest))
  }
}
