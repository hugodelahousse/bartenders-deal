import RecipeKit
import SwiftUI

struct RecipesView: View {
  private struct MissingGroup {
    let title: String
    let matches: [BarMatch]
  }

  let recipes: [Recipe]
  let model: MyBarModel
  var isSelected = true

  @Environment(RecipeLibrary.self) private var library: RecipeLibrary?
  @Environment(AppNavigator.self) private var navigator: AppNavigator?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var cardNamespace
  @State private var path = NavigationPath()
  @State private var creatingRecipe = false

  var body: some View {
    NavigationStack(path: $path) {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: Theme.Space.s) {
          header
          makeable
          substitutes
          missing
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
    .sheet(isPresented: $creatingRecipe) {
      FreeformRecipeView(recipes: recipes) { saved in path.append(saved) }
        .lowLightTheme()
    }
  }

  private var header: some View {
    HStack {
      Text("Recipes")
        .textStyle(.display)
        .accessibilityAddTraits(.isHeader)
      Spacer()
      ArtStyleMenu()
        .accessibilityIdentifier("recipes.art-style")
      if library != nil {
        GlassIconButton("New recipe", systemImage: "plus") { creatingRecipe = true }
      }
    }
    .padding(.horizontal, Theme.Space.xs)
    .padding(.bottom, Theme.Space.m)
  }

  private var makeable: some View {
    let matches = model.results.canMake
    return Section {
      ForEach(matches) { match in row(match) }
    } header: {
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        SectionHeader("Can make", detail: countLabel(matches.count))
        if matches.isEmpty {
          Text("Nothing yet. Add what you own in Ingredients.")
            .textStyle(.body)
            .foregroundStyle(.textSecondary)
        }
      }
      .padding(.horizontal, Theme.Space.xs)
    }
  }

  /// Drinks the bar covers with stand-ins, best score first. Hidden when there are none.
  @ViewBuilder private var substitutes: some View {
    let matches = model.results.withSubstitutes
    if !matches.isEmpty {
      Section {
        ForEach(matches) { match in row(match) }
      } header: {
        SectionHeader("With substitutes", detail: countLabel(matches.count))
          .padding(.horizontal, Theme.Space.xs)
          .padding(.top, Theme.Space.l)
      }
    }
  }

  private var missing: some View {
    let results = model.results
    let groups = [
      MissingGroup(title: "1 missing", matches: results.missingOne),
      MissingGroup(title: "2 missing", matches: results.missingTwo),
      MissingGroup(title: "3+ missing", matches: results.missingThreeOrMore),
    ].filter { !$0.matches.isEmpty }
    return ForEach(groups, id: \.title) { group in
      let first = group.title == groups.first?.title
      Section {
        ForEach(group.matches) { match in row(match) }
      } header: {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
          if first { SectionHeader("Missing ingredients") }
          HStack {
            Text(group.title)
              .textStyle(.label)
              .foregroundStyle(.accent)
            Spacer()
            Text(countLabel(group.matches.count))
              .textStyle(.meta)
              .foregroundStyle(.textSecondary)
          }
          .accessibilityElement(children: .combine)
          .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, Theme.Space.xs)
        .padding(.top, first ? Theme.Space.l : Theme.Space.s)
      }
    }
  }

  private func row(_ match: BarMatch) -> some View {
    let swaps = match.tier.canMake && !match.canMake ? CoverageText.swaps(in: match) : []
    // (shown, spoken): stand-ins read as "Bourbon ⇄ Rye whiskey", spoken in words.
    let meta: (Text, String)? =
      switch match.tier {
      case .makeable:
        match.missingExtras.first.map {
          let text = "No \($0.line.lowercased())"
          return (Text(text), text)
        }
      case .substitutes:
        CoverageText.swapsText(swaps).map { ($0, CoverageText.spokenSwaps(swaps)) }
      case .missing:
        {
          let text = "Missing: \(match.missing.map(\.name).joined(separator: ", "))"
          return (Text(text), text)
        }()
      }
    return HStack(spacing: Theme.Space.s) {
      CardNavigationLink(value: match.recipe, namespace: cardNamespace) {
        HStack(spacing: Theme.Space.m) {
          ArtworkView(.recipeCentered(match.recipe))
            .frame(width: 52, height: 60)
            .clipShape(.rect(cornerRadius: Theme.Space.s))
            .accessibilityHidden(true)
          VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(match.recipe.name)
              .textStyle(.cardTitle)
              .foregroundStyle(.textPrimary)
            if let meta {
              meta.0
                .textStyle(.meta)
                .foregroundStyle(.textSecondary)
                .accessibilityLabel(meta.1)
            }
          }
          .accessibilityElement(children: .combine)
          Spacer(minLength: Theme.Space.xs)
          Image(systemName: "chevron.right")
            .imageScale(.small)
            .foregroundStyle(Color.textSecondary)
            .accessibilityHidden(true)
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("recipes.row.\(match.id)")
      if match.missing.count == 1, let ingredient = match.missing.first {
        GlassIconButton("Add \(ingredient.name) to your bar", systemImage: "plus", size: 36) {
          withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
            model.add(ingredient)
          }
        }
      }
    }
    .padding(.horizontal, Theme.Space.xs)
    .padding(.bottom, Theme.Space.xs)
    .overlay(alignment: .bottom) {
      Rectangle().fill(Color.hairline).frame(height: 0.5)
    }
  }

  private func countLabel(_ count: Int) -> String {
    "\(count) \(count == 1 ? "drink" : "drinks")"
  }
}
