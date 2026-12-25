import AppIntents
import CatalogKit
import CocktailPlates
import CoreSpotlight
import Foundation
import RecipeKit
import UIKit

// The app's nouns for Siri, Shortcuts and Spotlight. Parameters resolve by spoken name
// (`SpokenName`), and Apple Intelligence can reason over their properties.

// MARK: - Recipe

/// A cocktail: IBA, common or one of the user's own. Indexed in Spotlight.
public struct RecipeEntity: AppEntity, IndexedEntity {
  public static let typeDisplayRepresentation = TypeDisplayRepresentation(
    name: "Cocktail", numericFormat: "\(placeholder: .int) cocktails")
  public static let defaultQuery = RecipeEntityQuery()

  public let id: RecipeID
  @Property(title: "Name") public var name: String
  /// Other names for it ("Aperol Spritz" for the Spritz): Siri and Spotlight find it by these too.
  @Property(title: "Also Called") public var aliases: [String]
  @Property(title: "Description") public var summary: String
  /// "Gin · Stir".
  @Property(title: "Style") public var style: String
  @Property(title: "Ingredients") public var ingredients: [String]
  @Property(title: "My Recipe") public var isMine: Bool
  /// The English names of ingredients shown in another language, for Spotlight's keywords.
  var otherIngredientNames: [String] = []
  /// The drink's drawing (PNG), only when it's going to Spotlight: Siri asks for every recipe at
  /// once, and drawing them all would keep it waiting.
  var drawing: Data?

  public var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(
      title: "\(name)", subtitle: "\(style)",
      image: drawing.map { .init(data: $0) } ?? .init(systemName: "wineglass"),
      synonyms: aliases.map { "\($0)" })
  }

  /// Spotlight finds a drink by what's in it ("campari", "mezcal") and by "cocktail", not only by
  /// its name, and shows its description under the name.
  public var attributeSet: CSSearchableItemAttributeSet {
    let attributes = defaultAttributeSet
    attributes.alternateNames = aliases
    attributes.contentDescription = summary
    attributes.keywords = Self.keywords(ingredients: ingredients + otherIngredientNames)
    attributes.thumbnailData = drawing
    return attributes
  }

  static func keywords(ingredients: [String]) -> [String] {
    var seen = Set<String>()
    let words = [
      String(localized: "cocktail", comment: "Spotlight search keyword"),
      String(localized: "drink", comment: "Spotlight search keyword"),
      String(localized: "recipe", comment: "Spotlight search keyword"),
    ]
    return (words + ingredients.map { $0.lowercased() })
      .filter { seen.insert($0).inserted }
  }

  init(_ recipe: Recipe) {
    id = recipe.id
    name = recipe.shownName()
    // Names in the interface's language too ("Café irlandais"), for Siri and Spotlight.
    aliases = Array(recipe.searchNames().dropFirst())
    summary = recipe.shownSummary()
    style = RecipeFormatting.subtitle(recipe)
    ingredients = recipe.mixIngredients.map { $0.shownName() }
    // In French, Spotlight finds "lime" as well as "citron vert".
    otherIngredientNames = recipe.mixIngredients.map(\.name).filter { !ingredients.contains($0) }
    isMine = recipe.isUserRecipe
  }
}

public struct RecipeEntityQuery: EntityStringQuery {
  public init() {}

  @MainActor
  public func entities(for identifiers: [RecipeID]) async throws -> [RecipeEntity] {
    Self.entities(for: identifiers, in: AppServices.shared.library.recipes)
  }

  @MainActor
  public func entities(matching string: String) async throws -> [RecipeEntity] {
    Self.entities(matching: string, in: AppServices.shared.library.recipes)
  }

  @MainActor
  public func suggestedEntities() async throws -> [RecipeEntity] {
    AppServices.shared.library.recipes.map(RecipeEntity.init)
  }

  static func entities(for identifiers: [RecipeID], in recipes: [Recipe]) -> [RecipeEntity] {
    identifiers.compactMap { id in recipes.first { $0.id == id }.map(RecipeEntity.init) }
  }

  static func entities(matching string: String, in recipes: [Recipe]) -> [RecipeEntity] {
    SpokenName.rank(recipes, string, names: { $0.searchNames() }).map(RecipeEntity.init)
  }
}

extension RecipeEntity {
  /// Puts every recipe in Spotlight (replacing what was there), so searching "Negroni" on the
  /// Home Screen finds it and opens it in the app. The names go first, then the drawings a few at
  /// a time in the background, as they take a few seconds to draw.
  /// Returns whether all of it worked.
  @concurrent
  static func indexForSpotlight(_ recipes: [Recipe], style: ArtStyle) async -> Bool {
    let index = CSSearchableIndex.default()
    do {
      try await index.deleteAppEntities(ofType: RecipeEntity.self)
      try await index.indexAppEntities(recipes.map(RecipeEntity.init))
      for start in stride(from: 0, to: recipes.count, by: 20) {
        try Task.checkCancellation()
        let batch = recipes[start..<min(start + 20, recipes.count)].map { recipe in
          var entity = RecipeEntity(recipe)
          entity.drawing = drawing(of: recipe, style: style)
          return entity
        }
        try await index.indexAppEntities(batch)
      }
      return true
    } catch {
      // Spotlight is a nicety: the app and Siri work without it.
      return false
    }
  }

  /// The drink on the app's black, the size Spotlight shows it.
  static func drawing(of recipe: Recipe, style: ArtStyle) -> Data? {
    autoreleasepool {
      PlateRenderer.image(
        PlateRequest(
          spec: RecipePlates.spec(recipe), style: style.plate,
          layout: RecipePlates.glassLayout(aspect: 1, slot: .centered),
          ground: RecipePlates.ground, pixelWidth: 180)
      ).flatMap { UIImage(cgImage: $0).pngData() }
    }
  }
}

// MARK: - Bar

/// One of the user's bars ("Home", "Steven's").
public struct BarEntity: AppEntity {
  public static let typeDisplayRepresentation = TypeDisplayRepresentation(
    name: "Bar", numericFormat: "\(placeholder: .int) bars")
  public static let defaultQuery = BarEntityQuery()

  public let id: UUID
  @Property(title: "Name") public var name: String
  @Property(title: "Ingredients") public var ingredients: [String]
  @Property(title: "Current") public var isCurrent: Bool
  let emoji: String?

  public var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(
      title: "\(name)", subtitle: isCurrent ? "Current bar" : nil,
      image: emoji == nil ? .init(systemName: "wineglass") : nil)
  }

  init(
    _ bar: Bar, isCurrent: Bool, catalog: any IngredientCatalog = BundledIngredientCatalog.shared
  ) {
    id = bar.id
    emoji = bar.emoji
    name = bar.name
    ingredients = bar.ingredients.map(catalog.displayName(of:)).sorted()
    self.isCurrent = isCurrent
  }
}

public struct BarEntityQuery: EntityStringQuery {
  public init() {}

  @MainActor
  public func entities(for identifiers: [UUID]) async throws -> [BarEntity] {
    Self.all(in: AppServices.shared.bars).filter { identifiers.contains($0.id) }
  }

  @MainActor
  public func entities(matching string: String) async throws -> [BarEntity] {
    Self.entities(matching: string, in: AppServices.shared.bars)
  }

  @MainActor
  public func suggestedEntities() async throws -> [BarEntity] {
    Self.all(in: AppServices.shared.bars)
  }

  @MainActor
  static func all(in bars: BarStore) -> [BarEntity] {
    bars.bars.map { BarEntity($0, isCurrent: $0.id == bars.currentID) }
  }

  @MainActor
  static func entities(matching string: String, in bars: BarStore) -> [BarEntity] {
    SpokenName.rank(all(in: bars), string, name: \.name)
  }
}

// MARK: - Ingredient

/// Something you keep in a bar: a bottle, fruit or staple, as My Bar stores it ("Campari",
/// "Orange liqueur"). Brand and variant names resolve to it: "Cointreau" is Orange liqueur.
public struct IngredientEntity: AppEntity {
  public static let typeDisplayRepresentation = TypeDisplayRepresentation(
    name: "Ingredient", numericFormat: "\(placeholder: .int) ingredients")
  public static let defaultQuery = IngredientEntityQuery()

  public let id: String
  @Property(title: "Name") public var name: String
  @Property(title: "Kind") public var kind: String

  public var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(title: "\(name)", subtitle: "\(kind)")
  }

  var key: IngredientKey { IngredientKey(id) }

  init(_ key: IngredientKey, catalog: any IngredientCatalog = BundledIngredientCatalog.shared) {
    id = key.rawValue
    name = catalog.displayName(of: key)
    kind = catalog.group(of: key).title
  }
}

public struct IngredientEntityQuery: EntityStringQuery {
  public init() {}

  public func entities(for identifiers: [String]) async throws -> [IngredientEntity] {
    identifiers.map { IngredientEntity(IngredientKey($0)) }
  }

  @MainActor
  public func entities(matching string: String) async throws -> [IngredientEntity] {
    Self.entities(matching: string, in: AppServices.shared.library.recipes)
  }

  @MainActor
  public func suggestedEntities() async throws -> [IngredientEntity] {
    Self.all(in: AppServices.shared.library.recipes)
  }

  /// Every ingredient the recipes use, by name.
  static func all(
    in recipes: [Recipe], catalog: BundledIngredientCatalog = .shared
  ) -> [IngredientEntity] {
    catalog.keys(in: recipes).map { IngredientEntity($0, catalog: catalog) }
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }

  /// A name the catalog knows ("Cointreau", "London dry gin") resolves to its key first; then
  /// ingredient names that match what was said.
  static func entities(
    matching string: String, in recipes: [Recipe], catalog: BundledIngredientCatalog = .shared
  ) -> [IngredientEntity] {
    let known =
      catalog.knows(string) || catalog.knows(SpokenName.fold(string))
      ? catalog.keys(forIngredient: catalog.knows(string) ? string : SpokenName.fold(string))
        .map { IngredientEntity(catalog.purchaseKey(for: $0), catalog: catalog) } : []
    let named = SpokenName.rank(all(in: recipes, catalog: catalog), string, name: \.name)
    var seen = Set<String>()
    return (known + named).filter { seen.insert($0.id).inserted }
  }
}
