import Foundation

/// A small hand-written `IngredientCatalog` covering every ingredient in the IBA seed.
///
/// Names are normalized (case, diacritics, a leading "fresh") and then looked up in an alias table
/// that collapses variants a home bar doesn't tell apart: "London dry gin" is gin, "Fresh lime
/// juice" and "Lime wedge" are limes, Cointreau and triple sec are orange liqueur. Names it
/// doesn't know become their own key, so new recipes still match exactly.
///
/// Stand-in until CatalogKit (#23) provides the full taxonomy.
struct StarterIngredientCatalog: IngredientCatalog {
  static let shared = StarterIngredientCatalog()

  private let entries: [IngredientKey: Entry]
  private let aliases: [String: [IngredientKey]]

  init() {
    var entries: [IngredientKey: Entry] = [:]
    var aliases: [String: [IngredientKey]] = [:]
    for entry in Self.table {
      entries[entry.key] = entry
      for alias in [Self.normalize(entry.name)] + entry.aliases {
        aliases[alias] = [entry.key]
      }
    }
    for (name, keys) in Self.alternatives { aliases[name] = keys }
    self.entries = entries
    self.aliases = aliases
  }

  func keys(forIngredient name: String) -> [IngredientKey] {
    let normalized = Self.normalize(name)
    return aliases[normalized] ?? [IngredientKey(normalized)]
  }

  func displayName(of key: IngredientKey) -> String {
    entries[key]?.name ?? key.rawValue.prefix(1).uppercased() + key.rawValue.dropFirst()
  }

  func group(of key: IngredientKey) -> IngredientGroup { entries[key]?.group ?? .other }

  func isStaple(_ key: IngredientKey) -> Bool { key == "water" }

  /// Whether `name` is in the table (as opposed to falling back to its own key). For tests.
  func knows(_ name: String) -> Bool { aliases[Self.normalize(name)] != nil }

  /// Lowercased, diacritics folded, single-spaced, without a leading "fresh".
  static func normalize(_ name: String) -> String {
    var text = name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
      .lowercased()
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    if text.hasPrefix("fresh ") { text.removeFirst("fresh ".count) }
    return text
  }

  private struct Entry {
    let key: IngredientKey
    let name: String
    let group: IngredientGroup
    /// Normalized names that mean this key, besides `name` itself.
    let aliases: [String]

    init(_ key: IngredientKey, _ name: String, _ group: IngredientGroup, _ aliases: String...) {
      self.key = key
      self.name = name
      self.group = group
      self.aliases = aliases
    }
  }

  /// Recipe lines satisfied by any one of several keys.
  private static let alternatives: [String: [IngredientKey]] = [
    "bourbon or rye whiskey": ["bourbon", "rye"],
    "rye whiskey or bourbon": ["rye", "bourbon"],
    "lemon or orange zest": ["lemon", "orange"],
    "orange or lemon peel": ["orange", "lemon"],
    "citrus": ["lemon", "lime", "orange"],
  ]

  // swift-format-ignore
  private static let table: [Entry] = [
    // Spirits
    Entry("gin", "Gin", .spirits, "dry gin", "london dry gin"),
    Entry("old-tom-gin", "Old Tom gin", .spirits),
    Entry("vodka", "Vodka", .spirits),
    Entry("citrus-vodka", "Citrus vodka", .spirits),
    Entry("vanilla-vodka", "Vanilla vodka", .spirits),
    Entry("white-rum", "White rum", .spirits,
      "white cuban rum", "cuban rum", "rum", "jamaican overproof white rum", "cuban aguardiente"),
    Entry("dark-rum", "Aged & dark rum", .spirits,
      "aged rum", "blended aged rum", "amber jamaican rum", "gold jamaican rum", "jamaican rum",
      "jamaican dark rum", "demerara rum", "blackstrap rum", "gosling's black seal rum",
      "havana club profundo rum", "havana club smoky rum", "martinique molasses rum",
      "gold puerto rican rum", "navy rum"),
    Entry("rhum-agricole", "Rhum agricole", .spirits, "martinique rhum agricole"),
    Entry("cachaca", "Cachaça", .spirits),
    Entry("bourbon", "Bourbon", .spirits, "bourbon whiskey"),
    Entry("rye", "Rye whiskey", .spirits, "rye"),
    Entry("scotch", "Scotch whisky", .spirits, "blended scotch whisky"),
    Entry("islay-whisky", "Islay single malt", .spirits),
    Entry("irish-whiskey", "Irish whiskey", .spirits),
    Entry("cognac", "Cognac & brandy", .spirits, "cognac", "brandy", "cognac or brandy"),
    Entry("calvados", "Calvados", .spirits),
    Entry("pisco", "Pisco", .spirits),
    Entry("grappa", "Grappa", .spirits, "white grappa"),
    Entry("tequila", "Tequila", .spirits),
    Entry("mezcal", "Mezcal", .spirits, "espadin mezcal"),
    Entry("absinthe", "Absinthe", .spirits, "pernod"),
    // Liqueurs
    Entry("orange-liqueur", "Orange liqueur", .liqueurs,
      "cointreau", "triple sec", "orange curacao", "grand marnier"),
    Entry("maraschino", "Maraschino liqueur", .liqueurs),
    Entry("campari", "Campari", .liqueurs),
    Entry("aperol", "Aperol", .liqueurs),
    Entry("cynar", "Cynar", .liqueurs),
    Entry("fernet-branca", "Fernet-Branca", .liqueurs),
    Entry("amaro-nonino", "Amaro Nonino", .liqueurs),
    Entry("green-chartreuse", "Green Chartreuse", .liqueurs),
    Entry("yellow-chartreuse", "Yellow Chartreuse", .liqueurs),
    Entry("benedictine", "Bénédictine", .liqueurs),
    Entry("drambuie", "Drambuie", .liqueurs),
    Entry("amaretto", "Amaretto", .liqueurs),
    Entry("frangelico", "Frangelico", .liqueurs),
    Entry("coffee-liqueur", "Coffee liqueur", .liqueurs),
    Entry("creme-de-cacao", "Crème de cacao", .liqueurs, "white creme de cacao"),
    Entry("creme-de-menthe", "Crème de menthe", .liqueurs,
      "green creme de menthe", "white creme de menthe"),
    Entry("creme-de-cassis", "Crème de cassis", .liqueurs),
    Entry("creme-de-mure", "Crème de mûre", .liqueurs),
    Entry("creme-de-violette", "Crème de violette", .liqueurs),
    Entry("apricot-brandy", "Apricot brandy", .liqueurs),
    Entry("cherry-liqueur", "Cherry liqueur", .liqueurs, "cherry brandy"),
    Entry("peach-liqueur", "Peach liqueur", .liqueurs, "peach brandy", "peach schnapps"),
    Entry("raspberry-liqueur", "Raspberry liqueur", .liqueurs),
    Entry("passion-fruit-liqueur", "Passion fruit liqueur", .liqueurs),
    Entry("allspice-dram", "Allspice dram", .liqueurs),
    Entry("galliano", "Galliano", .liqueurs),
    Entry("pimms", "Pimm's No. 1", .liqueurs),
    Entry("suze", "Suze", .liqueurs),
    Entry("averna", "Averna", .liqueurs),
    // Vermouth & wine
    Entry("sweet-vermouth", "Sweet vermouth", .vermouthAndWine),
    Entry("dry-vermouth", "Dry vermouth", .vermouthAndWine),
    Entry("lillet-blanc", "Lillet Blanc", .vermouthAndWine),
    Entry("sparkling-wine", "Champagne & sparkling wine", .vermouthAndWine,
      "champagne", "brut champagne or prosecco", "prosecco", "sparkling wine"),
    Entry("white-wine", "Dry white wine", .vermouthAndWine),
    Entry("red-wine", "Red wine", .vermouthAndWine),
    Entry("amontillado", "Amontillado sherry", .vermouthAndWine),
    Entry("palo-cortado", "Palo Cortado sherry", .vermouthAndWine),
    Entry("fino", "Fino sherry", .vermouthAndWine),
    Entry("tawny-port", "Tawny port", .vermouthAndWine),
    Entry("lager", "Lager", .vermouthAndWine, "mexican lager"),
    // Bitters
    Entry("angostura", "Angostura bitters", .bitters, "aromatic bitters", "amargo bitters"),
    Entry("orange-bitters", "Orange bitters", .bitters),
    Entry("peychauds", "Peychaud's bitters", .bitters),
    // Syrups & sugar
    Entry("sugar", "Sugar & simple syrup", .syrups,
      "sugar", "simple syrup", "sugar syrup", "white cane sugar", "superfine sugar",
      "powdered sugar", "demerara syrup", "sugar rim"),
    Entry("vanilla-sugar", "Vanilla sugar", .syrups),
    Entry("honey", "Honey", .syrups, "honey syrup", "honey mix", "raw honey"),
    Entry("agave", "Agave nectar", .syrups),
    Entry("grenadine", "Grenadine", .syrups),
    Entry("orgeat", "Orgeat", .syrups, "orgeat syrup"),
    Entry("falernum", "Falernum", .syrups),
    Entry("passion-fruit-syrup", "Passion fruit syrup", .syrups),
    Entry("raspberry-syrup", "Raspberry syrup", .syrups),
    Entry("elderflower-cordial", "Elderflower cordial", .syrups),
    Entry("chamomile-cordial", "Chamomile cordial", .syrups),
    Entry("donns-mix", "Donn's mix", .syrups),
    Entry("orange-marmalade", "Orange marmalade", .syrups),
    // Juice & fresh
    Entry("lemon", "Lemons", .juiceAndFresh,
      "lemon", "lemon juice", "lemon zest", "lemon peel", "lemon slice", "lemon twist",
      "lemon wedge", "lemon wheel"),
    Entry("lime", "Limes", .juiceAndFresh,
      "lime", "lime juice", "lime peel", "lime slice", "lime wedge", "lime wedge or slice",
      "lime wheel"),
    Entry("orange", "Oranges", .juiceAndFresh,
      "orange", "orange slice", "orange zest", "orange twist", "orange wedge", "orange wheel",
      "orange slice or zest"),
    Entry("orange-juice", "Orange juice", .juiceAndFresh),
    Entry("pineapple-juice", "Pineapple juice", .juiceAndFresh),
    Entry("pineapple", "Pineapple", .juiceAndFresh,
      "pineapple chunks", "pineapple chunk", "pineapple slice", "pineapple spear",
      "pineapple wedge", "dehydrated pineapple slice"),
    Entry("grapefruit-juice", "Grapefruit juice", .juiceAndFresh),
    Entry("grapefruit", "Grapefruit", .juiceAndFresh,
      "grapefruit wedge", "grapefruit peel", "grapefruit twist"),
    Entry("cranberry-juice", "Cranberry juice", .juiceAndFresh),
    Entry("tomato-juice", "Tomato juice", .juiceAndFresh),
    Entry("sugar-cane-juice", "Sugar cane juice", .juiceAndFresh),
    Entry("mint", "Mint", .juiceAndFresh, "mint leaf", "mint leaves", "mint sprig"),
    Entry("basil", "Basil", .juiceAndFresh),
    Entry("ginger", "Ginger", .juiceAndFresh, "candied ginger"),
    Entry("passion-fruit", "Passion fruit", .juiceAndFresh, "passion fruit puree"),
    Entry("white-peach-puree", "White peach purée", .juiceAndFresh),
    Entry("berries", "Berries", .juiceAndFresh,
      "blackberries", "raspberries", "strawberry", "strawberries"),
    Entry("cherries", "Cocktail cherries", .juiceAndFresh,
      "cherry", "cherries", "cocktail cherry", "maraschino cherry"),
    Entry("olives", "Olives", .juiceAndFresh, "green olive", "olive brine"),
    Entry("cucumber", "Cucumber", .juiceAndFresh, "cucumber slice"),
    Entry("celery", "Celery", .juiceAndFresh, "celery stalk"),
    Entry("grapes", "Grapes", .juiceAndFresh, "white grapes"),
    Entry("chili", "Chili pepper", .juiceAndFresh, "red chili pepper"),
    // Mixers
    Entry("soda-water", "Soda water", .mixers),
    Entry("cola", "Cola", .mixers),
    Entry("ginger-ale", "Ginger ale", .mixers),
    Entry("ginger-beer", "Ginger beer", .mixers),
    Entry("tonic-water", "Tonic water", .mixers),
    Entry("lemon-lime-soda", "Lemon-lime soda", .mixers),
    Entry("grapefruit-soda", "Grapefruit soda", .mixers, "pink grapefruit soda"),
    Entry("water", "Water", .mixers),
    // Dairy & egg
    Entry("cream", "Cream", .dairyAndEgg),
    Entry("coconut-cream", "Coconut cream", .dairyAndEgg),
    Entry("eggs", "Eggs", .dairyAndEgg, "egg white", "egg yolk"),
    // Other
    Entry("coffee", "Coffee", .other, "espresso", "hot coffee", "coffee beans"),
    Entry("salt", "Salt", .other, "salt rim", "sea salt rim"),
    Entry("celery-salt", "Celery salt", .other),
    Entry("black-pepper", "Black pepper", .other),
    Entry("tabasco", "Hot sauce", .other, "tabasco"),
    Entry("worcestershire", "Worcestershire sauce", .other),
    Entry("cloves", "Cloves", .other),
    Entry("nutmeg", "Nutmeg", .other),
    Entry("vanilla-extract", "Vanilla extract", .other),
    Entry("orange-flower-water", "Orange flower water", .other),
  ]
}
