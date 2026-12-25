import Foundation
import Testing

@testable import CatalogKit

@Suite struct TasteDataTests {
  @Test func everyIngredientHasATaste() throws {
    let vocabulary = try IngredientVocabulary.bundled()
    let table = try TasteTable.load()
    let keys = Set(vocabulary.file.ingredients.map(\.id))
    #expect(keys.subtracting(table.file.ingredients.keys).isEmpty)
    #expect(Set(table.file.ingredients.keys).subtracting(keys).isEmpty, "unknown keys")
  }

  @Test func valuesAreInRange() throws {
    for (key, taste) in try TasteTable.load().file.ingredients {
      #expect((0...80).contains(taste.abv), "\(key)")
      for axis in TasteAxis.allCases where axis != .boozy {
        #expect((0...1).contains(taste.flavour(axis)), "\(key) \(axis)")
      }
    }
  }
}

@Suite struct TasteBlendTests {
  let table = TasteTable.bundled

  func taste(_ pours: [(String, Double)], _ technique: String) -> Taste {
    table.taste(
      of: pours.map { .init([IngredientKey($0.0)], millilitres: $0.1) }, technique: technique)!
  }

  var negroni: Taste {
    taste([("gin", 30), ("campari", 30), ("sweet-vermouth", 30)], "stir")
  }
  var daiquiri: Taste {
    taste([("white-rum", 60), ("lime-juice", 30), ("simple-syrup", 15)], "shake")
  }
  var spritz: Taste {
    taste([("aperol", 60), ("sparkling-wine", 90), ("soda-water", 30)], "build")
  }

  @Test func blendsReadLikeTheDrinks() {
    #expect(negroni.headline().contains(.bitter))
    #expect(negroni[.bitter] > daiquiri[.bitter] + 0.4)
    #expect(daiquiri.headline().first == .sour)
    #expect(spritz[.boozy] < negroni[.boozy] - 0.3)
  }

  @Test func headlineNamesEveryClearProfileStrongestFirst() {
    #expect(Taste([.bitter: 0.7, .sweet: 0.32, .sour: 0.1]).headline() == [.bitter, .sweet])
    // Ties go to the more telling word.
    #expect(Taste([.sweet: 0.67, .bitter: 0.67, .boozy: 0.67]).headline() == [.bitter, .sweet])
    #expect(Taste([.sour: 0.6, .sweet: 0.5, .fruity: 0.4]).headline(limit: 3).count == 3)
    // A little strength isn't a taste word.
    #expect(Taste([.boozy: 0.33]).headline() == [])
    #expect(Taste([.sweet: 0.2, .sour: 0.1, .boozy: 0.33]).headline() == [.sweet])
  }

  @Test func shakingDilutesMoreThanBuilding() {
    let built = taste([("gin", 60)], "build")
    let shaken = taste([("gin", 60)], "shake")
    #expect(shaken[.boozy] < built[.boozy])
  }

  @Test func orLinesAverageAndUnknownsAreWater() {
    let either = table.taste(
      of: [.init(["bourbon", "rye"], millilitres: 60)], technique: "build")!
    let bourbon = taste([("bourbon", 60)], "build")
    let rye = taste([("rye", 60)], "build")
    #expect(abs(either[.sweet] - (bourbon[.sweet] + rye[.sweet]) / 2) < 0.001)
    let watered = table.taste(
      of: [.init(["sweet-vermouth"], millilitres: 60), .init(["mystery"], millilitres: 60)],
      technique: "build")!
    #expect(
      abs(watered[.boozy] - taste([("sweet-vermouth", 60)], "build")[.boozy] / 2) < 0.001)
    #expect(table.taste(of: [], technique: "stir") == nil)
  }

  @Test func differencesInWords() {
    let negroni = Taste([.bitter: 0.9, .boozy: 0.8, .sweet: 0.5])
    let spritz = Taste([.bitter: 0.6, .boozy: 0.3, .sweet: 0.6])
    let difference = spritz.difference(from: negroni)
    #expect(difference?.axis == .boozy)
    #expect(difference.map { $0.axis.comparison($0.direction) } == "lighter")
    #expect(negroni.difference(from: negroni) == nil)
  }

  @Test func clampsToTheScale() {
    var taste = Taste([.sweet: 3, .sour: -1])
    #expect(taste[.sweet] == 1)
    #expect(taste[.sour] == 0)
    taste[.bitter] = 2
    #expect(taste[.bitter] == 1)
  }
}

@Suite struct TasteProfileTests {
  let bitter = Taste([.bitter: 0.9, .boozy: 0.7, .sweet: 0.4])
  let bitterish = Taste([.bitter: 0.8, .boozy: 0.6, .sweet: 0.45])
  let sour = Taste([.sour: 0.9, .boozy: 0.5, .sweet: 0.4])
  let sourish = Taste([.sour: 0.8, .boozy: 0.45, .sweet: 0.45])
  let creamy = Taste([.sweet: 0.9, .fruity: 0.8, .boozy: 0.3])

  var tastes: [String: Taste] {
    [
      "negroni": bitter, "boulevardier": bitterish, "daiquiri": sour, "gimlet": sourish,
      "colada": creamy,
    ]
  }

  @Test func dayOneComesFromTheBarButIsntConfident() {
    let profile = TasteProfile(signals: ["negroni": [.canMake]], tastes: tastes)
    #expect(profile.taste == bitter)
    #expect(!profile.isConfident)
    #expect(profile.suggestions(from: tastes).first == "boulevardier")
  }

  @Test func oneTapOnAFavouriteIsEnough() {
    let profile = TasteProfile(signals: ["daiquiri": [.loved]], tastes: tastes)
    #expect(profile.isConfident)
    #expect(profile.suggestions(from: tastes).first == "gimlet")
  }

  @Test func likingTwoStylesDoesntAverageIntoNeither() {
    let profile = TasteProfile(
      signals: ["negroni": [.again], "daiquiri": [.again]], tastes: tastes)
    let suggestions = profile.suggestions(from: tastes)
    #expect(Set(suggestions.prefix(2)) == ["boulevardier", "gimlet"])
    #expect(!suggestions.contains("colada"))
  }

  @Test func notForMeOutweighsHavingMadeIt() {
    let profile = TasteProfile(
      signals: ["negroni": [.made(count: 2), .notForMe], "daiquiri": [.fine]], tastes: tastes)
    #expect(profile.points.first { $0.id == "negroni" }?.weight == -3)
    #expect(profile.affinity(bitterish) < 0)
    #expect(profile.taste == sour)
  }

  @Test func nothingToGoOn() {
    let profile = TasteProfile(signals: [:], tastes: tastes)
    #expect(profile.taste == nil)
    #expect(profile.suggestions(from: tastes).isEmpty)
  }
}

@Suite struct TasteQueryTests {
  let names = [
    "iba.negroni": ["Negroni"], "iba.daiquiri": ["Daiquiri"], "iba.dry-martini": ["Dry Martini"],
    "iba.spritz": ["Spritz", "Aperol Spritz"], "common.negroni-sbagliato": ["Negroni Sbagliato"],
  ]

  @Test func likeADrinkButLighter() {
    let query = TasteQuery.parse("Something like a Negroni, but lighter", names: names)
    #expect(query == TasteQuery(anchor: "iba.negroni", shifts: [.boozy: .less]))
  }

  @Test func aDrinksOtherNamesCount() {
    #expect(
      TasteQuery.parse("like an aperol spritz but sweeter", names: names)
        == TasteQuery(anchor: "iba.spritz", shifts: [.sweet: .more]))
  }

  @Test func longestNameWins() {
    #expect(
      TasteQuery.parse("like a negroni sbagliato", names: names)?.anchor
        == "common.negroni-sbagliato")
    #expect(
      TasteQuery.parse("like dry martini but less boozy", names: names)
        == TasteQuery(anchor: "iba.dry-martini", shifts: [.boozy: .less]))
  }

  @Test func tasteWordsWithoutADrink() {
    #expect(
      TasteQuery.parse("bitter and boozy", names: names)
        == TasteQuery(wants: [.bitter, .boozy]))
    #expect(
      TasteQuery.parse("fruity, less sweet", names: names)
        == TasteQuery(shifts: [.sweet: .less], wants: [.fruity]))
  }

  @Test func french() {
    #expect(
      TasteQuery.parse("Quelque chose comme un Negroni, mais plus léger", names: names)
        == TasteQuery(anchor: "iba.negroni", shifts: [.boozy: .less]))
    #expect(
      TasteQuery.parse("comme un daiquiri, moins acide", names: names)
        == TasteQuery(anchor: "iba.daiquiri", shifts: [.sour: .less]))
    #expect(
      TasteQuery.parse("amer et corsé", names: names) == TasteQuery(wants: [.bitter, .boozy]))
    #expect(TasteQuery.parse("acidulé", names: names) == TasteQuery(wants: [.sour]))
    #expect(TasteQuery.parse("sucré", names: names) == TasteQuery(wants: [.sweet]))
    #expect(
      TasteQuery.parse("fruité, moins sucré", names: names)
        == TasteQuery(shifts: [.sweet: .less], wants: [.fruity]))
    #expect(TasteQuery.parse("sans alcool", names: names) == TasteQuery(shifts: [.boozy: .less]))
    #expect(TasteQuery.parse("negroni", names: names) == nil)
  }

  @Test func plainNamesStayANameSearch() {
    #expect(TasteQuery.parse("negroni", names: names) == nil)
    #expect(TasteQuery.parse("gin", names: names) == nil)
  }

  @Test func ranksNearTheAnchorAndShifted() {
    let tastes: [String: Taste] = [
      "iba.negroni": Taste([.bitter: 0.9, .boozy: 0.75, .sweet: 0.45]),
      "iba.spritz": Taste([.bitter: 0.5, .boozy: 0.3, .sweet: 0.5]),
      "americano": Taste([.bitter: 0.7, .boozy: 0.35, .sweet: 0.4]),
      "boulevardier": Taste([.bitter: 0.8, .boozy: 0.8, .sweet: 0.5]),
      "iba.daiquiri": Taste([.sour: 0.9, .boozy: 0.5]),
    ]
    let query = TasteQuery(anchor: "iba.negroni", shifts: [.boozy: .less])
    #expect(query.rank(tastes) == ["americano", "iba.spritz", "iba.daiquiri"])
    #expect(TasteQuery(wants: [.bitter]).rank(tastes).first == "iba.negroni")
  }
}
