import CocktailPlates
import RecipeKit
import SwiftUI

/// Recipe card: frameless artwork with the name set on it.
///
/// - `.hero`: full-width feature card (title + meta, optional trailing accessory such as a
///   favorite button).
/// - `.compact`: half-width grid card (eyebrow + title).
///
/// All text sits at the bottom on a `legibilityScrim`, so the card works with any artwork.
/// Wrap it in a `NavigationLink` or `Button` to make it tappable; the card adds no tap handling.
public struct RecipeCard<Accessory: View>: View {
  public enum Size: Sendable { case hero, compact }

  let artwork: Artwork
  let title: String
  var eyebrow: String?
  var meta: String?
  let size: Size
  let accessory: Accessory

  public init(
    _ title: String, artwork: Artwork, size: Size = .compact, eyebrow: String? = nil,
    meta: String? = nil, @ViewBuilder accessory: () -> Accessory
  ) {
    self.title = title
    self.artwork = artwork
    self.size = size
    self.eyebrow = eyebrow
    self.meta = meta
    self.accessory = accessory()
  }

  public var body: some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    // The card is at least `height` tall and grows when large Dynamic Type needs the room.
    HStack(alignment: .bottom, spacing: Theme.Space.m) {
      text.frame(maxWidth: .infinity, alignment: .leading)
      accessory
    }
    .padding(.horizontal, size == .hero ? 18 : 14)
    .padding(.bottom, size == .hero ? Theme.Space.l : Theme.Space.m)
    .padding(.top, Theme.Space.m)
    .legibilityScrim(fade: size == .hero ? 140 : 72)
    .frame(maxWidth: .infinity, minHeight: height, alignment: .bottom)
    .background { ArtworkView(artwork) }
    .clipShape(shape)
    .contentShape(shape)
  }

  private var text: some View {
    VStack(alignment: .leading, spacing: size == .hero ? 6 : Theme.Space.xs) {
      if let eyebrow {
        Text(eyebrow).textStyle(.eyebrow).foregroundStyle(.accent)
      }
      Text(title)
        .textStyle(size == .hero ? .title : .cardTitle)
        .foregroundStyle(.textPrimary)
        .lineLimit(size == .hero ? 2 : 4)
        .minimumScaleFactor(0.8)
      if let meta {
        Text(meta).textStyle(.meta).foregroundStyle(.textSecondary).lineLimit(2)
      }
    }
    .textOnArt()
    .accessibilityElement(children: .combine)
  }

  private var height: CGFloat {
    size == .hero ? Theme.Size.heroCardHeight : Theme.Size.compactCardHeight
  }

  private var radius: CGFloat {
    size == .hero ? Theme.Radius.heroCard : Theme.Radius.compactCard
  }
}

extension RecipeCard where Accessory == EmptyView {
  public init(
    _ title: String, artwork: Artwork, size: Size = .compact, eyebrow: String? = nil,
    meta: String? = nil
  ) {
    self.init(
      title, artwork: artwork, size: size, eyebrow: eyebrow, meta: meta
    ) { EmptyView() }
  }
}

/// Top of the recipe detail: full-bleed artwork that fades into the page, with eyebrow, name
/// and description set over its lower edge (a plate's drink: over its foot). Put it at the top of a `ScrollView` that
/// `.ignoresSafeArea(edges: .top)`.
public struct RecipeHeader: View {
  let artwork: Artwork
  let title: String
  var eyebrow: String?
  /// The drink's other names, quietly under the title ("Also called Papa Doble").
  var alsoCalled: String?
  var description: String?

  /// How far the text block rides up onto the artwork: a plate's drink stands in the top of its
  /// hero (`PlateSlot.hero`), and the name is set over the foot of the glass.
  static let plateOverlap: CGFloat = 250

  /// Where the text block starts, from the top of the header: the page shows the name in the
  /// navigation bar once it has scrolled under it.
  @MainActor static var textTop: CGFloat {
    Theme.Size.detailHeroHeight - plateOverlap
  }

  public init(
    _ title: String, artwork: Artwork, eyebrow: String? = nil, alsoCalled: String? = nil,
    description: String? = nil
  ) {
    self.title = title
    self.artwork = artwork
    self.eyebrow = eyebrow
    self.alsoCalled = alsoCalled
    self.description = description
  }

  public var body: some View {
    if artwork.showsPlateCard { plateHeader } else { bleedHeader }
  }

  /// A whole plate card: it carries the title itself, so the header shows it as is, under the
  /// navigation bar, with the eyebrow and description below it.
  private var plateHeader: some View {
    VStack(alignment: .leading, spacing: Theme.Space.l) {
      ArtworkView(artwork)
        .aspectRatio(PlateLayout.card.aspect, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .contextMenu { ArtStylePicker() }
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isHeader)
      if eyebrow != nil || alsoCalled != nil || description != nil {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
          if let eyebrow {
            Text(eyebrow).textStyle(.eyebrow).foregroundStyle(.accent)
          }
          alsoCalledLine
          if let description {
            Text(description)
              .textStyle(.lede)
              .foregroundStyle(.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .padding(.horizontal, Theme.Space.textInset)
      }
    }
    .padding(.top, Self.plateTopInset)
  }

  @ViewBuilder private var alsoCalledLine: some View {
    if let alsoCalled {
      Text(alsoCalled)
        .textStyle(.meta)
        .foregroundStyle(.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  /// Clears the status bar and the navigation bar's buttons: the page scrolls under them.
  static let plateTopInset: CGFloat = 96

  private var bleedHeader: some View {
    VStack(alignment: .leading, spacing: 0) {
      ArtworkView(artwork)
        .frame(maxWidth: .infinity)
        .frame(height: Theme.Size.detailHeroHeight)
        .overlay { EdgeFade() }
        .clipped()
        .contentShape(.rect)
        .contextMenu { ArtStylePicker() }
        // Lay out only down to where the text starts; the art keeps drawing under it. (A negative
        // top padding on the text can't shrink its block below zero, which left a gap under a
        // short description.)
        .frame(height: Self.textTop, alignment: .top)
      VStack(alignment: .leading, spacing: Theme.Space.s) {
        if let eyebrow {
          Text(eyebrow).textStyle(.eyebrow).foregroundStyle(.accent)
        }
        Text(title)
          .textStyle(.recipeTitle)
          .foregroundStyle(.textPrimary)
          .accessibilityAddTraits(.isHeader)
        alsoCalledLine
        if let description {
          Text(description)
            .textStyle(.lede)
            .foregroundStyle(.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .textOnArt()
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, Theme.Space.textInset)
      .padding(.top, Theme.Space.m)
      .legibilityScrim(fade: 60, bleed: .init(top: 0, leading: 40, bottom: 0, trailing: 40))
    }
  }
}

/// The recipe's page opposite the recipe itself, on a full-width iPad page and an open iPhone Duo:
/// the whole drink, as large as the page allows, over its name and description. It stays put while
/// the recipe scrolls beside (or under) it.
struct RecipePoster: View {
  let recipe: Recipe
  var alsoCalled: String?
  var description: String?

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.l) {
      ArtworkView(.recipeCentered(recipe))
        .aspectRatio(3 / 4, contentMode: .fit)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .contextMenu { ArtStylePicker() }
      RecipeTitleBlock(
        name: recipe.shownName(), style: .recipeTitle, alsoCalled: alsoCalled,
        description: description
      )
      // The words keep their room; the drink takes what's left.
      .layoutPriority(1)
    }
    .frame(maxHeight: .infinity)
    .padding(.horizontal, Theme.Space.xxl)
    .padding(.bottom, Theme.Space.xxl)
  }
}

/// The top of a recipe on a tall or square page (beside the list on iPad): its name and
/// description, and the drink next to them.
struct RecipeMasthead: View {
  let recipe: Recipe
  var alsoCalled: String?
  var description: String?
  let height: CGFloat

  /// A good part of the page, leaving the ingredients and the first steps in view under it.
  static func height(in page: CGSize) -> CGFloat {
    min(560, max(280, min(page.width * 0.62, page.height * 0.44))).rounded()
  }

  var body: some View {
    HStack(spacing: Theme.Space.l) {
      RecipeTitleBlock(
        name: recipe.shownName(), style: .displayLarge, alsoCalled: alsoCalled,
        description: description)
      ArtworkView(.recipeCentered(recipe))
        .aspectRatio(3 / 4, contentMode: .fit)
        // The plate leaves room around its glass: let that run past the header, so the glass
        // itself fills it.
        .frame(height: height * 1.22)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .contentShape(.rect)
        .contextMenu { ArtStylePicker() }
    }
    .frame(height: height)
    .padding(.horizontal, Theme.Space.textInset)
  }
}

/// A recipe's name, its other names and its description.
private struct RecipeTitleBlock: View {
  let name: String
  let style: TextStyle
  var alsoCalled: String?
  var description: String?

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      Text(name)
        .textStyle(style)
        .foregroundStyle(.textPrimary)
        .minimumScaleFactor(0.6)
        .accessibilityAddTraits(.isHeader)
      if let alsoCalled {
        Text(alsoCalled).textStyle(.meta).foregroundStyle(.textSecondary)
      }
      if let description {
        Text(description).textStyle(.lede).foregroundStyle(.textSecondary)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
