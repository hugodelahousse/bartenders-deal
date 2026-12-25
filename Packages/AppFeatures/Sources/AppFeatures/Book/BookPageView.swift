import RecipeKit
import SwiftUI

public struct BookPageView: View {
  private let recipe: Recipe
  private let page: BookPageText
  private let animatesGlow: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize

  public init(recipe: Recipe, animatesGlow: Bool = true) {
    self.recipe = recipe
    self.page = BookPageText(recipe)
    self.animatesGlow = animatesGlow
  }

  public var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.xxl) {
        Text(recipe.shownName())
          .textStyle(.display)
          .foregroundStyle(.textPrimary)
          .multilineTextAlignment(.center)
          .accessibilityAddTraits(.isHeader)
          .frame(maxWidth: .infinity)

        ArtworkView(.recipeCentered(recipe))
          .frame(maxWidth: 272)
          .frame(height: typeSize.isAccessibilitySize ? 148 : 228)
          .mask {
            RadialGradient(
              stops: [.init(color: .black, location: 0.66), .init(color: .clear, location: 1)],
              center: .center, startRadius: 0, endRadius: typeSize.isAccessibilitySize ? 74 : 114)
          }
          .frame(maxWidth: .infinity)
          .accessibilityHidden(true)

        if !page.ingredients.isEmpty {
          VStack(alignment: .leading, spacing: Theme.Space.s) {
            heading("Ingredients")
            Text(page.ingredients.joined(separator: " · "))
              .textStyle(.meta)
              .foregroundStyle(.textPrimary)
              .accessibilityLabel(Text(page.ingredients.joined(separator: ", ")))
          }
        }

        if !page.steps.isEmpty {
          VStack(alignment: .leading, spacing: Theme.Space.m) {
            heading("Method")
            if animatesGlow && !reduceMotion {
              TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
                let phase =
                  timeline.date.timeIntervalSinceReferenceDate
                  .truncatingRemainder(dividingBy: 8) / 8
                method(shimmer: phase)
              }
            } else {
              method(shimmer: nil)
            }
          }
        }
      }
      .padding(.horizontal, Theme.Space.xxl)
      .padding(.vertical, Theme.Space.xxxl)
      .frame(maxWidth: .infinity)
    }
    .background { pageSurface.ignoresSafeArea() }
  }

  private var pageSurface: some View { Color.dsSurface }

  private func heading(_ title: LocalizedStringKey) -> some View {
    Text(title)
      .textStyle(.eyebrow)
      .foregroundStyle(.textSecondary)
      .accessibilityAddTraits(.isHeader)
  }

  private func method(shimmer: Double?) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      ForEach(page.steps.indices, id: \.self) { index in
        let step = page.steps[index]
        step.reduce(Text(verbatim: "")) { text, run in
          let word = Text(verbatim: run.text)
          let styled =
            run.glows
            ? word.foregroundStyle(.accent).customAttribute(IngredientGlow()) : word
          return Text("\(text)\(styled)")
        }
        .textStyle(.body)
        .foregroundStyle(.textPrimary)
        .textRenderer(IngredientGlowRenderer(shimmer: shimmer))
        .accessibilityLabel(Text(verbatim: step.map(\.text).joined()))
      }
    }
  }
}
