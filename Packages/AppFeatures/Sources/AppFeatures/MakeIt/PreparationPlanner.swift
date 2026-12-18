import CocktailPlates
import CryptoKit
import FoundationModels
import RecipeKit
import SwiftUI

extension EnvironmentValues {
  /// Installed only by LiveHome. Routes and previews use the deterministic reader.
  @Entry var preparationPlanner: PreparationPlanner? = nil
}

struct MakeItPlan: Sendable {
  let method: PreparationMethod
  let plate: PlateSpec

  init(_ recipe: Recipe, hints: [Int: PreparationHint]) {
    method = PreparationMethod(recipe, hints: hints)
    plate = PlateSpec(recipe: recipe, preparation: method)
  }
}

@MainActor
final class PreparationPlanner {
  typealias Reader = @Sendable (PreparationQuestion) async throws -> String?
  typealias Hints = [Int: PreparationHint]

  static let live = PreparationPlanner(
    directory: URL.cachesDirectory.appending(path: "Preparation-v1"),
    available: {
      SystemLanguageModel.default.isAvailable && SystemLanguageModel.default.supportsLocale()
    },
    read: { try await $0.read() })

  private let directory: URL?
  private let available: () -> Bool
  private let read: Reader
  private var pending: [Recipe: Task<MakeItPlan?, Never>] = [:]
  private var recent: [Recipe: MakeItPlan] = [:]

  init(directory: URL? = nil, available: @escaping () -> Bool = { true }, read: @escaping Reader) {
    self.directory = directory
    self.available = available
    self.read = read
  }

  /// Opening detail and immediately tapping Make It share one request. Cache
  /// only validated action codes and indices, keyed by the exact recipe content.
  func plan(for recipe: Recipe) async -> MakeItPlan? {
    guard recipe.isUserRecipe, !recipe.steps.isEmpty else { return nil }
    if let hit = recent[recipe] { return hit }
    if let task = pending[recipe] { return await task.value }
    let task = Task<MakeItPlan?, Never>(priority: .utility) {
      let url = self.cacheURL(recipe)
      if let url, let data = try? Data(contentsOf: url),
        let hints = try? JSONDecoder().decode(Hints.self, from: data)
      {
        return MakeItPlan(recipe, hints: hints)
      }
      guard self.available(), let hints = try? await Self.resolve(recipe, read: self.read),
        !hints.isEmpty
      else { return nil }
      if let url, let data = try? JSONEncoder().encode(hints) {
        try? FileManager.default.createDirectory(
          at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
      }
      return MakeItPlan(recipe, hints: hints)
    }
    pending[recipe] = task
    defer { pending[recipe] = nil }
    let result = await task.value
    if recent.count >= 32 { recent.removeAll() }
    recent[recipe] = result
    return result
  }

  private func cacheURL(_ recipe: Recipe) -> URL? {
    guard let directory else { return nil }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    guard let data = try? encoder.encode(recipe) else { return nil }
    let key = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    return directory.appending(path: key)
  }

  // Natural descriptions are easier to classify than Swift case names. A
  // method with explicit actions and named pours needs no model generation.
  private static let labels: [(PreparationCue, String)] = [
    (.loadShaker, "add ingredients to the shaker"), (.loadGlass, "add ingredients to the glass"),
    (.shake, "shake the closed tins"), (.stir, "stir with a spoon"),
    (.muddle, "muddle"), (.blend, "blend"), (.addIce, "add ice"),
    (.serve, "strain or pour the prepared drink into a serving glass"),
    (.foamDots, "dot bitters onto foam"), (.garnish, "garnish the drink"),
    (.topUpIce, "make an extra mound of ice"), (.spoonFoam, "spoon on foam"),
    (.empty, "empty the glass"), (.warm, "warm the glass"),
    (.saltRim, "coat the rim with salt"), (.sugarRim, "coat the rim with sugar"),
    (.transferToShaker, "transfer a prepared mixture into a shaker"),
  ]

  static func resolve(_ recipe: Recipe, read: Reader) async throws -> Hints {
    let lines = recipe.plainTextSteps
    guard recipe.isUserRecipe, (1...32).contains(lines.count),
      lines.allSatisfy({ $0.count <= 500 })
    else { return [:] }
    let baseline = PreparationMethod(recipe)
    let steps = baseline.steps
    let named = steps.indices.map { i -> [Int] in
      let step = steps[i]
      guard !step.rim, !step.warmRinse, (!step.garnish || step.onSide), !step.empty, !step.spoonFoam
      else { return [] }
      return StepIngredients.indices(in: recipe.steps[i], of: recipe)
    }
    var actions = [Int: PreparationCue]()
    var referenced = [Int: [Int]]()
    let negative = #/\b(?:not|don['’]t|never|without|avoid|skip|omit|no)\b/#
    let permitted = lines.map { $0.lowercased().firstMatch(of: negative) == nil }
    let hasBitters = recipe.ingredients.contains {
      $0.name.localizedCaseInsensitiveContains("bitters")
    }
    let hasFoam = recipe.ingredients.contains {
      $0.name.lowercased().contains(/egg white|foam|aquafaba/)
    }
    let firstMixer = named.firstIndex { ids in
      ids.contains { StepIngredients.isCarbonated(recipe.ingredients[$0]) }
    }
    var remaining = 10
    for (i, step) in steps.enumerated() where permitted[i] && remaining > 0 {
      guard !step.shake, !step.stir, !step.muddle, !step.blend, !step.rim, !step.warm,
        !step.empty, !step.transferToTin, !step.serve, !step.topUp, !step.garnish,
        !step.spoonFoam, !step.straws, !step.onSide, i != baseline.foamBitters,
        !step.collective,
        named[i].isEmpty
          || step.mint
            && named[i].allSatisfy({ recipe.ingredients[$0].name.lowercased().contains("mint") })
      else { continue }
      let line = lines[i]
      let repeatMix = line.lowercased().contains(/\b(again|repeat|once more)\b/)
      if step.ice && !repeatMix
        && !line.lowercased().contains(/\b(into|through|over|peak|finish)\b/)
      {
        continue
      }
      let context = repeatMix && i > 0 ? "Previous instruction: \"\(lines[i-1])\"\n" : ""
      let prompt =
        context + "Which action does this cocktail instruction describe?\nInstruction: \"\(line)\""
      remaining -= 1
      guard let answer = try await read(.init(prompt: prompt, choices: labels.map(\.1))),
        var cue = labels.first(where: { $0.1 == answer })?.0
      else { continue }
      if repeatMix, i > 0, cue == .addIce || cue == .shake || cue == .stir {
        if let last = actions[i - 1], last == .shake || last == .stir {
          cue = last
        } else if steps[i - 1].shake {
          cue = .shake
        } else if steps[i - 1].stir {
          cue = .stir
        }
      }
      let served = (baseline.serving ?? lines.count) <= i || actions.values.contains(.serve)
      if cue == .garnish, served, hasBitters, hasFoam,
        line.lowercased().contains(/bitters|angostura|amargo/)
      {
        cue = .foamDots
      }
      // An extra scoop on an existing bed uses the top-up animation.
      if cue == .addIce, step.ice, [.pebble, .crushed].contains(recipe.ice),
        steps[..<i].last(where: { $0.ice || $0.empty })?.empty == false
      {
        cue = .topUpIce
      }
      switch cue {
      case .transferToShaker where !step.shaker: continue
      case .serve where i == 0 || served: continue
      case .shake, .loadShaker, .transferToShaker:
        if served || i >= (firstMixer ?? lines.count) { continue }
      case .foamDots where !hasBitters || !(step.foam || (hasFoam && served)): continue
      case .topUpIce where ![.pebble, .crushed].contains(recipe.ice): continue
      case .garnish where recipe.garnishes.isEmpty: continue
      default: break
      }
      actions[i] = cue
    }

    // Ask about one missing ingredient at a time. Never move one that has
    // already been assigned, or offer a carbonated mixer to the shaker.
    let assigned = Set(named.joined())
    let serving = baseline.serving ?? actions.first { $0.value == .serve }?.key ?? lines.count
    let shakes =
      recipe.technique == .shake || steps.contains(where: \.shake)
      || actions.values.contains(.shake)
    for (id, ingredient) in recipe.ingredients.enumerated() where remaining > 0 {
      guard !assigned.contains(id), !ingredient.isGarnish, ingredient.amount != nil,
        !ingredient.name.isEmpty, ingredient.name.count <= 90
      else { continue }
      let fizzy = StepIngredients.isCarbonated(ingredient)
      let candidates = steps.indices.filter { i in
        let step = steps[i]
        guard permitted[i], !step.rim, !step.warm, !step.empty, !step.garnish, !step.onSide,
          !step.spoonFoam, !step.serve, !step.transferToTin, i != baseline.foamBitters,
          !step.collective, !recipe.steps[i].contains("{")
        else { return false }
        if fizzy
          && (step.shaker || step.shake || actions[i] == .shake || actions[i] == .loadShaker
            || (shakes && i < serving))
        {
          return false
        }
        if let cue = actions[i] { return cue == .loadGlass || cue == .loadShaker }
        return !named[i].isEmpty || step.shaker || step.blend || step.muddle
      }
      let choices = candidates.map { lines[$0] }
      guard !choices.isEmpty, Set(choices).count == choices.count, choices.joined().count < 1800
      else { continue }
      let kind =
        ingredient.name.lowercased().contains(/syrup|honey|sugar|agave/) ? " (a sweetener)" : ""
      let prompt =
        "Which instruction adds the ingredient \"\(ingredient.name)\"\(kind)? Match synonyms or descriptions of this ingredient.\n"
        + choices.enumerated().map { "\($0.offset + 1) \($0.element)" }.joined(separator: "\n")
      remaining -= 1
      if let answer = try await read(.init(prompt: prompt, choices: choices)),
        let offset = choices.firstIndex(of: answer)
      {
        referenced[candidates[offset], default: []].append(id)
      }
    }
    var hints = Hints()
    for i in Set(actions.keys).union(referenced.keys) {
      hints[i] = PreparationHint(
        actions: actions[i].map { [$0] } ?? [], ingredients: referenced[i] ?? [])
    }
    return hints
  }
}
