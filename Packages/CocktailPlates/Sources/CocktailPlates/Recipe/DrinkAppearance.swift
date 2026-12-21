import Foundation
import RecipeKit

/// Derive the drink’s appearance from what is in the serving glass. No catalogue IDs or
/// drink titles: the same measurements and method should work in a new recipe.
struct DrinkAppearance: Codable, Hashable, Sendable {
  var color: PlateColor
  var risoColor: PlateColor?
  var opacity: Double
  var layer: PlateSpec.Layer?
  var gradient: [PlateSpec.Stop]?
  var opaqueFloat = false
  /// Only the serving glasses that the shared plate spec folds into other shapes.
  enum Vessel: String, Codable, Sendable { case hurricane, irishCoffee }
  let vessel: Vessel?
  let packedIce: Bool
  let halfRim: Bool?
  let extraIce: Ice?
  let crema: Bool
  let straw: Bool
  let muddled: Bool

  init(_ recipe: Recipe, spec: PlateSpec, preparation: PreparationMethod) {
    switch recipe.glass {
    case .hurricane: vessel = .hurricane
    case .irishCoffee: vessel = .irishCoffee
    default: vessel = nil
    }
    // Keep the heaped, cracked ice when a julep is illustrated in a rocks glass.
    packedIce = recipe.glass == .julepCup && recipe.ice == .cracked
    halfRim = spec.salt && preparation.steps.contains(where: \.halfRim) ? true : nil
    extraIce = preparation.iceTopUp == nil ? nil : recipe.ice
    straw = preparation.steps.contains(where: \.straws)
    muddled =
      recipe.technique == .muddle
      || (recipe.technique == .build && preparation.steps.contains(where: \.muddle))
    let parts = recipe.ingredients.enumerated().compactMap { Part($0.offset, $0.element) }
    let placement = Placement(recipe, parts)
    let base = parts.filter {
      !placement.top.contains($0.index) && !placement.bottom.contains($0.index)
    }
    let mix = Blend(base, shaken: recipe.technique == .shake)
    crema = spec.foam && mix.has(.espresso)
    color = mix.color
    // The spot inks need more chroma than the engraving, especially for small
    // amounts of violet or cassis. Bruised herbs release pigment without volume.
    var print = mix.risoColor
    let herbs = recipe.mixIngredients.map { $0.name.lowercased() }
    if recipe.technique == .shake && herbs.contains(where: { $0.contains("basil") }) {
      print = print.mix(PlateColor("#408329"), 0.82)
    } else if recipe.technique == .blend && herbs.contains(where: { $0.contains("mint") }) {
      print = print.mix(PlateColor("#589037"), 0.58)
    }
    if print != color { risoColor = print }
    opacity = mix.opacity
    if crema {
      // Espresso swallows the colour of clear spirits. The crema is drawn separately.
      color = PlateColor("#34170f")
      opacity = 1
    } else if mix.has(.whiskey) {
      let citrus = mix.share(.citrus)
      if citrus > 0 && recipe.technique == .shake && mix.share(.whiskey) > 0.22 && !mix.has(.orange)
      {
        // Lemon oils and aeration lighten a shaken whiskey drink. Let darker
        // modifiers retain their tint and keep any wine float above the base.
        let haze = clamp(citrus * 3.5, 0, 1)
        let gold = color.mix(PlateColor("#ffbf36"), haze * 0.92)
        opacity = max(opacity, 0.28 + 0.65 * haze)
        gradient = [
          .init(0, gold.mix(PlateColor("#c8700e"), 0.38)),
          .init(0.44, gold),
          .init(1, gold.mix(PlateColor("#fff3cf"), spec.foam ? 0.76 : 0.5)),
        ]
      } else if mix.has(.vermouth) || mix.has(.amaro) {
        // Red wine and amaro transmit the most light along the shallow upper edge.
        gradient = [
          .init(0, color.mix(PlateColor("#5c0717"), 0.36)),
          .init(0.57, color),
          .init(1, color.mix(PlateColor("#ff8c1d"), mix.has(.amaro) ? 0.23 : 0.62)),
        ]
      }
    }

    // Pressed mint and citrus leave suspended pulp among the ice. Keep more
    // colour at the heel, with a paler wash where the drink is topped up.
    if muddled, spec.ice != .none, mix.share(.citrus) > 0, opacity < 0.6,
      color.r > 180, color.g > 180, gradient == nil,
      recipe.ingredients.contains(where: { !$0.isGarnish && $0.name.lowercased().contains("mint") })
    {
      let haze = min(1, mix.share(.citrus) * 7)
      opacity = max(opacity, haze * 0.5)
      gradient = [
        .init(0, color.mix(PlateColor("#93ab57"), 0.74 * haze)),
        .init(0.48, color.mix(PlateColor("#c6d38f"), 0.73 * haze)),
        .init(1, color.mix(PlateColor("#eaf0e0"), 0.84 * haze)),
      ]
    }

    // Light scatters through the packed ice near the lip of the tumbler.
    if packedIce && gradient == nil && opacity < 0.9 {
      let frost = PlateColor("#f3f1df")
      gradient = [
        .init(0, color), .init(0.48, color.mix(frost, 0.16)), .init(1, color.mix(frost, 0.83)),
      ]
    }
    if !placement.bottom.isEmpty {
      let settled = Blend(parts.filter { placement.bottom.contains($0.index) })
      gradient = [
        .init(0, settled.color), .init(0.3, settled.color.mix(color, 0.5)),
        .init(0.6, color), .init(1, color),
      ]
    }
    guard !placement.top.isEmpty else { return }
    let upper = Blend(parts.filter { placement.top.contains($0.index) })
    guard upper.volume > 0 else { return }
    let share = upper.volume / max(1, mix.volume + upper.volume)
    if placement.soft {
      // A light stir disperses the float without making the glass uniform.
      gradient = [
        .init(0, color.mix(upper.color, share * 0.5)),
        .init(0.48, color.mix(upper.color, share * 0.9)),
        .init(0.8, color.mix(upper.color, min(1, share * 2))),
        .init(1, color.mix(upper.color, min(1, share * 3))),
      ]
      opacity = max(opacity, upper.opacity)
    } else if share < 0.16
      && (upper.color == color
        || (mix.has(.orange) && upper.color.g > upper.color.b && upper.color.r > 175))
    {
      // A small addition of pale liqueur disappears in opaque orange juice.
      color = color.mix(upper.color, share)
    } else {
      layer = .init(at: clamp(1 - share, 0.18, 0.96), color: upper.color)
      opaqueFloat = upper.opacity >= 0.9
    }
  }
}

private enum Kind {
  case whiskey, vermouth, amaro, citrus, orange, espresso, other

  init(_ name: String) {
    if name.contains("liqueur") {
      self = .other
    } else if name.contains("orange juice") || name == "oj" {
      self = .orange
    } else if name.contains("espresso") && !name.contains("bean") {
      self = .espresso
    } else if Pattern(#"\b(whiske?y|bourbon|scotch|rye|islay)\b"#).test(name) {
      self = .whiskey
    } else if Pattern(#"(sweet|red|rosso) vermouth|vermouth,? (rosso|sweet|red)"#).test(name) {
      self = .vermouth
    } else if Pattern(#"\b(averna|amaro)\b"#).test(name) {
      self = .amaro
    } else if Pattern(#"\b(lemon|lime|grapefruit)( juice| wedges?| slices?|s?$)"#).test(name) {
      self = .citrus
    } else {
      self = .other
    }
  }
}

/// Count units are converted only for ingredients that contribute liquid.
/// A lemon wedge pressed in the shaker is different from one clipped to the rim.
private struct Part {
  let index: Int
  let name: String
  let kind: Kind
  let ml: Double
  init?(_ index: Int, _ item: RecipeIngredient) {
    guard !item.isGarnish else { return nil }
    self.index = index
    name = item.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.contains("coffee bean") && !name.contains("espresso bean") else { return nil }
    kind = Kind(name)
    switch item.amount {
    case .measured(let m) where kind == .citrus && [.wedge, .slice, .piece].contains(m.unit):
      ml = m.value * (m.unit == .piece && !name.contains("wedge") ? 25 : 7.5)
    case .measured(let m) where m.unit == .piece && kind == .espresso:
      ml = m.value * 30
    case .measured(let m)
    where m.unit == .piece
      && (name.contains("pineapple") || name.contains("egg") || name.contains("strawberr")):
      ml = m.value * 20
    case .measured(let m) where [.leaf, .sprig, .slice, .wedge, .piece].contains(m.unit):
      return nil
    case nil where kind == .orange || kind == .espresso || kind == .whiskey:
      ml = 30
    case nil where kind == .vermouth || kind == .amaro || kind == .citrus:
      ml = 15
    default:
      ml = PlateSpec.millilitres(name, item.amount)
    }
    guard ml.isFinite, ml > 0 else { return nil }
  }
}

private struct Blend {
  let color: PlateColor
  let risoColor: PlateColor
  let opacity: Double
  let volume: Double
  let parts: [Part]

  func has(_ kind: Kind) -> Bool { parts.contains { $0.kind == kind } }
  func share(_ kind: Kind) -> Double {
    parts.filter { $0.kind == kind }.reduce(0) { $0 + $1.ml } / max(volume, 1)
  }

  init(_ parts: [Part], shaken: Bool = false) {
    self.parts = parts
    var rgb = SIMD3<Double>.zero, pigment = 0.0, cloud = 0.0, total = 0.0
    var printRGB = SIMD3<Double>.zero, printWeight = 0.0
    for p in parts {
      total += p.ml
      guard let row = ingredientColours.first(where: { $0.0.test(p.name) }) else { continue }
      var ink = row.1 ?? PlateColor("#f1eee4")
      var strength = row.2, density = row.3
      // Tint strength is independent of opacity. A clear amber spirit contributes
      // considerably less colour per ml than a red fortified wine or bitter.
      switch p.kind {
      case .whiskey: ink = PlateColor("#f29424"); strength = 0.24
      case .vermouth: ink = PlateColor("#b40e17"); strength = 1.32
      case .amaro: ink = PlateColor("#610e16"); strength = 1.4
      case .orange: ink = PlateColor("#f39a1e"); strength = 1; density = 1
      case .citrus where !p.name.contains("grapefruit"):
        ink = p.name.contains("lime") ? PlateColor("#dfe8b0") : PlateColor("#f3edc0")
        strength = 0.3
        density = 0.35
      default: break
      }
      let weight = strength * p.ml
      rgb += ink.vector * weight
      pigment += weight
      cloud += density * p.ml

      // The same ink is used for the stream, the partial mixture and the final print.
      switch p.name {
      case let n where n.contains("white rum"): ink = PlateColor("#f1eee4"); strength = 0.12
      case let n where n.contains("violette"): ink = PlateColor("#7153ae"); strength = 2.9
      case let n where n.contains("cassis"): ink = PlateColor("#890936"); strength = 5.8
      case "olive brine": ink = PlateColor("#c3bd73"); strength = 0.24
      case "vanilla extract", "worcestershire sauce": ink = PlateColor("#522310"); strength = 1
      case "hot sauce", "tabasco": ink = PlateColor("#b42d14"); strength = 1
      case "orange bitters": ink = PlateColor("#d78832"); strength = 1.4
      default: break
      }
      printRGB += ink.vector * (strength * p.ml)
      printWeight += strength * p.ml
    }
    volume = total
    color = pigment > 0 ? PlateColor(rounding: rgb / pigment) : PlateColor("#f1eee4")
    risoColor = printWeight > 0 ? PlateColor(rounding: printRGB / printWeight) : color
    let cloudy =
      shaken
      && parts.contains {
        $0.kind == .citrus || Pattern("juice|purée|cream|egg|pineapple").test($0.name)
      }
    opacity =
      parts.contains { $0.kind == .orange }
      ? 1
      : min(1, 1.5 * cloud / max(total, 1) + (cloudy ? 0.12 : 0))
  }
}

/// Interpret only the ingredients targeted by a placement instruction. Resolve
/// structured references first and use names for plain steps from the editor.
private struct Placement {
  var top = Set<Int>(), bottom = Set<Int>()
  var soft = false

  init(_ recipe: Recipe, _ parts: [Part]) {
    let float = Pattern(#"\b(float(?:s|ed)?|layer|on top)\b"#)
    let sink = Pattern(#"\b(sinks?|settle|to the bottom|drizzle)\b"#)
    let mix = Pattern(#"\b(stir|shake|blend|mix|swizzle)\b"#)
    let gentle = Pattern(#"\b(light stir|stir (lightly|gently)|gently stir|swirl)\b"#)
    let negative = Pattern(#"\b(do not|don['’]t|without|never|no) (stir|mix|stirring|mixing)\b"#)
    // Preserve the order of "stir the base, then float the wine" even if
    // the author put both actions in one step.
    let separator = Pattern(
      #"(?:[,;.]|\b(?:then|and)\b)\s*(?=(?:then\s+)?(?:float|layer|pour|drizzle|shake|stir|mix|blend|gently stir)\b)"#
    )
    for raw in recipe.steps {
      let step = raw.lowercased()
      guard !top.isEmpty || !bottom.isEmpty || float.test(step) || sink.test(step) else { continue }
      let actions = separator.re.stringByReplacingMatches(
        in: step, range: NSRange(step.startIndex..., in: step), withTemplate: "\n")
      for text in actions.components(separatedBy: "\n") {
        if float.test(text) || sink.test(text) {
          let tagged = recipe.stepSegments(text).compactMap { segment -> Int? in
            if case .ingredient(let index, _) = segment { return index }
            return nil
          }
          let targets = parts.filter { p in
            if !tagged.isEmpty { return tagged.contains(p.index) }
            let short = p.name.replacingOccurrences(of: "fresh ", with: "")
            guard !short.isEmpty else { return false }
            let name = NSRegularExpression.escapedPattern(for: short)
            return text.range(of: #"\b"# + name + #"\b"#, options: .regularExpression) != nil
          }.map(\.index)
          if float.test(text) {
            top.formUnion(targets)
            bottom.subtract(targets)
          } else {
            bottom.formUnion(targets)
            top.subtract(targets)
          }
        }
        guard !top.isEmpty || !bottom.isEmpty, !negative.test(text) else { continue }
        if gentle.test(text) {
          soft = true
        } else if mix.test(text) {
          top.removeAll()
          bottom.removeAll()
          soft = false
        }
      }
    }
  }
}

/// A partial pour uses the serving print's pigments and volume rules, before the
/// finished plate adds its foam, floats and gradients. No second palette for animation.
public struct PreparationLiquid: Sendable {
  public let color: PlateColor
  public let opacity: Double
  public let volume: Double

  public init(_ ingredients: [RecipeIngredient]) {
    let parts = ingredients.enumerated().compactMap { Part($0.offset, $0.element) }
    let blend = Blend(parts)
    color = blend.risoColor
    opacity = blend.opacity
    volume = blend.volume
  }
}
