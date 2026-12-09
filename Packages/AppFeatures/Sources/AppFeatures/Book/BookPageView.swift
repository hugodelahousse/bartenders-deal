import RecipeKit
import SwiftUI

public struct BookPageView: View {
  private let recipe: Recipe
  private let page: BookPageText
  private let animatesGlow: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  private static let headingStyle = TextStyle(
    .newYork, 13, .semibold, relativeTo: .footnote, tracking: 0.12, uppercase: true)

  public init(recipe: Recipe, animatesGlow: Bool = true) {
    self.recipe = recipe
    self.page = BookPageText(recipe)
    self.animatesGlow = animatesGlow
  }

  public var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Theme.Space.l) {
        Text(recipe.name)
          .textStyle(.display)
          .foregroundStyle(BookMaterials.paperInk.color)
          .multilineTextAlignment(.center)
          .accessibilityAddTraits(.isHeader)
          .frame(maxWidth: .infinity)

        ArtworkView(.recipe(recipe))
          .frame(maxWidth: 272)
          .frame(height: typeSize.isAccessibilitySize ? 148 : 228)
          .colorEffect(ShaderLibrary.bundle(.module).bookArtworkInk())
          .mask {
            EllipticalGradient(stops: [
              .init(color: .black, location: 0.60), .init(color: .clear, location: 1),
            ])
          }
          .frame(maxWidth: .infinity)
          .accessibilityHidden(true)

        if !page.ingredients.isEmpty {
          VStack(alignment: .leading, spacing: Theme.Space.s) {
            heading("Ingredients")
            Text(page.ingredients.joined(separator: " · "))
              .font(.system(.callout, design: .serif))
              .foregroundStyle(BookMaterials.paperInk.color)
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
    .background { BookMaterials.surface(.pagePaper).ignoresSafeArea() }
  }

  private func heading(_ title: LocalizedStringKey) -> some View {
    Text(title)
      .textStyle(Self.headingStyle)
      .foregroundStyle(BookMaterials.paperMutedInk.color)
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
        .font(.system(.body, design: .serif))
        .foregroundStyle(BookMaterials.paperInk.color)
        .textRenderer(IngredientGlowRenderer(shimmer: shimmer))
        .accessibilityLabel(Text(verbatim: step.map(\.text).joined()))
      }
    }
  }
}
