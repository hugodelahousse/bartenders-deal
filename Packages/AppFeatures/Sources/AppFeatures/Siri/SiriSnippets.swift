import AppIntents
import CatalogKit
import RecipeKit
import SwiftUI

// What Siri shows under its spoken answer. Snippets paint their own dark card (the app's palette is
// dark only), and their buttons run intents: a row opens the recipe, "Make it" starts making it.

/// "What can I make?": the bar, the drinks it makes (or makes with substitutes, or the ones one
/// ingredient away).
struct WhatCanIMakeSnippet: View {
  let answer: SiriAnswers.WhatCanIMake
  /// "🏠 Home".
  let barTitle: String

  var body: some View {
    SnippetCard {
      VStack(alignment: .leading, spacing: Theme.Space.m) {
        Text(eyebrow).textStyle(.eyebrow).foregroundStyle(.accent)
        if !answer.canMake.isEmpty {
          rows(answer.canMake.prefix(Self.shown).map { ($0, RecipeFormatting.subtitle($0)) })
          more(answer.canMake.count)
        } else if !answer.withSubstitutes.isEmpty {
          Text("With substitutes").textStyle(.cardTitle).foregroundStyle(.textPrimary)
          rows(
            answer.withSubstitutes.prefix(Self.shown).map { ($0, RecipeFormatting.subtitle($0)) })
          more(answer.withSubstitutes.count)
        } else if !answer.missingOne.isEmpty {
          Text("One ingredient away").textStyle(.cardTitle).foregroundStyle(.textPrimary)
          rows(
            answer.missingOne.prefix(Self.shown).map {
              (
                $0.recipe,
                String(
                  localized: "Needs \($0.missing)",
                  comment: "Siri snippet row: the one ingredient a drink lacks")
              )
            })
          more(answer.missingOne.count)
        } else {
          Text("Nothing to make yet").textStyle(.cardTitle).foregroundStyle(.textPrimary)
          Text("Add a few bottles in Ingredients.").textStyle(.meta).foregroundStyle(.textSecondary)
        }
      }
    }
  }

  private static let shown = SiriAnswers.WhatCanIMake.shownCount

  private var eyebrow: String {
    let count = answer.canMake.count
    return String(
      localized: "\(barTitle) · \(count) drinks",
      comment: "Siri snippet eyebrow: the bar, then how many drinks it makes")
  }

  private func rows(_ items: [(Recipe, String)]) -> some View {
    VStack(spacing: 0) {
      ForEach(Array(items.enumerated()), id: \.element.0.id) { index, item in
        Button(intent: OpenRecipeIntent(target: RecipeEntity(item.0))) {
          SnippetRecipeRow(recipe: item.0, detail: item.1, showsDivider: index < items.count - 1)
        }
        .buttonStyle(.plain)
      }
    }
  }

  @ViewBuilder private func more(_ total: Int) -> some View {
    if total > Self.shown {
      Text("+ \(total - Self.shown) more").textStyle(.meta).foregroundStyle(.textTertiary)
    }
  }
}

/// "How do I make a Negroni?": ingredients with quantities, and a Make it button.
struct HowToSnippet: View {
  let recipe: Recipe
  let volumeUnit: VolumeUnit

  var body: some View {
    SnippetCard {
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        HStack(alignment: .center, spacing: Theme.Space.m) {
          SnippetThumbnail(recipe: recipe)
          VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(eyebrow).textStyle(.eyebrow).foregroundStyle(.accent)
            Text(recipe.shownName()).textStyle(.title2).foregroundStyle(.textPrimary)
          }
        }
        VStack(spacing: 0) {
          let quantities = RecipeQuantities(recipe, volumeUnit: volumeUnit)
          let lines = recipe.mixIngredients
          ForEach(Array(lines.enumerated()), id: \.offset) { index, ingredient in
            let q = quantities[ingredient]
            IngredientRow(
              ingredient.shownName(), quantity: q.quantity, unit: q.unit,
              note: q.topUpGuide.map {
                String(
                  localized: "About \($0)",
                  comment: "Note on an ingredient poured to fill the glass: roughly how much")
              },
              showsDivider: index < lines.count - 1)
          }
        }
        Button(intent: StartMakingIntent(recipe: RecipeEntity(recipe))) {
          Label("Make it", systemImage: "wineglass")
        }
        .buttonStyle(.primaryAction)
        .padding(.top, Theme.Space.s)
      }
    }
  }

  private var eyebrow: String {
    "\(RecipeFormatting.participle(recipe.technique)) · \(RecipeFormatting.name(recipe.glass))"
  }
}

/// A drink row: art, name, one line of detail.
private struct SnippetRecipeRow: View {
  let recipe: Recipe
  let detail: String
  let showsDivider: Bool

  var body: some View {
    HStack(spacing: Theme.Space.m) {
      SnippetThumbnail(recipe: recipe, size: 40)
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        Text(recipe.shownName()).textStyle(.ingredient).foregroundStyle(.textPrimary)
        Text(detail).textStyle(.meta).foregroundStyle(.textSecondary)
      }
      Spacer(minLength: 0)
      Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
        .foregroundStyle(.textTertiary)
    }
    .padding(.vertical, Theme.Space.s)
    .contentShape(.rect)
    .overlay(alignment: .bottom) {
      if showsDivider { Rectangle().fill(Color.hairline).frame(height: 0.5) }
    }
    .accessibilityElement(children: .combine)
  }
}

private struct SnippetThumbnail: View {
  let recipe: Recipe
  var size: CGFloat = 56

  var body: some View {
    ArtworkView(.recipeCentered(recipe))
      .frame(width: size, height: size)
      .clipShape(.rect(cornerRadius: size / 4))
      .accessibilityHidden(true)
  }
}

/// The dark card every snippet sits in.
private struct SnippetCard<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    content
      .padding(Theme.Space.l)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color.dsBackground, in: .rect(cornerRadius: Theme.Radius.surface))
      .environment(\.colorScheme, .dark)
  }
}

#if DEBUG || AUTOMATION
/// A snippet as Siri shows it, for routes: on the system's dimmed backdrop, near the top.
struct SiriSnippetRoute<Snippet: View>: View {
  @ViewBuilder let snippet: Snippet

  var body: some View {
    VStack(spacing: Theme.Space.m) {
      snippet
      Spacer(minLength: 0)
    }
    .padding(.horizontal, Theme.Space.s)
    .padding(.top, Theme.Space.l)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(white: 0.16))
  }
}

extension SiriAnswers.WhatCanIMake {
  /// Route fixture: `bar` against the IBA seed.
  @MainActor
  static func fixture(_ barName: String, _ bar: Set<IngredientKey>) -> Self {
    .init(barName: barName, recipes: Fixtures.library.recipes, bar: bar)
  }
}
#endif
