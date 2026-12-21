import AppIntents
import Foundation
import MakeItKit
import RecipeKit

// Siri & Shortcuts. Each intent looks up its inputs in `AppServices.shared` and hands the work to
// `SiriAnswers` (tested without Siri). Intents that only read or edit bar and recipe data run
// without unlocking the phone (`authenticationPolicy = .alwaysAllowed`, like the Live Activity's
// buttons, #88); ones that open a screen bring the app forward, which needs an unlock anyway.
//
// Shortcuts are off: Hugo found them cluttering the Home Screen's search with bars and drinks under
// stock symbols. There are no App Shortcuts (Siri phrases), and every intent but `OpenRecipeIntent`
// is hidden from the Shortcuts app (`isDiscoverable`).

// MARK: - What can I make?

public struct WhatCanIMakeIntent: AppIntent {
  public static let title: LocalizedStringResource = "What Can I Make?"
  public static let isDiscoverable = false
  public static let description = IntentDescription(
    "Lists the drinks you can make with what's in a bar, or the ones a single ingredient away.")
  public static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Bar", description: "Your current bar if you don't say.")
  public var bar: BarEntity?

  public static var parameterSummary: some ParameterSummary {
    Summary("What can I make at \(\.$bar)?")
  }

  public init() {}

  public init(bar: BarEntity?) { self.bar = bar }

  @MainActor
  public func perform() async throws
    -> some IntentResult & ReturnsValue<[RecipeEntity]> & ProvidesDialog & ShowsSnippetView
  {
    let services = AppServices.shared
    let bar = services.bars.bars.first { $0.id == self.bar?.id } ?? services.bars.current
    let answer = SiriAnswers.WhatCanIMake(
      barName: bar.name, recipes: services.library.recipes, bar: bar.ingredients)
    return .result(
      value: answer.canMake.map(RecipeEntity.init), dialog: "\(answer.dialog)",
      view: WhatCanIMakeSnippet(answer: answer, barTitle: bar.title))
  }
}

// MARK: - How do I make X?

public struct HowDoIMakeIntent: AppIntent {
  public static let title: LocalizedStringResource = "How Do I Make…"
  public static let isDiscoverable = false
  public static let description = IntentDescription(
    "Reads out a cocktail's ingredients and how it's made, with a button to start making it.")
  public static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Cocktail", requestValueDialog: "Which cocktail?")
  public var recipe: RecipeEntity

  public static var parameterSummary: some ParameterSummary {
    Summary("How do I make \(\.$recipe)?")
  }

  public init() {}

  public init(recipe: RecipeEntity) { self.recipe = recipe }

  @MainActor
  public func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
    guard let recipe = AppServices.shared.library.recipe(id: recipe.id) else {
      throw SiriError.recipeNotFound
    }
    let unit = VolumeUnit.preferred
    return .result(
      dialog: "\(SiriAnswers.howTo(recipe, volumeUnit: unit))",
      view: HowToSnippet(recipe: recipe, volumeUnit: unit))
  }
}

// MARK: - Start making X

/// Opens "Make it" for a cocktail, which starts its step-by-step Live Activity.
public struct StartMakingIntent: AppIntent {
  public static let title: LocalizedStringResource = "Start Making…"
  public static let isDiscoverable = false
  public static let description = IntentDescription(
    "Opens Make it for a cocktail and starts its step-by-step Live Activity.")
  public static let supportedModes: IntentModes = .foreground

  @Parameter(title: "Cocktail", requestValueDialog: "Which cocktail?")
  public var recipe: RecipeEntity

  public static var parameterSummary: some ParameterSummary {
    Summary("Start making \(\.$recipe)")
  }

  public init() {}

  public init(recipe: RecipeEntity) { self.recipe = recipe }

  @MainActor
  public func perform() async throws -> some IntentResult {
    guard let recipe = AppServices.shared.library.recipe(id: recipe.id) else {
      throw SiriError.recipeNotFound
    }
    MakeItCenter.shared.start(.init(recipe: recipe, volumeUnit: .preferred))
    AppServices.shared.navigator.open(.makeIt(recipe.id))
    return .result()
  }
}

// MARK: - Open a recipe

/// Opens a cocktail's page (Spotlight results, "What can I make?" rows).
public struct OpenRecipeIntent: OpenIntent {
  public static let title: LocalizedStringResource = "Open Cocktail"
  public static let description = IntentDescription("Opens a cocktail's recipe in the app.")

  @Parameter(title: "Cocktail") public var target: RecipeEntity

  public init() {}

  public init(target: RecipeEntity) { self.target = target }

  @MainActor
  public func perform() async throws -> some IntentResult {
    AppServices.shared.navigator.open(.recipe(target.id))
    return .result()
  }
}

// MARK: - Add a recipe by voice

/// Siri asks for the recipe; the dictated text goes through `RecipeDraftParser` (#105) like the
/// editor's "Describe it", and the draft opens in the same editor for review. Nothing is saved
/// until the user taps Save.
public struct AddRecipeByVoiceIntent: AppIntent {
  public static let title: LocalizedStringResource = "Add a Cocktail"
  public static let isDiscoverable = false
  public static let description = IntentDescription(
    "Dictate a recipe the way you'd scribble it, then review it in the editor before saving.")
  public static let supportedModes: IntentModes = .foreground

  @Parameter(
    title: "Recipe", inputOptions: .init(multiline: true),
    requestValueDialog: "What's the recipe?")
  public var text: String

  public init() {}

  public init(text: String) { self.text = text }

  @MainActor
  public func perform() async throws -> some IntentResult & ProvidesDialog {
    let services = AppServices.shared
    let names = Set(services.library.recipes.flatMap { $0.ingredients.map(\.name) })
    let parser = RecipeDraftParser(
      knownIngredientNames: names.sorted(), volumeUnit: VolumeUnit.preferred.measureUnit)
    let draft = try await RecipeDraft.filling(text, with: parser, fallbackWhenNothingFound: true)
    services.navigator.open(.editor(draft))
    let name = draft.name.trimmingCharacters(in: .whitespaces)
    return .result(
      dialog: name.isEmpty ? "Here it is to review." : "Here's your \(name) to review.")
  }
}

// MARK: - Bar edits

public struct AddToBarIntent: AppIntent {
  public static let title: LocalizedStringResource = "Add to My Bar"
  public static let isDiscoverable = false
  public static let description = IntentDescription(
    "Adds an ingredient to a bar and says how many more drinks that makes.")
  public static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Ingredient", requestValueDialog: "What did you get?")
  public var ingredient: IngredientEntity
  @Parameter(title: "Bar", description: "Your current bar if you don't say.")
  public var bar: BarEntity?

  public static var parameterSummary: some ParameterSummary {
    Summary("Add \(\.$ingredient) to \(\.$bar)")
  }

  public init() {}

  public init(ingredient: IngredientEntity, bar: BarEntity? = nil) {
    self.ingredient = ingredient
    self.bar = bar
  }

  @MainActor
  public func perform() async throws -> some IntentResult & ProvidesDialog {
    let services = AppServices.shared
    let edit = SiriAnswers.edit(
      .add, ingredient.key, in: services.bars, barID: bar?.id, recipes: services.library.recipes)
    return .result(dialog: "\(edit.dialog)")
  }
}

public struct RemoveFromBarIntent: AppIntent {
  public static let title: LocalizedStringResource = "Remove from My Bar"
  public static let isDiscoverable = false
  public static let description = IntentDescription(
    "Takes an ingredient you've run out of out of a bar.")
  public static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

  @Parameter(title: "Ingredient", requestValueDialog: "What are you out of?")
  public var ingredient: IngredientEntity
  @Parameter(title: "Bar", description: "Your current bar if you don't say.")
  public var bar: BarEntity?

  public static var parameterSummary: some ParameterSummary {
    Summary("Remove \(\.$ingredient) from \(\.$bar)")
  }

  public init() {}

  public init(ingredient: IngredientEntity, bar: BarEntity? = nil) {
    self.ingredient = ingredient
    self.bar = bar
  }

  @MainActor
  public func perform() async throws -> some IntentResult & ProvidesDialog {
    let services = AppServices.shared
    let edit = SiriAnswers.edit(
      .remove, ingredient.key, in: services.bars, barID: bar?.id,
      recipes: services.library.recipes)
    return .result(dialog: "\(edit.dialog)")
  }
}

// MARK: - Errors

enum SiriError: Error, CustomLocalizedStringResourceConvertible {
  case recipeNotFound

  var localizedStringResource: LocalizedStringResource {
    switch self {
    case .recipeNotFound: "I couldn't find that cocktail."
    }
  }
}

extension VolumeUnit {
  /// The unit the user picked on a recipe page (`@AppStorage(VolumeUnit.storageKey)`).
  static var preferred: VolumeUnit {
    UserDefaults.standard.string(forKey: storageKey).flatMap(VolumeUnit.init(rawValue:))
      ?? .localeDefault
  }
}
