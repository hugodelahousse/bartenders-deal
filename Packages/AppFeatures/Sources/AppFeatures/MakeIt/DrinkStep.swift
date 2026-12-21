import CocktailPlates
import RecipeKit
import SwiftUI

/// Reconstruct the state at a given step, including a jump from the Live Activity.
/// The liquid being transferred and any later top-ups are separate pours.
struct DrinkStep {
  struct Pour {
    let name: String
    let color: PlateColor
    let mixture: PreparationLiquid
    let fill: Double
    var transfer = false
    var bottle: BarTool?
    var dashes = 0
    var bittersDash: Bool { dashes > 0 && bottle?.isBitters == true }
  }

  // Only catalog bottles are cached. A direct pour uses the same label as the shelf.
  @MainActor private static var bottles: [PlateArtStyle: [CatalogArtSpec: BarTool]] = [:]

  @MainActor private static func bottle(_ name: String, smallDose: Bool, style: PlateArtStyle)
    -> BarTool?
  {
    guard let item = IngredientArtworkIndex.shared.item(named: name) else { return nil }
    let spec = CatalogArtSpec(item: item)
    switch spec.subject {
    case .vessel(.bitters), .vessel(.vial), .vessel(.soda), .vessel(.beer), .vessel(.sparkling):
      break
    case .vessel where smallDose: break
    default: return nil
    }
    if let cached = bottles[style]?[spec] { return cached }
    let print = BarTool(bottle: spec, style: style)
    bottles[style, default: [:]][spec] = print
    return print
  }

  let isLast: Bool
  let shake: Bool
  let stir: Bool
  let muddle: Bool
  let pressedMint: Bool
  let blend: Bool
  let rim: Bool
  let sugarRim: Bool
  let foamBitters: Bool
  let finishedDots: Bool
  let spoonFoam: Bool
  let warm: Bool
  let empty: Bool
  let sidePour: PlateColor?
  let straws: Bool
  let usesShaker: Bool
  let loadShaker: Bool
  let addMixingIce: Bool
  let mixingChip: BarTool?
  let sealShaker: Bool
  let mixingGlass: Bool
  let transfer: Bool
  let garnish: Bool
  let ice: Bool
  let dropIce: Bool
  let dropCubes: Bool
  let iceAfterPour: Bool
  enum IceMound { case reserved, addingPebbles, addingCrushed, settled }
  let iceMound: IceMound?
  let initial: PreparationLiquid
  let startFill: Double
  var pours: [Pour] = []
  var endFill: Double { pours.last?.fill ?? startFill }

  @MainActor init(
    _ recipe: Recipe, index: Int, preparation: PreparationMethod? = nil,
    style: PlateArtStyle = .riso
  ) {
    let method = preparation ?? PreparationMethod(recipe)
    let steps = method.steps
    let action = steps[index]
    isLast = index == steps.count - 1
    shake = action.shake
    stir = action.stir
    muddle = action.muddle
    let dots = method.foamBitters
    foamBitters = dots == index
    finishedDots = dots.map { index > $0 } ?? false
    spoonFoam = action.spoonFoam
    blend = action.blend
    rim = action.rim
    sugarRim = action.sugarRim
    if let topUp = method.iceTopUp {
      if index < topUp {
        iceMound = .reserved
      } else if index > topUp {
        iceMound = .settled
      } else {
        iceMound = recipe.ice == .pebble ? .addingPebbles : .addingCrushed
      }
    } else {
      iceMound = nil
    }
    warm = action.warm
    empty = action.empty
    straws = action.straws
    let serving = method.serving
    transfer = index == serving
    let beforeServing = index < (serving ?? steps.count)
    let history = steps.prefix(index + 1)
    pressedMint = beforeServing && history.contains { $0.mint && $0.muddle }
    let vessel = history.last { ($0.mixingGlass || $0.shaker) && !$0.empty }
    let shaken = recipe.technique == .shake || steps.contains(where: \.shake)
    usesShaker = !action.transferToTin && (shaken || history.contains(where: \.shaker))
    mixingGlass =
      beforeServing && !rim && !action.transferToTin
      && (action.mixingGlass || vessel?.mixingGlass == true && !empty)

    // In tagged methods an untagged "pour off any water" must not consume a
    // later tagged "soda water". Plain user recipes still use name matching.
    let taggedMethod = !recipe.isUserRecipe && recipe.steps.contains { $0.contains("{") }
    var side = Set<Int>()
    for i in steps.indices where steps[i].onSide {
      let sentence = recipe.steps[i].split(whereSeparator: { ".;!".contains($0) }).first {
        PreparationInstruction(String($0)).onSide
      }
      if let sentence {
        side.formUnion(StepIngredients.indices(in: String(sentence), of: recipe))
      } else if let hint = steps[i].hint {
        side.formUnion(hint.ingredients.filter { recipe.ingredients.indices.contains($0) })
      }
    }
    sidePour =
      action.onSide
      ? side.sorted().first.map { PreparationLiquid([recipe.ingredients[$0]]).color } : nil
    // A short handwritten method can start with just “shake with ice”.
    // Reserve later named ingredients for their own steps (especially top-ups).
    // A garnish like “lime wheel” should not reserve the measured lime juice.
    func ingredients(at i: Int) -> [Int] {
      let instruction = steps[i]
      if i == dots || instruction.warmRinse || instruction.rim { return [] }
      let tagged = recipe.stepSegments(recipe.steps[i]).compactMap { segment -> Int? in
        if case .ingredient(let id, _) = segment { return id }
        return nil
      }
      if taggedMethod || (!tagged.isEmpty && !instruction.collective) { return tagged }
      let named = StepIngredients.indices(in: recipe.steps[i], of: recipe)
      guard let hint = instruction.hint, !instruction.collective else { return named }
      return named
        + hint.ingredients.filter { recipe.ingredients.indices.contains($0) && !named.contains($0) }
    }

    var added: [RecipeIngredient] = []
    var current: [RecipeIngredient] = []
    var seen = Set<Int>()
    var decorate = false
    var finishingBitters: RecipeIngredient?
    for i in 0...index {
      var ids = ingredients(at: i)
      let instruction = steps[i]
      let mixing =
        instruction.shake || instruction.blend || (instruction.stir && recipe.technique == .stir)
      if recipe.isUserRecipe, !instruction.collective, ids.isEmpty, mixing, seen.isEmpty,
        !instruction.warm && !instruction.empty && !instruction.rim && i != dots
      {
        let later = steps.indices.dropFirst(i + 1).filter {
          !steps[$0].garnish && !steps[$0].collective
        }
        let reserved = Set(later.flatMap { ingredients(at: $0) })
        ids = recipe.ingredients.indices.filter {
          !reserved.contains($0) && !recipe.ingredients[$0].isGarnish
            && recipe.ingredients[$0].amount != nil
            && !(instruction.shake && StepIngredients.isCarbonated(recipe.ingredients[$0]))
        }
      }
      if i == index {
        decorate =
          !spoonFoam && (action.garnish || ids.contains { recipe.ingredients[$0].isGarnish })
      }
      if i == index,
        let bitters = ids.map({ recipe.ingredients[$0] }).first(where: {
          $0.isGarnish && $0.name.lowercased().contains("bitters")
        })
      {
        finishingBitters = bitters
        decorate = false
      }
      for id in ids where !recipe.ingredients[id].isGarnish && !side.contains(id) {
        var ingredient = recipe.ingredients[id]
        // A splash from a later top-up only spends part of the mixer.
        if case .approximate(.topUp, _) = ingredient.amount, steps[i].splash,
          steps.indices.dropFirst(i + 1).contains(where: { ingredients(at: $0).contains(id) })
        {
          ingredient.amount = .ml(10)
        } else {
          guard seen.insert(id).inserted else { continue }
          if case .approximate(.topUp, _) = ingredient.amount,
            added.contains(where: { $0.name == ingredient.name })
          {
            ingredient.amount = .ml(max(1, PreparationLiquid([ingredient]).volume - 10))
          }
        }
        if i == index { current.append(ingredient) } else { added.append(ingredient) }
      }
    }
    garnish = decorate
    let inGlass = recipe.ingredients.enumerated().compactMap {
      side.contains($0.offset) ? nil : $0.element
    }
    let total = max(1, PreparationLiquid(inGlass).volume)
    func fill(_ mix: PreparationLiquid) -> Double { min(1, mix.volume / total) }

    // Pressed fruit contributes liquid without a jigger. The glass stays empty
    // during rim preparation, even if the salt or lime is tagged.
    if muddle { added += current; current = [] }
    let previous = PreparationLiquid(added)
    initial = transfer ? PreparationLiquid([]) : previous
    startFill = rim || empty ? 0 : fill(initial)
    if transfer || action.transferToTin {
      pours.append(
        Pour(
          name: recipe.name, color: previous.color, mixture: previous,
          fill: fill(previous), transfer: true))
    }
    for ingredient in current {
      added.append(ingredient)
      let part = PreparationLiquid([ingredient])
      guard part.volume > 0 else { continue }
      let mix = PreparationLiquid(added)
      let dashes: Int
      switch ingredient.amount {
      case .measured(let measure) where measure.unit == .drop || measure.unit == .dash:
        dashes = Int(min(8, max(1, measure.value.rounded())))
      case .approximate(_, let unit) where unit == .drop || unit == .dash: dashes = 3
      default: dashes = 0
      }
      pours.append(
        Pour(
          name: ingredient.name, color: part.color, mixture: mix,
          fill: fill(mix),
          bottle: Self.bottle(ingredient.name, smallDose: dashes > 0, style: style),
          dashes: dashes))
    }
    if var bitters = finishingBitters, !foamBitters {
      bitters.isGarnish = false
      bitters.amount = .ml(1)
      let mix = PreparationLiquid(added)
      pours.append(
        Pour(
          name: bitters.name, color: PreparationLiquid([bitters]).color, mixture: mix,
          fill: fill(mix), bottle: Self.bottle(bitters.name, smallDose: true, style: style),
          dashes: 3))
    }
    let implicitTin =
      action.hint?.actions.contains(.loadGlass) != true && recipe.isUserRecipe && shaken
      && !action.garnish
      && !action.warm && !action.empty && !action.serve && !action.blend
      && (vessel?.shaker == true || steps[index...].contains(where: \.shake))
    loadShaker =
      action.transferToTin
      || beforeServing && !rim && usesShaker && !mixingGlass
        && (action.shaker || shake || muddle || implicitTin)
        && (!pours.isEmpty || muddle || stir || action.ice)
    addMixingIce = loadShaker && action.ice && !action.transferToTin
    let lastIce = history.last { !$0.empty && $0.ice }
    if lastIce?.pebble == true {
      mixingChip = style.tools.pebble
    } else if lastIce?.crushed == true {
      mixingChip = style.tools.shard
    } else {
      mixingChip = nil
    }
    sealShaker =
      shake
      || (loadShaker && steps.indices.contains(index + 1)
        && steps[index + 1].shake && !steps[index + 1].ice)
    let lastEmpty = history.lastIndex(where: \.empty)
    let iceStep = steps.indices.first { i in i > (lastEmpty ?? -1) && steps[i].ice }
    ice =
      !empty && !loadShaker && (mixingGlass || recipe.ice != .none)
      && (iceStep.map { $0 <= index } ?? isLast)
    let alreadyIced = steps[..<index].lastIndex(where: { $0.rim && $0.ice })
    dropIce = ice && (index == iceStep || (transfer && (alreadyIced ?? -1) <= (lastEmpty ?? -1)))
    dropCubes =
      dropIce
      && (mixingGlass
        ? mixingChip == nil : RecipePlates.spec(recipe).hasLooseCubes)
    iceAfterPour = dropIce && !pours.isEmpty && action.iceAfterPour
  }

  // Each measure arrives upright and leaves empty before the next one enters.
  var pourDuration: Double { min(1.38, max(0.90, 7.2 / Double(max(1, pours.count)))) }
  static let cubeDuration = 1.35
  var pourStart: Double { dropCubes && !iceAfterPour ? iceStart + Self.cubeDuration : 0 }
  private var pouringTime: Double { Double(pours.count) * pourDuration }
  var pourEnd: Double { pourStart + pouringTime }
  var toppingIce: Bool { iceMound == .addingPebbles || iceMound == .addingCrushed }
  static let rimDuration = 3.6
  var iceStart: Double {
    rim ? Self.rimDuration : iceAfterPour ? pouringTime : 0
  }
  var hasAction: Bool {
    !pours.isEmpty || dropIce || shake || stir || muddle || loadShaker || blend || garnish || rim
      || warm || empty || straws || sidePour != nil || foamBitters || spoonFoam || toppingIce
  }
  var toolStart: Double {
    if addMixingIce { return pourEnd + 1.05 }
    if iceAfterPour { return pourEnd + (dropCubes ? Self.cubeDuration : 0.75) }
    return pourEnd
  }
  var shakeStart: Double { loadShaker ? toolStart + 0.65 : 0 }
  var duration: Double {
    if foamBitters { return 3.2 }
    if rim {
      return Self.rimDuration + (dropCubes ? Self.cubeDuration + 0.2 : dropIce ? 1.1 : 0.32)
    }
    if toppingIce { return 2.25 }
    if shake { return shakeStart + 3 }
    if stir || muddle || blend { return toolStart + 3 }
    if loadShaker { return sealShaker ? shakeStart + 0.15 : toolStart + 0.32 }
    if garnish || straws { return pourEnd + 1.6 }
    return max(1.6, toolStart + 0.42)
  }
}
