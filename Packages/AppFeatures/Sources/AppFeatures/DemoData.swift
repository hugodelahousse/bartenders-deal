import Foundation

/// Deterministic placeholder content until RecipeKit (#3) lands. Replace it, don't build on it.
public enum DemoData {
  public struct Item: Identifiable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let detail: String
    public let symbol: String
  }

  private static let seeds: [(String, String, String)] = [
    ("Negroni", "Gin · Bitter · Stirred", "wineglass"),
    ("Daiquiri", "Rum · Sour · Shaken", "drop"),
    ("Old Fashioned", "Whiskey · Spirit-forward", "cube"),
    ("Margarita", "Tequila · Sour · Shaken", "sun.max"),
    ("Martini", "Gin · Dry · Stirred", "circle.dotted"),
    ("Manhattan", "Whiskey · Stirred", "building.2"),
    ("Mojito", "Rum · Highball", "leaf"),
    ("Whiskey Sour", "Whiskey · Sour · Shaken", "flame"),
    ("Paloma", "Tequila · Highball", "bird"),
    ("Sazerac", "Rye · Absinthe rinse", "sparkles"),
  ]

  /// 300 rows so list screens are long enough for scroll perf runs.
  public static let items: [Item] = (0..<300).map { index in
    let seed = seeds[index % seeds.count]
    let round = index / seeds.count
    return Item(
      id: index,
      name: round == 0 ? seed.0 : "\(seed.0) No. \(round + 1)",
      detail: seed.1,
      symbol: seed.2
    )
  }
}
