import CocktailPlates
import RecipeKit
import SwiftUI
import Synchronization

/// Which part of a recipe's plate a slot shows. Plates are printed on the app's black, so they
/// sit in the page instead of on top of it.
public enum PlateSlot: Hashable, Sendable {
  /// The drink alone, framed for the slot (cards, rows, thumbnails).
  case glass
  /// The drink alone at the top of its page, under the navigation bar's buttons and over the
  /// title: framed like `glass` so the card it zooms out of shows the same picture.
  case hero
  /// The drink alone, whole and centred, with no text over it (rows, icons, the finish screen).
  case centered
  /// The whole card: drink, title, number and footer (recipe detail).
  case card
}

/// Recipe → plate: the spec (cached; building one matches the ingredients against patterns) and
/// the images each slot asks for, so prefetching asks for the same ones.
enum RecipePlates {
  /// The spec for a recipe. Seed recipes are numbered in catalogue order, like the plates'
  /// reference sheets; the user's own recipes have no number.
  static func spec(_ recipe: Recipe) -> PlateSpec {
    if let hit = specs.withLock({ $0[recipe] }) { return hit }
    let spec = translated(PlateSpec(recipe: recipe, number: seedNumbers[recipe.id]), of: recipe)
    specs.withLock {
      // More than any library scrolls through (browse/stress has 1000).
      if $0.count > 4096 { $0.removeAll() }
      $0[recipe] = spec
    }
    return spec
  }

  /// The card's footer in the interface's language: CocktailPlates writes it in English (the
  /// website draws the same plates), so French replaces the method, glass and ingredients.
  static func translated(_ spec: PlateSpec, of recipe: Recipe) -> PlateSpec {
    let translations = RecipeTranslations.current
    guard translations.language != "en" else { return spec }
    var spec = spec
    spec.method = RecipeFormatting.participle(recipe.technique)
    spec.glassLabel = RecipeFormatting.name(recipe.glass)
    spec.notes = recipe.ingredients.filter { !$0.isGarnish }.prefix(3).map {
      let name = $0.shownName(translations)
      return name.prefix(1).uppercased() + name.dropFirst()
    }.joined(separator: " · ")
    return spec
  }

  /// The app's page colour (`Palette.black`).
  /// Grain belongs to the Riso ink. Keep the surrounding page bare.
  static let ground = PlateGround.black.untextured

  /// The ground of a drink-only slot: left out, so the drink sits on whatever is behind it (a
  /// card, a list row, another drink) instead of in a black box, its glass and liquid
  /// see-through. The whole card keeps its black.
  static func ground(_ style: PlateArtStyle, slot: PlateSlot) -> PlateGround {
    slot != .card ? ground.clear : ground
  }

  /// Glass framings come in three shapes, the nearest to the slot's: a slot crops the drink
  /// out of one of these instead of drawing its own.
  static let glassAspects: [Double] = [3.0 / 4.0, 1, 4.0 / 3.0]

  static func glassLayout(aspect: Double, slot: PlateSlot = .glass) -> PlateLayout {
    switch slot {
    case .centered:
      .glass(PlateFraming(aspect: aspect, padding: 0.08))
    case .hero:
      .glass(
        PlateFraming(aspect: aspect, padding: 0.08, topInset: 0.2, bottomInset: 0.31, bowlZoom: 2.6)
      )
    case .glass, .card:
      .glass(
        PlateFraming(aspect: aspect, padding: 0.08, topInset: 0.04, bottomInset: 0.3, bowlZoom: 2.6)
      )
    }
  }

  /// The image a slot of `size` points shows.
  static func request(
    _ spec: PlateSpec, slot: PlateSlot, style: PlateArtStyle, size: CGSize, scale: CGFloat
  ) -> PlateRequest {
    switch slot {
    case .card:
      // Fitted: the card's width is the slot's, or less when the slot is wider than 3:4.
      let width = min(size.width, size.height * 0.75) * scale
      return PlateRequest(
        spec: spec, style: style, layout: .card, ground: ground,
        pixelWidth: PlateRequest.bucketedWidth(width))
    case .glass, .hero, .centered:
      let target = size.height > 0 ? size.width / size.height : 1
      let aspect = glassAspects.min { abs(log($0 / target)) < abs(log($1 / target)) }!
      // Filled: the image covers the slot.
      let width = max(size.width, size.height * aspect) * scale
      let shape = GlassShape(aspect: aspect, pixelWidth: PlateRequest.bucketedWidth(width))
      lastShapes.withLock { $0[slot] = shape }
      return PlateRequest(
        spec: spec, style: style, layout: glassLayout(aspect: shape.aspect, slot: slot),
        ground: ground(style, slot: slot),
        pixelWidth: shape.pixelWidth)
    }
  }

  /// Draws these recipes' plates for `slot` in the background, in the shape that slot last asked
  /// for.
  static func prefetch(
    _ recipes: some Sequence<Recipe>, style: PlateArtStyle, slot: PlateSlot = .glass
  ) {
    let shape = lastShapes.withLock { $0[slot] } ?? defaultShape(slot)
    PlateCache.shared.prefetch(
      recipes.map {
        PlateRequest(
          spec: spec($0), style: style, layout: glassLayout(aspect: shape.aspect, slot: slot),
          ground: ground(style, slot: slot),
          pixelWidth: shape.pixelWidth)
      })
  }

  private struct GlassShape {
    var aspect: Double
    var pixelWidth: Int
  }

  /// The shape each slot last asked for: cards and rows keep one size, so their next images
  /// can be drawn ahead.
  private static let lastShapes = Mutex<[PlateSlot: GlassShape]>([:])

  /// Before a slot has shown: a compact Library card, or a Recipes row, on an iPhone.
  private static func defaultShape(_ slot: PlateSlot) -> GlassShape {
    slot == .centered
      ? GlassShape(aspect: 1, pixelWidth: PlateRequest.bucketedWidth(60 * 3))
      : GlassShape(aspect: 1, pixelWidth: 768)
  }
  private static let specs = Mutex<[Recipe: PlateSpec]>([:])

  /// Seed recipe ID → its number: IBA drinks first, then the common classics, in file order.
  private static let seedNumbers: [String: Int] = {
    let recipes = [BundledSeed.iba, .common].flatMap {
      (try? SeedCatalog.bundled($0).recipes) ?? []
    }
    return Dictionary(recipes.enumerated().map { ($1.id, $0 + 1) }, uniquingKeysWith: { a, _ in a })
  }()
}

extension EnvironmentValues {
  /// Draw plates and catalog art that aren't cached yet on the spot instead of in the
  /// background: for image exports and snapshots, which capture before a background load could
  /// finish.
  @Entry var plateRendersSynchronously = false
}

/// A recipe's plate in `style`, filling its frame (`.glass`) or fitted in it
/// (`.card`). Shows the ground until the plate is ready; `scripts/shot` waits for it.
struct PlateArtView: View {
  let spec: PlateSpec
  let slot: PlateSlot
  let style: PlateArtStyle
  @Environment(\.displayScale) private var displayScale
  @Environment(\.plateRendersSynchronously) private var synchronous
  @State private var loaded: (request: PlateRequest, image: CGImage)?

  var body: some View {
    GeometryReader { proxy in
      let request = RecipePlates.request(
        spec, slot: slot, style: style, size: proxy.size, scale: displayScale)
      let image = image(for: request)
      ZStack {
        if let image {
          Image(decorative: image, scale: displayScale)
            .resizable()
            .aspectRatio(contentMode: slot == .card ? .fit : .fill)
            .frame(width: proxy.size.width, height: proxy.size.height)
        } else {
          request.ground.isClear ? Color.clear : Palette.black.color
        }
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
      .task(id: request) {
        guard image == nil, proxy.size.width > 0, proxy.size.height > 0 else { return }
        if let image = await PlateCache.shared.image(request) { loaded = (request, image) }
      }
      .screenshotPending(image == nil && proxy.size.width > 0)
    }
    .clipped()
    // Clipping hides an overflowing (`.fill`) image but doesn't stop it catching taps meant
    // for the rows above and below.
    .contentShape(.rect)
    .accessibilityHidden(true)
  }

  private func image(for request: PlateRequest) -> CGImage? {
    if let loaded, loaded.request == request { return loaded.image }
    if synchronous { return PlateCache.shared.imageNow(request) }
    return PlateCache.shared.cachedImage(request)
  }
}
