import CatalogKit
import Foundation
import Observation
import RecipeKit

/// Whether the first-run onboarding has been seen: finished or skipped, once per device. Anyone
/// without the flag gets it on their next launch, existing users included (Hugo, on #157); it
/// works over what they already have, so nothing is lost.
struct OnboardingGate {
  static let key = "onboarding.completed"
  let defaults: UserDefaults

  var isNeeded: Bool { !defaults.bool(forKey: Self.key) }

  func complete() { defaults.set(true, forKey: Self.key) }
}

/// A one-tap starter set of bottles for the bar step.
struct StarterKit: Identifiable, Hashable, Sendable {
  /// Stable, English: the kit's id (and accessibility identifier).
  let name: String
  /// Shown on its chip and row.
  let title: String
  let keys: Set<IngredientKey>
  var id: String { name }

  /// What someone who mixes now and then is likely to have: a few spirits, citrus, mixers.
  /// Kept small on purpose: "the basics" of a well-stocked bar oversells a casual drinker.
  static let startingOut = StarterKit(
    name: "Starting out",
    title: String(
      localized: "Starting out", comment: "Starter kit of bottles: a few spirits, citrus, mixers"),
    keys: [
      "gin", "vodka", "white-rum", "lime", "lemon", "sugar", "soda-water", "tonic-water",
      "ginger-beer",
    ])
  /// A stocked home bar, for people who mix a few evenings a week.
  static let homeBar = StarterKit(
    name: "Home bar",
    title: String(localized: "Home bar", comment: "Starter kit of bottles: a stocked home bar"),
    keys: [
      "gin", "vodka", "bourbon", "white-rum", "sweet-vermouth", "dry-vermouth", "orange-liqueur",
      "angostura", "lemon", "lime", "orange", "sugar", "soda-water", "tonic-water", "mint", "eggs",
    ])
  static let bitter = StarterKit(
    name: "Bitter & stirred",
    title: String(
      localized: "Bitter & stirred", comment: "Starter kit of bottles: Campari, vermouths, rye"),
    keys: ["campari", "sweet-vermouth", "dry-vermouth", "rye", "orange-bitters", "orange"])
  static let sours = StarterKit(
    name: "Sours & margaritas",
    title: String(
      localized: "Sours & margaritas", comment: "Starter kit of bottles: tequila, citrus"),
    keys: ["tequila", "orange-liqueur", "lime", "lemon", "sugar", "eggs"])
  static let tiki = StarterKit(
    name: "Tiki",
    title: String(
      localized: "Tiki", comment: "Starter kit of bottles: rums, lime, pineapple, orgeat"),
    keys: ["dark-rum", "white-rum", "lime", "pineapple-juice", "orgeat", "orange-liqueur"])

  static let all: [StarterKit] = [startingOut, homeBar, bitter, sours, tiki]
}

/// The onboarding over the user's live bar and favorites: every tap is saved as it happens,
/// like the Ingredients tab, so skipping or leaving midway keeps what was set.
@MainActor
@Observable
final class OnboardingModel {
  let bar: MyBarModel
  /// The hearts on "Drinks you love" are the user's favorites, the same everywhere.
  let favorites: RecipeBook
  /// What the bar held when onboarding opened: taking a kit back out never removes these.
  private let startingBar: Set<IngredientKey>
  /// "More bottles": every shelf, not just the common bottles.
  var showsAllBottles = false

  init(bar: MyBarModel, favorites: RecipeBook) {
    self.bar = bar
    self.favorites = favorites
    startingBar = bar.bar
  }

  /// The common bottles, by shelf: what most home bars hold, in big tiles.
  static let shelves: [(title: String, keys: [IngredientKey])] = [
    (
      String(localized: "Spirits", comment: "Onboarding shelf"),
      [
        "gin", "vodka", "white-rum", "dark-rum", "bourbon", "rye", "scotch", "tequila", "mezcal",
        "cognac",
      ]
    ),
    (
      String(localized: "Bitter & vermouth", comment: "Onboarding shelf"),
      ["sweet-vermouth", "dry-vermouth", "campari", "aperol", "angostura", "orange-bitters"]
    ),
    (
      String(localized: "Liqueurs", comment: "Onboarding shelf"),
      [
        "orange-liqueur", "maraschino", "coffee-liqueur", "green-chartreuse", "amaretto",
        "creme-de-cassis",
      ]
    ),
    (
      String(localized: "Fresh", comment: "Onboarding shelf: citrus, mint, eggs"),
      ["lemon", "lime", "orange", "mint", "eggs", "pineapple-juice"]
    ),
    (
      String(localized: "Sugar & mixers", comment: "Onboarding shelf"),
      ["sugar", "honey", "soda-water", "tonic-water", "ginger-beer", "sparkling-wine"]
    ),
  ]

  /// Everything else the recipes use, by shelf, for "More bottles".
  var moreShelves: [(title: String, keys: [IngredientKey])] {
    let common = Set(Self.shelves.flatMap(\.keys))
    return bar.shelves.compactMap { shelf in
      let keys = shelf.keys.filter { !common.contains($0) }
      return keys.isEmpty ? nil : (shelf.group.title, keys)
    }
  }

  /// The payoff: drinks the bar makes as written.
  var canMake: Int { bar.results.canMake.count }

  func has(_ kit: StarterKit) -> Bool { kit.keys.isSubset(of: bar.bar) }

  /// Adds a kit, or takes it back out: only what no other chosen kit holds, and never a bottle
  /// that was in the bar before onboarding.
  func toggle(_ kit: StarterKit) {
    if has(kit) {
      let kept = StarterKit.all.filter { $0 != kit && has($0) }
        .reduce(into: startingBar) { $0.formUnion($1.keys) }
      bar.bar.subtract(kit.keys.subtracting(kept))
    } else {
      bar.bar.formUnion(kit.keys)
    }
  }

  func item(_ key: IngredientKey) -> CatalogItem? {
    IngredientArtworkIndex.shared.items[key]
  }

  func recipe(_ id: RecipeID) -> Recipe? { bar.recipes.first { $0.id == id } }

  /// Well-known drinks to heart: the same row Explore starts from (journey 6).
  var starters: [Recipe] { Explore.starterIDs.compactMap(recipe) }

  /// "Bitter · Boozy": a drink's taste in words.
  func words(_ id: RecipeID) -> String {
    (bar.tastes[id]?.headline().map(\.displayName) ?? []).joined(separator: " · ")
  }

  /// What the hearted drinks say, in words ("Bitter · Sweet"); nil until one is hearted.
  var taste: String? {
    let ids = favorites.ids
    guard !ids.isEmpty else { return nil }
    let signals = Dictionary(
      uniqueKeysWithValues: ids.map { ($0, [TasteProfile.Signal.loved]) })
    let words = TasteProfile(signals: signals, tastes: bar.tastes).taste?.headline() ?? []
    return words.isEmpty ? nil : words.map(\.displayName).joined(separator: " · ")
  }
}
