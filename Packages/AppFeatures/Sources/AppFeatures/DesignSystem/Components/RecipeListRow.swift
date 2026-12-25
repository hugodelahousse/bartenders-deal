import RecipeKit
import SwiftUI

/// Shared layout for the Recipes list and the drafts from a menu photo.
struct RecipeListRow<Accessory: View>: View {
  let recipe: Recipe
  let line: (text: Text, spoken: String)
  var isFavorite = false
  var namespace: Namespace.ID?
  @ViewBuilder var accessory: () -> Accessory

  var body: some View {
    HStack(spacing: Theme.Space.m) {
      artwork.accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Theme.Space.xxs) {
        HStack(alignment: .center, spacing: Theme.Space.xs) {
          Text(recipe.shownName())
            .textStyle(.cardTitle)
            .foregroundStyle(.textPrimary)
          if isFavorite { FavoriteGlyph() }
        }
        line.text
          .textStyle(.meta)
          .foregroundStyle(.textSecondary)
          .lineLimit(2)
          .accessibilityLabel(line.spoken)
      }
      .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
      Spacer(minLength: Theme.Space.s)
      accessory()
    }
    .padding(.horizontal, Theme.Space.xs)
    .contentShape(.rect)
  }

  @ViewBuilder private var artwork: some View {
    let image = ArtworkView(.recipeCentered(recipe))
      .frame(width: 48, height: 56)
      .clipShape(.rect(cornerRadius: Theme.Space.s))
    if let namespace {
      image.matchedTransitionSource(id: recipe.id, in: namespace) {
        $0.clipShape(.rect(cornerRadius: Theme.Space.s))
      }
    } else {
      image
    }
  }
}

extension RecipeListRow where Accessory == EmptyView {
  /// A row with nothing on its trailing edge (the Recipes list).
  init(
    recipe: Recipe, line: (text: Text, spoken: String), isFavorite: Bool = false,
    namespace: Namespace.ID? = nil
  ) {
    self.init(
      recipe: recipe, line: line, isFavorite: isFavorite, namespace: namespace,
      accessory: { EmptyView() })
  }
}
