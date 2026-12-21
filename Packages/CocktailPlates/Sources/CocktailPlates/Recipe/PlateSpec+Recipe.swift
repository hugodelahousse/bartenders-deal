import Foundation
import RecipeKit
import Synchronization

// Recipe → drink spec (`specFromRecipe` in the JS): glass, ice, liquid colour and opacity, foam,
// layers and garnish, derived from a RecipeKit recipe.

/// A compiled regular expression, cached by source: recipes are mapped often (every list row
/// builds a spec), and compiling is the slow part.
struct Pattern: @unchecked Sendable {
  let re: NSRegularExpression
  private static let cache = Mutex<[String: NSRegularExpression]>([:])

  init(_ p: String, caseInsensitive: Bool = false) {
    let key = (caseInsensitive ? "i:" : ":") + p
    re = Self.cache.withLock { cache in
      if let re = cache[key] { return re }
      let re = try! NSRegularExpression(
        pattern: p, options: caseInsensitive ? [.caseInsensitive] : [])
      cache[key] = re
      return re
    }
  }
  func test(_ s: String) -> Bool {
    re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
  }
  func firstMatch(_ s: String) -> String? {
    re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)).map {
      String(s[Range($0.range, in: s)!])
    }
  }
}

private let clearColor = PlateColor("#f1eee4")

/// [pattern, colour, tint strength per ml, opacity]. First match wins, so specific names come
/// before generic ones. Clear spirits barely tint; Campari or grenadine dominate.
private let colourTable: [(String, String?, Double, Double)] = [
  ("tomato", "#b0261c", 1, 1), ("espresso|hot coffee", "#2a160d", 1.3, 0.95),
  ("coffee liqueur", "#2b140c", 1, 0.6),
  ("cola", "#3b1a10", 1, 0.75), ("irish cream", "#c9a27a", 0.9, 1),
  ("coconut|cream|egg yolk|milk", "#f1e9d6", 0.9, 1), ("butter", "#e8b84a", 0.5, 0.5),
  ("egg white", "#f5f0e2", 0.1, 0.2),
  ("green crème de menthe", "#2f9e57", 1, 0), ("white crème|vanilla vodka", "#f1eee4", 0.05, 0),
  ("crème de cacao", "#5a2f17", 0.8, 0), ("violette", "#8a7bb5", 0.7, 0),
  ("blue curaçao", "#1f8fd8", 3, 0), ("sour apple", "#8fd14a", 1.2, 0),
  ("limoncello", "#f2e04a", 1, 0.5), ("sloe gin", "#8a1838", 1.2, 0),
  ("strawberr", "#d8344a", 1.2, 0.6),
  ("campari", "#c0141f", 1, 0.05),
  ("aperol", "#f0561c", 1, 0.05), ("suze|yellow chartreuse|galliano", "#e9cf3c", 0.6, 0),
  ("green chartreuse", "#9cb33a", 0.7, 0),
  ("grenadine|raspberry|cassis|mûre|cherry (liqueur|brandy)", "#9c0f2a", 1.3, 0),
  ("cranberry", "#c41e3a", 1, 0.3),
  ("passion fruit", "#f2a42a", 0.8, 0.7), ("peach purée", "#f6d6ae", 0.8, 0.9),
  ("peach", "#e8b27a", 0.3, 0),
  ("orange juice", "#f39a1e", 1, 0.85), ("pineapple", "#f3d36b", 0.8, 0.8),
  ("grapefruit juice", "#f2a08a", 0.7, 0.6),
  ("grapefruit soda", "#f3c9b8", 0.3, 0.2),
  ("lemon juice|lemon wedge|lemon wheel", "#f3edc0", 0.3, 0.35),
  ("lime juice|^lime$", "#dfe8b0", 0.3, 0.35), ("cane juice", "#c9c48a", 0.5, 0.5),
  ("honey|agave", "#e0a940", 0.4, 0.2),
  ("demerara syrup", "#b0702a", 0.4, 0.1), ("orgeat|donn", "#f1ead8", 0.3, 0.5),
  ("marmalade", "#e8901e", 0.6, 0.5),
  ("ginger (beer|ale)", "#e7d6a0", 0.3, 0.3), ("lager", "#e9b83e", 0.6, 0.2),
  ("champagne|prosecco|sparkling|white wine", "#f0e2a6", 0.35, 0), ("peychaud", "#c01d2b", 2.5, 0),
  ("bitters", "#6b1a12", 2.5, 0),
  ("blackstrap|navy|black seal|dark rum|molasses", "#4a1d0c", 0.8, 0),
  ("port|palo cortado|red wine", "#6a1a18", 0.9, 0),
  ("sweet vermouth|averna|amaro|cynar|fernet|pimm", "#5f1a12", 0.9, 0),
  (
    "bénédictine|drambuie|frangelico|amaretto|grand marnier|apricot|orange curaçao|allspice",
    "#c27a2a", 0.6, 0
  ),
  ("fino|amontillado", "#d9b360", 0.4, 0),
  ("dry vermouth|lillet|elderflower|chamomile", "#efe6b8", 0.2, 0),
  ("absinthe|pernod", "#b9c97a", 0.5, 0.2),
  (
    "whisk|bourbon|rye|scotch|islay|cognac|brandy|calvados|aged|gold|amber|añejo|jamaican|demerara rum|profundo|smoky|agricole",
    "#b0621e", 0.55, 0
  ),
  (
    "mint|basil|pepper|jalapeño|salt|tabasco|hot sauce|worcestershire|sugar|ginger|vanilla extract|clove|cinnamon|star anise|olive brine",
    nil, 0, 0
  ),
  (".", "#f1eee4", 0.12, 0),
]

let ingredientColours = colourTable.map {
  (Pattern($0.0), $0.1.map { PlateColor($0) }, $0.2, $0.3)
}

/// An ingredient's colour in a drink, from the table above; nil for ones that don't colour it.
func ingredientColour(_ name: String) -> PlateColor? {
  let n = name.lowercased()
  return ingredientColours.first { $0.0.test(n) }?.1
}

private let sparklingPattern = Pattern(
  "soda|tonic|champagne|prosecco|sparkling|ginger beer|ginger ale|cola|lager")
/// Riso key inks that print well, picked by base spirit.
let risoInks = [
  "#3d5588", "#00838a", "#2a2826", "#0078bf", "#407060", "#a1395c", "#8a4b2a", "#d1502b",
].map(
  PlateColor.init(_:))

extension PlateSpec {
  /// A spec drawn from a recipe. `number` is the card's catalogue number ("012"); nil leaves it
  /// blank.
  public init(
    recipe r: Recipe, number: Int? = nil, preparation methodPlan: PreparationMethod? = nil
  ) {
    let preparation = methodPlan ?? PreparationMethod(r)
    let ings = r.ingredients
    let (fl, sk) = Self.layerHints(r.steps)
    let main = ings.enumerated().filter { !$0.element.isGarnish }
    let amt = main.map { e in
      (
        k: e.offset, n: e.element.name.lowercased(),
        ml: Self.millilitres(e.element.name.lowercased(), e.element.amount)
      )
    }
    func mixOf(_ f: ((k: Int, n: String, ml: Double)) -> Bool) -> (color: PlateColor, op: Double) {
      Self.blend(amt.filter(f).map { ($0.n, $0.ml) })
    }
    let base = mixOf { !fl.contains($0.k) && !sk.contains($0.k) }
    let names = amt.map(\.n).joined(separator: " ")
    let cloudy = r.technique == .shake && Pattern("juice|purée|cream|egg|pineapple").test(names)
    let opacity = min(1, base.op * 1.5 + (cloudy ? 0.12 : 0))
    let gar = Self.garnish(fromNames: ings.filter(\.isGarnish).map(\.name))
    let ice: PlateIce =
      switch r.ice {
      case .none: .none
      case .crushed, .pebble: .crushed
      case .cracked: .cubes
      case .cubes:
        (r.glass == .rocks || r.glass == .doubleRocks) && r.technique != .shake
          && !sparklingPattern.test(names)
          && !Pattern("juice").test(names) ? .block : .cubes
      }
    let ink: PlateColor =
      Pattern("tequila|mezcal").test(names)
      ? risoInks[1]
      : Pattern("vodka").test(names)
        ? risoInks[2]
        : Pattern("rum|cachaça").test(names)
          ? risoInks[3]
          : Pattern("whisk|bourbon|rye|scotch").test(names)
            ? risoInks[6]
            : Pattern("cognac|brandy|pisco|calvados").test(names)
              ? risoInks[5]
              : Pattern("prosecco|champagne|wine").test(names) ? risoInks[4] : risoInks[0]
    var garnish: [PlateGarnish] = [gar.rim, gar.pick].compactMap { $0 }
    for e in gar.extra where !garnish.contains(e) { garnish.append(e) }
    let method =
      switch r.technique {
      case .shake: "Shaken"
      case .stir: "Stirred"
      case .build: "Built"
      case .blend: "Blended"
      case .muddle: "Muddled"
      case .swizzle: "Swizzled"
      }
    let notes = main.prefix(3).map { e -> String in
      let n = e.element.name.replacingOccurrences(
        of: "^fresh ", with: "", options: [.regularExpression, .caseInsensitive])
      return n.prefix(1).uppercased() + n.dropFirst()
    }.joined(separator: " · ")
    self.init(
      number: number.map { String(format: "%03d", $0) } ?? "", name: r.name,
      glass: Self.glass(for: r),
      color: base.color, opacity: opacity, ice: ice, garnish: Array(garnish.prefix(3)),
      sparkling: sparklingPattern.test(names),
      salt: gar.salt || preparation.steps.contains(where: \.rim), method: method, notes: notes,
      ink: ink)
    if Pattern("egg white").test(names) {
      foam = true
      foamColor = PlateColor("#f6f1e4")
      bitters = gar.bitters
    }
    if Pattern("espresso").test(names) && r.technique == .shake {
      foam = true
      foamColor = PlateColor("#c79a6c")
    }
    if preparation.foamBitters != nil {
      foam = true
      bitters = true
    }
    if !fl.isEmpty { layer = Layer(at: 0.8, color: mixOf { fl.contains($0.k) }.color) }
    if !sk.isEmpty {
      let b = mixOf { sk.contains($0.k) }.color
      gradient = [
        Stop(0, b), Stop(0.3, b.mix(base.color, 0.5)), Stop(0.6, base.color), Stop(1, base.color),
      ]
    }

    appearance = DrinkAppearance(r, spec: self, preparation: preparation)
  }

  /// Rough volume in ml, for colour weighting only.
  static func millilitres(_ name: String, _ amount: Amount?) -> Double {
    switch amount {
    case .measured(let m)?:
      // Unlike the JS (which only knew ml and counted oz as nothing), every volume unit counts.
      if let ml = m.millilitres { return ml }
      switch m.unit {
      case .dash: return 0.9 * m.value
      case .drop: return 0.1 * m.value
      case .piece: return name.contains("espresso") ? 30 : 20
      default: return 0
      }
    case .approximate(let a, let unit)?:
      if unit == .ml { return 10 }
      if a == .topUp { return 80 }
      if a == .splash { return 10 }
      switch unit {
      case .dash?: return 1.8
      case .drop?: return 0.2
      case .barSpoon?, .teaspoon?: return 10
      case .tablespoon?: return 30
      case .oz?: return 2 * MeasureUnit.millilitresPerOunce
      case .piece?: return name.contains("espresso") ? 30 : 20
      default: return 0
      }
    case nil:
      return 0
    }
  }

  static func blend(_ items: [(String, Double)]) -> (color: PlateColor, op: Double) {
    var w = 0.0, ow = 0.0, op = 0.0, rgb = SIMD3<Double>.zero
    for (n, v) in items {
      guard let row = ingredientColours.first(where: { $0.0.test(n) }), let c = row.1 else {
        continue
      }
      let k = v * row.2
      w += k
      rgb += c.vector * k
      ow += v
      op += v * row.3
    }
    return (w != 0 ? PlateColor(rounding: rgb / w) : clearColor, ow != 0 ? op / ow : 0)
  }

  /// Garnish names → garnish keys. One rim item, one pick, plus herbs, berries and beans.
  static func garnish(fromNames names: [String]) -> (
    rim: PlateGarnish?, pick: PlateGarnish?, extra: [PlateGarnish], salt: Bool, bitters: Bool
  ) {
    var rim: PlateGarnish?, pick: PlateGarnish?, extra: [PlateGarnish] = [], salt = false,
      bitters = false
    let citrusRe = Pattern("lime|lemon|orange|grapefruit")
    for raw in names {
      let n = raw.lowercased()
      let cit = citrusRe.firstMatch(n)
      func has(_ p: String) -> Bool { Pattern(p).test(n) }
      if has("rim") {
        salt = true
      } else if has("amargo bitters") {
        bitters = true
      } else if has("celery") {
        extra.append(.celery)
      } else if has("olive") {
        pick = pick ?? .olives
      } else if has("onion") {
        pick = pick ?? .onions
      } else if has("coffee bean") {
        extra.append(.beans)
      } else if has("mint") {
        extra.append(.mint)
      } else if has("rosemary") {
        extra.append(.rosemary)
      } else if has("star anise") {
        extra.append(.anise)
      } else if has("cherr") {
        pick = pick ?? .cherry
      } else if has("berr") {
        extra.append(.berry)
      } else if let cit, has("wedge") {
        rim = rim ?? PlateGarnish(rawValue: "wedge-" + cit)
      } else if let cit, has("slice|wheel") {
        rim = rim ?? PlateGarnish(rawValue: "wheel-" + cit)
      } else if has("lemon (twist|zest|peel)|lime (twist|peel)") && !has("or") {
        rim = rim ?? .twist
      } else if has("zest|twist|peel|citrus") {
        rim = rim ?? .peel
      }
    }
    return (rim, pick, extra, salt, bitters)
  }

  static func glass(for r: Recipe) -> PlateGlass {
    let h = plateHash(r.id.isEmpty ? r.name : r.id)
    switch r.glass {
    case .cocktail:
      if Pattern("martini|vesper", caseInsensitive: true).test(r.name) { return .martini }
      return r.technique == .stir ? (h % 2 == 1 ? .nick : .martini) : .coupe
    case .highball, .hurricane, .tiki: return .highball
    case .rocks:
      return r.technique == .stir
        ? (h % 2 == 1 ? .kiriko : .heavy) : (h % 2 == 1 ? .fluted : .heavy)
    case .doubleRocks: return .kiriko
    case .flute: return .flute
    case .julepCup, .copperMug: return .heavy
    case .wine, .goblet, .copo, .irishCoffee, .clayCup: return .goblet
    }
  }

  /// Steps reference ingredients as `{index:label}`. "Float" in a step makes those ingredients a
  /// floated layer; "sink" makes them settle to the bottom.
  static func layerHints(_ steps: [String]) -> (float: Set<Int>, sink: Set<Int>) {
    var fl = Set<Int>(), sk = Set<Int>()
    let token = try! NSRegularExpression(pattern: "\\{(\\d+):")
    let floats = Pattern("\\bfloat|\\blayer\\b|on top\\b", caseInsensitive: true)
    let sinks = Pattern("\\bsink|settle|to the bottom|drizzle", caseInsensitive: true)
    for st in steps {
      let idx = token.matches(in: st, range: NSRange(st.startIndex..., in: st)).compactMap {
        Int(st[Range($0.range(at: 1), in: st)!])
      }
      if floats.test(st) { fl.formUnion(idx) }
      if sinks.test(st) { sk.formUnion(idx) }
    }
    return (fl, sk)
  }
}
