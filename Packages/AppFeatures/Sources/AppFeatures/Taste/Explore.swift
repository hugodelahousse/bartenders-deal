import CatalogKit
import RecipeKit
import SwiftUI

/// Explore (journey 6): what the Search tab shows before you type. Your taste, drinks you'd like,
/// and the bottles that unlock the most of them, all from what you did: your favorites, drinks
/// made and rated, and weakly what your bar can make. Good on day one: the bar alone gives a first
/// guess, and a row of well-known drinks to tap sharpens it. Never a questionnaire.
@MainActor
struct Explore {
  /// One bottle to buy and the drinks it unlocks that you'd like, best first.
  struct Bottle: Identifiable {
    let requirement: BarRequirement
    let drinks: [Recipe]
    var id: IngredientKey { requirement.purchaseKey }
  }

  let profile: TasteProfile
  let tastes: [RecipeID: Taste]
  let youdLike: [Recipe]
  let buyNext: [Bottle]
  let starters: [Recipe]

  /// What "Your taste" and "Buy next" follow: your choices once there are enough of them,
  /// else everything including what the bar makes.
  let guide: TasteProfile

  /// What "Your taste" shows; `nil` with nothing to go on yet.
  var taste: Taste? { guide.taste }

  /// "Tap drinks you already love" stays until the profile is confident, and while you're
  /// tapping through it (some but not many of its drinks hearted), so it never vanishes mid-tap.
  func showsStarters(favorites: Set<RecipeID>) -> Bool {
    let lovedStarters = starters.filter { favorites.contains($0.id) }.count
    return !profile.isConfident || (1..<5).contains(lovedStarters)
  }

  /// Well-known drinks across the axes, for "Tap drinks you already love".
  static let starterIDs: [RecipeID] = [
    "iba.negroni", "iba.daiquiri", "iba.old-fashioned", "iba.margarita", "common.gin-and-tonic",
    "iba.espresso-martini", "iba.mojito", "iba.whiskey-sour", "iba.spritz", "iba.pina-colada",
    "iba.moscow-mule", "iba.dry-martini",
  ]

  init(model: MyBarModel, signals: [String: [TasteProfile.Signal]], limit: Int = 8) {
    let tastes = model.tastes
    let profile = TasteProfile(signals: signals, tastes: tastes)
    let byID = Dictionary(model.recipes.map { ($0.id, $0) }) { first, _ in first }
    self.tastes = tastes
    self.profile = profile
    youdLike = profile.suggestions(from: tastes, limit: limit).compactMap { byID[$0] }
    starters = Self.starterIDs.compactMap { byID[$0] }

    // Bottles by the drinks you'd like they unlock (one ingredient away), not raw counts. Once
    // you've chosen drinks (favorites, made), only those choices count: what the bar can
    // already make is a broad hint, and buying is about where your taste goes. With nothing
    // learned at all, every drink counts the same.
    let chosen = TasteProfile(
      signals: signals.mapValues { $0.filter { $0 != .canMake } }.filter { !$0.value.isEmpty },
      tastes: tastes)
    let guide = chosen.isConfident ? chosen : profile
    self.guide = guide
    func appeal(_ recipe: Recipe) -> Double {
      guard guide.taste != nil else { return 1 }
      return tastes[recipe.id].map(guide.affinity) ?? 0
    }
    var scored: [(bottle: Bottle, score: Double)] = []
    for group in RecipesView.groups(model.results.missingOne) {
      var drinks: [(recipe: Recipe, appeal: Double)] = []
      for match in group.matches { drinks.append((match.recipe, appeal(match.recipe))) }
      drinks.sort { a, b in
        a.appeal != b.appeal ? a.appeal > b.appeal : a.recipe.shownName() < b.recipe.shownName()
      }
      let score = drinks.reduce(0.0) { $0 + $1.appeal }
      guard score >= TasteProfile.minimumAffinity else { continue }
      scored.append((Bottle(requirement: group.requirement, drinks: drinks.map(\.recipe)), score))
    }
    scored.sort { a, b in
      a.score != b.score ? a.score > b.score : a.bottle.requirement.name < b.bottle.requirement.name
    }
    buyNext = scored.prefix(4).map(\.bottle)
  }

  /// "Bitter · Sweet", a drink's taste in words.
  func words(_ id: RecipeID) -> String? {
    guard let words = tastes[id]?.headline().map(\.displayName), !words.isEmpty else { return nil }
    return words.joined(separator: " · ")
  }
}

/// What Explore is computed from: the bar (its drinks, tastes and near misses) and what was made.
/// Favorites come from the page, so tapping a heart updates it at once.
struct ExploreSource {
  let model: MyBarModel
  let madeDrinks: MadeDrinks?

  @MainActor
  func explore(favorites: Set<RecipeID>) -> Explore {
    Explore(
      model: model,
      signals: TasteSignals.gather(
        made: madeDrinks, favorites: favorites,
        canMake: model.results.canMake.map(\.id)))
  }
}

/// Explore's sections, above the drink grid in the Search tab.
struct ExploreSections: View {
  let explore: Explore
  /// Favorites: the starter row's hearts add to them.
  let favorites: RecipeBook?
  @Environment(ShoppingList.self) private var shoppingList: ShoppingList?
  @Environment(\.edits) private var edits
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// "You'd like" cards zoom into the drink, as Search's do.
  @Namespace private var cardNamespace
  @Environment(\.horizontalSizeClass) private var widthClass

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.section) {
      if widthClass == .regular, !explore.buyNext.isEmpty {
        // What you like, and beside it the bottles that get you more of it.
        HStack(alignment: .top, spacing: 0) {
          yourTaste.frame(maxWidth: .infinity)
          buyNext.frame(maxWidth: .infinity)
        }
      } else {
        yourTaste
      }
      if let favorites, explore.showsStarters(favorites: favorites.ids) { starters }
      if !explore.youdLike.isEmpty { youdLike }
      if widthClass != .regular, !explore.buyNext.isEmpty { buyNext }
    }
  }

  // MARK: Your taste

  private var yourTaste: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      SectionHeader(
        String(localized: "Your taste", comment: "Section on Explore: the taste profile"))
      if let taste = explore.taste {
        TasteBars(taste: taste)
      }
      if !explore.profile.isConfident {
        Text(
          explore.taste == nil
            ? String(localized: "Tap a few drinks you love and we'll learn what you like.")
            : String(localized: "A first guess from your bar. Tap drinks you love to sharpen it.")
        )
        .textStyle(.meta)
        .foregroundStyle(.textSecondary)
      }
    }
    .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
    .accessibilityIdentifier("explore.taste")
  }

  // MARK: Day one

  private var starters: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      SectionHeader(String(localized: "Tap drinks you already love"))
        .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
      ScrollView(.horizontal) {
        HStack(spacing: Theme.Space.s) {
          ForEach(explore.starters) { recipe in
            starter(recipe)
          }
        }
        .padding(.horizontal, Theme.Space.gutter)
      }
      .scrollIndicators(.hidden)
    }
  }

  private func starter(_ recipe: Recipe) -> some View {
    let isLoved = favorites?.contains(recipe.id) == true
    return Button {
      withAnimation(motion) { favorites?.toggle(recipe.id) }
    } label: {
      VStack(spacing: Theme.Space.xs) {
        ArtworkView(.recipeCentered(recipe))
          .frame(width: 64, height: 76)
          .overlay(alignment: .topTrailing) {
            Image(systemName: isLoved ? "heart.fill" : "heart")
              .font(.footnote.weight(.semibold))
              .foregroundStyle(isLoved ? Color.accent : Color.textSecondary)
              .contentTransition(.symbolEffect(.replace))
          }
        Text(recipe.shownName())
          .textStyle(.meta)
          .foregroundStyle(isLoved ? Color.textPrimary : Color.textSecondary)
          .lineLimit(2)
          .multilineTextAlignment(.center)
          .frame(width: 84)
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(recipe.shownName())
    .accessibilityValue(
      isLoved ? String(localized: "Favorite", comment: "VoiceOver value of a favorite drink") : ""
    )
    .accessibilityAddTraits(isLoved ? .isSelected : [])
    .accessibilityHint("Adds it to your favorites")
    .accessibilityIdentifier("explore.love.\(recipe.id)")
  }

  // MARK: You'd like

  private var youdLike: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      SectionHeader(
        String(localized: "You'd like", comment: "Section on Explore: drinks suggested for you")
      )
      .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
      ScrollView(.horizontal) {
        HStack(spacing: Theme.Space.cardGap) {
          ForEach(explore.youdLike) { recipe in
            CardNavigationLink(value: recipe, namespace: cardNamespace) {
              RecipeCard(
                recipe.shownName(), artwork: .recipe(recipe), meta: explore.words(recipe.id)
              )
              .frame(width: 168)
              .cardZoomSource(recipe.id, in: cardNamespace)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("explore.like.\(recipe.id)")
          }
        }
        .padding(.horizontal, Theme.Space.gutter)
      }
      .scrollIndicators(.hidden)
    }
  }

  // MARK: Buy next

  private var buyNext: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      SectionHeader(
        String(localized: "Buy next", comment: "Section on Explore: bottles worth buying next"))
      ForEach(explore.buyNext) { bottle in
        bottleRow(bottle)
      }
    }
    .padding(.horizontal, Theme.Space.gutter + Theme.Space.xs)
  }

  private func bottleRow(_ bottle: Explore.Bottle) -> some View {
    let key = bottle.requirement.purchaseKey
    let isListed = shoppingList?.contains(key) == true
    return HStack(spacing: Theme.Space.m) {
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(bottle.requirement.name)
          .textStyle(.cardTitle)
          .foregroundStyle(.textPrimary)
        Text(Self.unlocks(bottle.drinks.map(\.name)))
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .lineLimit(2)
      }
      Spacer(minLength: Theme.Space.s)
      if let shoppingList {
        Button {
          let name = bottle.requirement.name
          withAnimation(motion) {
            edits.perform(
              isListed
                ? String(localized: "Removed \(name) from your list")
                : String(localized: "Added \(name) to your list")
            ) {
              shoppingList.toggle(key)
            }
          }
        } label: {
          Image(systemName: isListed ? "cart.fill" : "cart.badge.plus")
            .font(.body.weight(.semibold))
            .foregroundStyle(isListed ? Color.accent : Color.textSecondary)
            .frame(width: Theme.Size.control, height: Theme.Size.control)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isListed ? "On your list" : "Add to shopping list")
        .accessibilityIdentifier("explore.shop.\(key.rawValue)")
      }
    }
    .padding(.vertical, Theme.Space.xs)
    .overlay(alignment: .bottom) {
      Rectangle().fill(Color.hairline).frame(height: 0.5)
    }
    .accessibilityElement(children: .combine)
  }

  /// "Unlocks Paloma", "Unlocks Paloma and Americano", "Unlocks Paloma, Americano and 3 more".
  static func unlocks(_ names: [String]) -> String {
    switch names.count {
    case 0: return ""
    case 1, 2:
      return String(
        localized: "Unlocks \(names.formatted(.list(type: .and)))",
        comment: "Under a bottle to buy: the drinks it lets you make")
    default:
      return String(
        localized: "Unlocks \(names[0]), \(names[1]) and \(names.count - 2) more",
        comment: "Under a bottle to buy: two drinks it lets you make, then how many others")
    }
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.snappy, reduceMotion: reduceMotion)
  }
}

/// A taste on the six axes as quiet horizontal bars, the same everywhere: "Your taste", a drink.
/// Never numbers.
struct TasteBars: View {
  let taste: Taste

  var body: some View {
    Grid(alignment: .leading, horizontalSpacing: Theme.Space.m, verticalSpacing: Theme.Space.s) {
      ForEach(TasteAxis.allCases) { axis in
        GridRow {
          Text(axis.displayName)
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
            // On the name alone: on the row, VoiceOver would read every taste twice.
            .accessibilityLabel(axis.displayName)
            .accessibilityValue(Self.spoken(taste[axis]))
          GeometryReader { proxy in
            ZStack(alignment: .leading) {
              Capsule().fill(Color.hairline)
              Capsule().fill(Color.accent)
                .frame(width: max(4, proxy.size.width * taste[axis]))
            }
          }
          .frame(height: 6)
          .accessibilityHidden(true)
        }
      }
    }
  }

  /// The bar in words. "None" only while it's the dot every bar starts from (`max(4, …)` above):
  /// as soon as it shows some length, there's a little.
  static func spoken(_ value: Double) -> String {
    switch value {
    case ..<0.02: String(localized: "None", comment: "VoiceOver value of a taste bar: not at all")
    case ..<0.5: String(localized: "A little", comment: "VoiceOver value of a taste bar")
    case ..<0.84: String(localized: "Clearly", comment: "VoiceOver value of a taste bar")
    default: String(localized: "A lot", comment: "VoiceOver value of a taste bar")
    }
  }
}

/// The recipe page's "Like this, but…" shifts: away from where the drink sits on strength,
/// sweetness, and bitterness (or sourness), in words `TasteQuery` reads.
enum LikeThisBut {
  static func shifts(for taste: Taste) -> [String] {
    var shifts = [taste[.boozy] >= 0.5 ? "lighter" : "stronger"]
    shifts.append(taste[.sweet] >= 0.5 ? "drier" : "sweeter")
    if taste[.bitter] >= 0.5 {
      shifts.append("less bitter")
    } else if taste[.sour] >= 0.5 {
      shifts.append("less sour")
    } else {
      shifts.append("more bitter")
    }
    return shifts
  }
}
