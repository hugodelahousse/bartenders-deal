import RecipeKit
import SwiftUI

/// Contact sheet for the procedural drinks: one recipe per glass, plus a few colors, foams and
/// garnishes. Route `procedural`.
struct ProceduralContactSheet: View {
  static let ids = [
    "iba.dry-martini", "iba.negroni", "iba.old-fashioned", "iba.mai-tai",
    "iba.cuba-libre", "iba.french-75", "iba.kir", "iba.missionarys-downfall",
    "iba.pisco-sour", "iba.pina-colada", "iba.iba-tiki", "iba.irish-coffee",
    "iba.mint-julep", "iba.moscow-mule", "iba.espresso-martini", "iba.bloody-mary",
    "iba.aviation", "iba.grasshopper", "iba.caipirinha", "iba.manhattan",
  ]

  /// No IBA recipe uses a clay cup, so one is borrowed.
  static var recipes: [Recipe] {
    var clay = Fixtures.recipe("iba.canchanchara")
    clay.glass = .clayCup
    return ids.map { Fixtures.recipe($0) } + [clay]
  }

  private let recipes = Self.recipes

  var body: some View {
    ScrollView {
      LazyVGrid(
        columns: [GridItem](repeating: GridItem(.flexible(), spacing: 2), count: 4), spacing: 2
      ) {
        ForEach(recipes, id: \.id) { recipe in
          ZStack(alignment: .bottomLeading) {
            ProceduralDrinkView(drink: ProceduralDrink(recipe: recipe))
              .aspectRatio(3 / 4, contentMode: .fit)
            VStack(alignment: .leading, spacing: 0) {
              Text(recipe.name).font(.system(size: 9, weight: .semibold))
              Text(recipe.glass.rawValue).font(.system(size: 8)).foregroundStyle(
                Theme.Colors.accent.color)
            }
            .foregroundStyle(Theme.Colors.textPrimary.color)
            .lineLimit(1)
            .padding(4)
          }
        }
      }
    }
    .background(Color.black)
  }
}

/// Every glass × ice kind, and every garnish, drawn from hand-made `ProceduralDrink`s in 1:1
/// cells (the Browse card crop). Routes `procedural-gallery/stemware`, `…/tumblers`,
/// `…/garnishes`.
struct ProceduralGallery: View {
  enum Page: String { case stemware, tumblers, garnishes }

  let page: Page

  struct Cell: Identifiable {
    let id: Int
    let label: String
    let drink: ProceduralDrink
  }

  static let ices: [(String, ProceduralDrink.IceKind)] = [
    ("neat", .none), ("cubes", .cubes), ("rock", .bigCube), ("crushed", .crushed),
  ]

  static func cells(_ page: Page) -> [Cell] {
    let amber = RGBA(hex: 0xC07A2C, alpha: 0.8)
    let red = RGBA(hex: 0xB8202A, alpha: 0.9)
    let pale = RGBA(hex: 0xE8E0A8, alpha: 0.45)
    let lime = RGBA(hex: 0x8CC63E)
    let lemon = RGBA(hex: 0xF5D63A)
    let orange = RGBA(hex: 0xF28A1E)
    var cells: [Cell] = []
    func add(_ label: String, _ drink: ProceduralDrink) {
      cells.append(Cell(id: cells.count, label: label, drink: drink))
    }
    switch page {
    case .stemware, .tumblers:
      let glasses: [(String, RecipeKit.Glass, Bool)] =
        page == .stemware
        ? [
          ("coupe", .cocktail, false), ("martini", .cocktail, true), ("flute", .flute, false),
          ("wine", .wine, false), ("copo", .copo, false), ("goblet", .goblet, false),
          ("hurricane", .hurricane, false), ("irish", .irishCoffee, false),
        ]
        : [
          ("rocks", .rocks, false), ("double", .doubleRocks, false),
          ("highball", .highball, false), ("tiki", .tiki, false), ("julep", .julepCup, false),
          ("copper", .copperMug, false), ("clay", .clayCup, false),
        ]
      for (row, (name, glass, v)) in glasses.enumerated() {
        for (col, (ice, kind)) in ices.enumerated() {
          let liquid = [amber, red, pale, RGBA(hex: 0xF2A040, alpha: 0.85)][(row + col) % 4]
          add(
            "\(name) · \(ice)",
            ProceduralDrink(
              glass: glass, ice: kind, liquid: liquid, vShaped: v,
              sparkling: glass == .highball || glass == .flute, seed: UInt64(row * 4 + col + 1)))
        }
      }
    case .garnishes:
      let garnishes:
        [(String, RecipeKit.Glass, ProceduralDrink.IceKind, [ProceduralDrink.Garnish])] = [
          ("lime wheel", .highball, .cubes, [.wheel(lime)]),
          ("orange wheel", .rocks, .bigCube, [.wheel(orange)]),
          ("lemon wheel", .cocktail, .none, [.wheel(lemon)]),
          ("lime wedge", .doubleRocks, .crushed, [.wedge(lime)]),
          ("lemon wedge", .highball, .cubes, [.wedge(lemon)]),
          ("orange twist", .rocks, .bigCube, [.twist(orange)]),
          ("lemon twist", .cocktail, .none, [.twist(lemon)]),
          ("cherry", .cocktail, .none, [.cherry]),
          ("cherry pick", .rocks, .cubes, [.cherry]),
          ("olives", .cocktail, .none, [.olive]),
          ("raspberries", .rocks, .crushed, [.berries(RGBA(hex: 0xC01830))]),
          ("blackberries", .rocks, .crushed, [.berries(RGBA(hex: 0x2A0A22))]),
          ("grapes", .cocktail, .none, [.grapes]),
          ("mint", .julepCup, .crushed, [.mint]),
          ("mint + lime", .highball, .cubes, [.mint, .wedge(lime)]),
          ("pineapple", .hurricane, .crushed, [.pineapple, .cherry]),
          ("chili", .rocks, .cubes, [.chili]),
          ("celery", .highball, .cubes, [.celery, .wedge(lemon)]),
          ("cucumber", .highball, .cubes, [.cucumber]),
          ("passion fruit", .cocktail, .none, [.passionFruit]),
          ("coffee beans", .cocktail, .none, [.coffeeBeans]),
          ("nutmeg", .goblet, .none, [.nutmeg]),
          ("salt rim", .cocktail, .none, [.wheel(lime)]),
          ("tiki", .tiki, .crushed, [.mint, .pineapple]),
        ]
      for (i, (name, glass, ice, garnish)) in garnishes.enumerated() {
        let foam: RGBA? =
          switch name {
          case "coffee beans": RGBA(hex: 0xC8A070)
          case "nutmeg": RGBA(hex: 0xF2E8D6)
          default: nil
          }
        let liquid =
          name == "coffee beans" ? RGBA(hex: 0x1E0E06, alpha: 0.95) : [amber, red, pale][i % 3]
        add(
          name,
          ProceduralDrink(
            glass: glass, ice: ice, liquid: liquid, foam: foam,
            vShaped: name == "olives", sparkling: glass == .highball, rim: name == "salt rim",
            garnishes: garnish, seed: UInt64(i + 1)))
      }
      add(
        "float",
        ProceduralDrink(glass: .rocks, ice: .bigCube, liquid: pale, float: RGBA(hex: 0x5A0A22)))
      add(
        "sunrise",
        ProceduralDrink(
          glass: .highball, ice: .cubes, liquid: RGBA(hex: 0xF5A030, alpha: 0.9),
          sink: RGBA(hex: 0xC0142C), garnishes: [.wheel(orange), .cherry]))
      add(
        "foam", ProceduralDrink(glass: .cocktail, liquid: pale, foam: RGBA(hex: 0xF4EEE2)))
      add(
        "sparkling",
        ProceduralDrink(
          glass: .flute, liquid: RGBA(hex: 0xEEDC9A, alpha: 0.5), sparkling: true,
          garnishes: [.twist(lemon)]))
    }
    return cells
  }

  var body: some View {
    LazyVGrid(
      columns: [GridItem](repeating: GridItem(.flexible(), spacing: 1), count: 4), spacing: 1
    ) {
      ForEach(Self.cells(page)) { cell in
        ProceduralDrinkView(drink: cell.drink)
          .aspectRatio(1, contentMode: .fit)
          .overlay(alignment: .bottomLeading) {
            Text(cell.label)
              .font(.system(size: 8, weight: .medium))
              .foregroundStyle(Theme.Colors.textPrimary.color.opacity(0.8))
              .lineLimit(1)
              .padding(3)
          }
      }
    }
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Color.black)
  }
}
