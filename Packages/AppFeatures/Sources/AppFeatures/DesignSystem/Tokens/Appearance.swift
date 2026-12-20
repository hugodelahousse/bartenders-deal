import CocktailPlates
import Foundation
import Observation

/// How the app draws its cocktails. The user picks one for the whole app (the palette menu in
/// the Library header, or a long-press on a recipe's art); it also picks the interface's `Skin`.
///
/// A third style, Painted (illustrations bundled per recipe), was dropped before 1.0 (#184): a
/// stored "painted" reads as the default.
public enum ArtStyle: String, CaseIterable, Identifiable, Sendable {
  /// Plates: fine linework, white-line on black (`CocktailPlates`).
  case engraved
  /// Plates: spot inks, grain, misregistration. The interface prints like them too.
  case riso

  public var id: Self { self }

  public var title: String {
    switch self {
    case .engraved: "Engraved"
    case .riso: "Riso"
    }
  }

  public var systemImage: String {
    switch self {
    case .engraved: "pencil.and.scribble"
    case .riso: "circle.hexagongrid"
    }
  }

  /// The interface that goes with it.
  public var skin: Skin { self == .riso ? .riso : .lowLight }

  /// The plate style it draws in.
  var plate: PlateArtStyle {
    switch self {
    case .engraved: .engraved
    case .riso: .riso
    }
  }

  /// `plate`, for the catalog art code that still handles a style without plates.
  // TODO(#182): remove once the catalog paintings are gone (CatalogThumbnail, IngredientArtworkIndex).
  var plateStyle: PlateArtStyle? { plate }

  static let storageKey = "artStyle"
  public static let `default` = ArtStyle.riso
}

/// The interface's look: which token values `Theme`, `TextStyle` and the components use.
public enum Skin: Sendable {
  /// Direction C: New York and SF on true black, tungsten and ember. Engraved art.
  case lowLight
  /// Low Light, printed: condensed caps and mono labels like the riso plates, spot-ink accents,
  /// an offset second ink under big titles, squarer corners.
  case riso
}

/// The app's art style, observable. Design tokens read it, so every view that uses a token
/// redraws when it changes; there's nothing to pass down.
///
/// The user's choice persists in `UserDefaults`. `override` pins a style without persisting it,
/// for routes, previews and tests.
@Observable
public final class Appearance: @unchecked Sendable {
  // Written on the main actor only (settings UI, route setup); read from view bodies.
  public static let shared = Appearance()

  @ObservationIgnored private let defaults: UserDefaults

  // Observation notifies on every assignment, equal or not, and every view that reads a token
  // observes these two. The public setters below only write a change.
  private var chosen: ArtStyle
  private var pinned: ArtStyle?

  /// The user's choice.
  public var artStyle: ArtStyle {
    get { chosen }
    set {
      guard newValue != chosen else { return }
      chosen = newValue
      defaults.set(newValue.rawValue, forKey: ArtStyle.storageKey)
    }
  }

  /// A style that wins over the user's, unsaved.
  public var override: ArtStyle? {
    get { pinned }
    set { if newValue != pinned { pinned = newValue } }
  }

  /// What the app draws in.
  public var current: ArtStyle { pinned ?? chosen }

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    chosen =
      defaults.string(forKey: ArtStyle.storageKey).flatMap(ArtStyle.init(rawValue:)) ?? .default
  }
}

extension Skin {
  /// The skin the app is in now. Reading it from a view body subscribes the view to changes.
  static var current: Skin { Appearance.shared.current.skin }
}
