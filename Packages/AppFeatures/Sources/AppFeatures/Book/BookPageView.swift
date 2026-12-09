import RecipeKit
import SwiftUI

public struct BookPageView: View {
  enum Surface {
    case lowLight, paper
  }

  private let recipe: Recipe
  private let page: BookPageText
  private let animatesGlow: Bool
  private let surface: Surface
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize

  public init(recipe: Recipe, animatesGlow: Bool = true) {
    self.init(recipe: recipe, animatesGlow: animatesGlow, surface: .lowLight)
  }

  init(recipe: Recipe, animatesGlow: Bool, surface: Surface) {
    self.recipe = recipe
    self.page = BookPageText(recipe)
    self.animatesGlow = animatesGlow
    self.surface = surface
  }

  private var onPaper: Bool { surface == .paper }
  private var primaryInk: Color {
    onPaper ? Color(red: 0.19, green: 0.11, blue: 0.07) : Theme.Colors.textPrimary.color
  }
  private var secondaryInk: Color {
    onPaper ? Color(red: 0.39, green: 0.20, blue: 0.10) : Theme.Colors.textSecondary.color
  }

  public var body: some View {
    if onPaper {
      pageContent
    } else {
      ScrollView { pageContent }
        .background { Color.dsSurface.ignoresSafeArea() }
    }
  }

  private var pageContent: some View {
    VStack(alignment: .leading, spacing: onPaper ? Theme.Space.l : Theme.Space.xxl) {
      Text(recipe.name)
        .textStyle(.display)
        .foregroundStyle(primaryInk)
        .multilineTextAlignment(.center)
        .accessibilityAddTraits(.isHeader)
        .frame(maxWidth: .infinity)

      let artHeight: CGFloat = typeSize.isAccessibilitySize ? 148 : (onPaper ? 160 : 228)
      ArtworkView(.recipe(recipe))
        .frame(maxWidth: 272)
        .frame(height: artHeight)
        .mask {
          RadialGradient(
            stops: [.init(color: .black, location: 0.66), .init(color: .clear, location: 1)],
            center: .center, startRadius: 0, endRadius: artHeight / 2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)

      if onPaper, !recipe.summary.isEmpty {
        HStack(alignment: .top, spacing: Theme.Space.xs) {
          Text(recipe.summary.prefix(1)).textStyle(.displayLarge).foregroundStyle(secondaryInk)
          Text(recipe.summary.dropFirst()).textStyle(.lede).foregroundStyle(primaryInk)
            .padding(.top, Theme.Space.xs)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(recipe.summary)
      }

      if !page.ingredients.isEmpty {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
          heading("Ingredients")
          Text(page.ingredients.joined(separator: " · "))
            .textStyle(.meta)
            .foregroundStyle(primaryInk)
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
    .padding(.horizontal, onPaper ? 37 : Theme.Space.xxl)
    .padding(.vertical, onPaper ? 36 : Theme.Space.xxxl)
    .frame(maxWidth: .infinity)
  }

  private func heading(_ title: LocalizedStringKey) -> some View {
    Text(title)
      .textStyle(.eyebrow)
      .foregroundStyle(secondaryInk)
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
            ? word.foregroundStyle(onPaper ? secondaryInk : Theme.Colors.accent.color)
              .customAttribute(IngredientGlow()) : word
          return Text("\(text)\(styled)")
        }
        .textStyle(.body)
        .foregroundStyle(primaryInk)
        .textRenderer(IngredientGlowRenderer(shimmer: shimmer))
        .accessibilityLabel(Text(verbatim: step.map(\.text).joined()))
      }
    }
  }
}
