import CatalogKit
import RecipeKit
import SwiftUI

/// "What can I make right now?", journey 1 in `docs/user-journeys.md`: the first screen.
///
/// - Can make, best first: nearest to what you like (the taste model, learned from what you made,
///   saved and your bar), then the quicker drink.
/// - With substitutes: the drinks a stand-in makes possible, the swap in words.
/// - One ingredient away, grouped by what you'd buy, adding to the shopping list.
/// - Moods narrow all three. Drinks further away belong to browsing (Search), not here.
struct RecipesView: View {
  let recipes: [Recipe]
  let model: MyBarModel
  var isSelected = true
  /// What you made and how it went, for the ranking; `nil` in routes and previews.
  var madeDrinks: MadeDrinks?

  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?
  @Environment(ShoppingList.self) private var shoppingList: ShoppingList?
  @Environment(\.recipeBook) private var book
  @State private var mood: Mood = .any
  @State private var expanded: Set<IngredientKey> = []
  @Environment(AppNavigator.self) private var navigator: AppNavigator?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var cardNamespace
  @State private var path = NavigationPath()
  @State private var creatingRecipe = false
  @State private var isManagingBars = false

  var body: some View {
    NavigationStack(path: $path) {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: Theme.Space.s) {
          header
          moods
          makeable
          substitutes
          oneAway
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.top, Theme.Space.s)
        .padding(.bottom, Theme.Space.section)
      }
      .background(Color.dsBackground)
      .toolbar(.hidden, for: .navigationBar)
      .catalogRecipeDestinations(recipes: recipes)
    }
    .onChange(of: isSelected ? navigator?.pending : nil, initial: true) { _, pending in
      guard case .recipe(let id) = pending else { return }
      if let recipe = recipes.first(where: { $0.id == id }) {
        path = NavigationPath([recipe])
      }
      navigator?.pending = nil
    }
    .sheet(isPresented: $isManagingBars) {
      NavigationStack { BarsView(model: model) }
        .presentationDetents([.medium, .large])
        .lowLightTheme()
    }
    .sheet(isPresented: $creatingRecipe) {
      FreeformRecipeView(recipes: recipes) { saved in path.append(saved) }
        .lowLightTheme()
    }
  }

  // MARK: Header

  /// "Recipes", the bar in a line (its name switches bars), and one quiet menu for the rest (new
  /// recipe, art style).
  private var header: some View {
    VStack(alignment: .leading, spacing: Theme.Space.xs) {
      HStack {
        Text("Recipes")
          .textStyle(.display)
          .accessibilityAddTraits(.isHeader)
        Spacer()
        Menu {
          if library != nil {
            Button("New recipe", systemImage: "plus") { creatingRecipe = true }
          }
          Menu("Art style", systemImage: "paintpalette") { ArtStylePicker() }
        } label: {
          GlassIconLabel(systemImage: "ellipsis")
        }
        .accessibilityLabel("More")
        .accessibilityIdentifier("recipes.more")
      }
      HStack(spacing: 0) {
        BarMenu(bars: model.bars) {
          isManagingBars = true
        } label: {
          HStack(spacing: Theme.Space.xxs) {
            Text(model.bars.current.name)
            Image(systemName: "chevron.down")
              .font(.caption2.weight(.semibold))
              .foregroundStyle(.textSecondary)
          }
          .foregroundStyle(.textPrimary)
          .contentShape(Rectangle())
        }
        Text(summary)
          .foregroundStyle(.textSecondary)
          .contentTransition(.numericText())
          .accessibilityLabel(String(summary.dropFirst(3)))
      }
      .textStyle(.meta)
    }
    .padding(.horizontal, Theme.Space.xs)
    .padding(.bottom, Theme.Space.m)
  }

  /// " · 15 ingredients · can make 14", after the bar's name.
  private var summary: String {
    let count = model.bar.count
    guard count > 0 else { return " · nothing in it yet" }
    let drinks = model.results.canMake.count
    return " · \(count) \(count == 1 ? "ingredient" : "ingredients") · can make \(drinks)"
  }

  // MARK: Moods

  /// One tap narrows every section to a mood. Words people use, read from the taste model.
  enum Mood: String, CaseIterable, Identifiable {
    case any = "Any"
    case bitter = "Bitter"
    case sour = "Sour"
    case fruity = "Fruity"
    case light = "Light"
    case strong = "Strong"
    case quick = "Quick"

    var id: Self { self }

    func admits(_ recipe: Recipe, taste: Taste?) -> Bool {
      switch self {
      case .any: true
      case .bitter: (taste?[.bitter] ?? 0) >= Self.threshold
      case .sour: (taste?[.sour] ?? 0) >= Self.threshold
      case .fruity: (taste?[.fruity] ?? 0) >= Self.threshold
      case .light: recipe.tags.strength == .light
      case .strong: recipe.tags.strength == .strong
      case .quick: Effort.minutes(recipe) <= 2
      }
    }

    static let threshold = 0.45
  }

  private var moods: some View {
    ScrollView(.horizontal) {
      HStack(spacing: Theme.Space.s) {
        ForEach(Mood.allCases) { mood in
          TagChip(mood.rawValue, isSelected: self.mood == mood) {
            withAnimation(motion) { self.mood = self.mood == mood ? .any : mood }
          }
          .accessibilityIdentifier("recipes.mood.\(mood.rawValue.lowercased())")
        }
      }
      .padding(.horizontal, Theme.Space.gutter)
    }
    .scrollIndicators(.hidden)
    .padding(.horizontal, -Theme.Space.gutter)
    .padding(.bottom, Theme.Space.m)
  }

  private func filtered(_ matches: [BarMatch]) -> [BarMatch] {
    guard mood != .any else { return matches }
    let tastes = model.tastes
    return matches.filter { mood.admits($0.recipe, taste: tastes[$0.id]) }
  }

  // MARK: Sections

  /// Signals the ranking learns from: what was made and how it went, the book, the bar.
  private var signals: [String: [TasteProfile.Signal]] {
    TasteSignals.gather(
      made: madeDrinks, saved: book?.entries.map(\.recipeID) ?? [], loved: [],
      canMake: model.results.canMake.map(\.id))
  }

  private var makeable: some View {
    let all = model.results.canMake
    let matches = filtered(model.ranked(all, signals: signals))
    return Section {
      ForEach(matches) { match in row(match) }
    } header: {
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        SectionHeader("Can make", detail: matches.isEmpty ? nil : "\(matches.count)")
        if all.isEmpty {
          Text("Nothing yet. Add what you own in Ingredients.")
            .textStyle(.body)
            .foregroundStyle(.textSecondary)
        } else if matches.isEmpty {
          Text("Nothing \(mood.rawValue.lowercased()) on hand.")
            .textStyle(.body)
            .foregroundStyle(.textSecondary)
        }
      }
      .padding(.horizontal, Theme.Space.xs)
    }
  }

  /// Drinks the bar covers with stand-ins, best fit first. Hidden when there are none.
  @ViewBuilder private var substitutes: some View {
    let matches = filtered(model.results.withSubstitutes)
    if !matches.isEmpty {
      Section {
        ForEach(matches) { match in row(match) }
      } header: {
        SectionHeader("With substitutes", detail: "\(matches.count)")
          .padding(.horizontal, Theme.Space.xs)
          .padding(.top, Theme.Space.xxl)
      }
    }
  }

  /// "One ingredient away", grouped by what you'd buy, most drinks first. A group opens to its
  /// drinks; the cart adds the bottle to the shopping list, never to the bar.
  @ViewBuilder private var oneAway: some View {
    let groups = Self.groups(filtered(model.results.missingOne))
    if !groups.isEmpty {
      Section {
        ForEach(groups, id: \.requirement) { group in
          unlockRow(group.requirement, group.matches)
          if expanded.contains(group.requirement.purchaseKey) {
            ForEach(group.matches) { match in row(match, showsMissing: false) }
          }
        }
      } header: {
        SectionHeader("One ingredient away")
          .padding(.horizontal, Theme.Space.xs)
          .padding(.top, Theme.Space.xxl)
      }
    }
  }

  static func groups(_ matches: [BarMatch]) -> [(requirement: BarRequirement, matches: [BarMatch])]
  {
    var order: [IngredientKey] = []
    var groups: [IngredientKey: (BarRequirement, [BarMatch])] = [:]
    for match in matches {
      let requirement = match.missing[0]
      let key = requirement.purchaseKey
      if groups[key] == nil { order.append(key) }
      groups[key, default: (requirement, [])].1.append(match)
    }
    return order.compactMap { groups[$0] }
      .sorted {
        $0.1.count != $1.1.count ? $0.1.count > $1.1.count : $0.0.name < $1.0.name
      }
      .map { ($0.0, $0.1) }
  }

  private func unlockRow(_ requirement: BarRequirement, _ matches: [BarMatch]) -> some View {
    let key = requirement.purchaseKey
    let name = model.name(key)
    let isExpanded = expanded.contains(key)
    let onList = shoppingList?.contains(key) ?? false
    return HStack(spacing: Theme.Space.m) {
      Button {
        withAnimation(motion) {
          if isExpanded { expanded.remove(key) } else { expanded.insert(key) }
        }
      } label: {
        HStack(spacing: Theme.Space.m) {
          VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(name).textStyle(.ingredient).foregroundStyle(.textPrimary)
            Text(matches.map(\.recipe.name).joined(separator: ", "))
              .textStyle(.meta)
              .foregroundStyle(.textSecondary)
              .lineLimit(isExpanded ? nil : 1)
          }
          Spacer(minLength: Theme.Space.s)
          Text("+\(matches.count)")
            .textStyle(.quantity)
            .foregroundStyle(.accent)
            .monospacedDigit()
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(
        "\(name): makes \(matches.count) more \(matches.count == 1 ? "drink" : "drinks"), \(matches.map(\.recipe.name).joined(separator: ", "))"
      )
      .accessibilityHint(isExpanded ? "Hides the drinks" : "Shows the drinks")
      .accessibilityIdentifier("recipes.unlock.\(key.rawValue)")
      if let shoppingList {
        GlassIconButton(
          onList ? "Remove \(name) from the shopping list" : "Add \(name) to the shopping list",
          systemImage: onList ? "cart.fill" : "cart.badge.plus", size: 36
        ) {
          withAnimation(motion) { shoppingList.toggle(key) }
        }
        .accessibilityIdentifier("recipes.shop.\(key.rawValue)")
      }
    }
    .padding(.horizontal, Theme.Space.xs)
    .padding(.vertical, Theme.Space.s)
    .overlay(alignment: .bottom) {
      Rectangle().fill(Color.hairline).frame(height: 0.5)
    }
    .sensoryFeedback(.selection, trigger: onList)
  }

  // MARK: Rows

  /// A drink: name, one line (how it's made, how long, what it tastes of; or its stand-ins), and
  /// its strength.
  private func row(_ match: BarMatch, showsMissing: Bool = true) -> some View {
    CardNavigationLink(value: match.recipe, namespace: cardNamespace) {
      HStack(spacing: Theme.Space.m) {
        ArtworkView(.recipeCentered(match.recipe))
          .frame(width: 48, height: 56)
          .clipShape(.rect(cornerRadius: Theme.Space.s))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
          Text(match.recipe.name)
            .textStyle(.cardTitle)
            .foregroundStyle(.textPrimary)
          let line = line(match, showsMissing: showsMissing)
          line.text
            .textStyle(.meta)
            .foregroundStyle(.textSecondary)
            .lineLimit(2)
            .accessibilityLabel(line.spoken)
        }
        Spacer(minLength: Theme.Space.s)
        StrengthMeter(strength: match.recipe.tags.strength)
      }
      .padding(.horizontal, Theme.Space.xs)
      .padding(.vertical, Theme.Space.xs)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("recipes.row.\(match.id)")
    .overlay(alignment: .bottom) {
      Rectangle().fill(Color.hairline).frame(height: 0.5)
    }
  }

  /// "Stirred · 3 min · Bitter · Boozy", the stand-ins ("⇆ Bourbon for rye whiskey"), or what's
  /// missing.
  private func line(_ match: BarMatch, showsMissing: Bool) -> (text: Text, spoken: String) {
    switch match.tier {
    case .substitutes:
      let swaps = CoverageText.swaps(in: match)
      if let text = CoverageText.swapsText(swaps) { return (text, CoverageText.spokenSwaps(swaps)) }
    case .missing where showsMissing:
      let text = "Missing: \(match.missing.map(\.name).joined(separator: ", "))"
      return (Text(text), text)
    default:
      break
    }
    let recipe = match.recipe
    let taste = model.tastes[recipe.id]?.headline().map(\.title) ?? []
    let text =
      ([RecipeFormatting.participle(recipe.technique), "\(Effort.minutes(recipe)) min"] + taste)
      .joined(separator: " · ")
    return (Text(text), text)
  }

  private var motion: Animation {
    Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
  }
}
