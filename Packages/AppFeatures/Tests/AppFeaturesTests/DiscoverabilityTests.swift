import CoreSpotlight
import Foundation
import RecipeKit
import Testing
import UIKit

@testable import AppFeatures

/// Spotlight, the recipe activity and the rating prompt (#186).
@MainActor
@Suite struct DiscoverabilityTests {
  // MARK: Spotlight

  @Test func spotlightFindsADrinkByWhatsInIt() {
    let entity = RecipeEntity(Fixtures.recipe("iba.negroni"))
    let attributes = entity.attributeSet
    let keywords = attributes.keywords ?? []
    #expect(keywords.contains("cocktail"))
    #expect(keywords.contains("campari"))
    #expect(Set(keywords).count == keywords.count)
    #expect(attributes.contentDescription == entity.summary)
  }

  @Test func spotlightShowsTheDrinksDrawing() throws {
    let recipe = Fixtures.recipe("iba.bramble")
    var entity = RecipeEntity(recipe)
    #expect(entity.attributeSet.thumbnailData == nil)
    let drawing = try #require(RecipeEntity.drawing(of: recipe, style: .riso))
    entity.drawing = drawing
    #expect(entity.attributeSet.thumbnailData == drawing)
    #expect(UIImage(data: drawing)?.size == CGSize(width: 180, height: 180))
    // The other art style draws it differently, so changing style sends the drinks again.
    #expect(RecipeEntity.drawing(of: recipe, style: .engraved) != drawing)
    #expect(
      EntityFingerprint.spotlight([recipe], style: .riso)
        != EntityFingerprint.spotlight([recipe], style: .engraved))
  }

  // MARK: The recipe on screen

  @Test func recipeActivityNamesTheRecipe() throws {
    let recipe = Fixtures.recipe("iba.negroni")
    let activity = NSUserActivity(activityType: RecipeActivity.type)
    RecipeActivity.describe(activity, recipe: recipe)
    #expect(activity.title == recipe.name)
    #expect(activity.isEligibleForHandoff)
    // The recipe is already a Spotlight entity: no second result for it.
    #expect(!activity.isEligibleForSearch)
    #expect(RecipeActivity.recipeID(in: activity) == recipe.id)
  }

  @Test func aSpotlightResultNamesItsRecipe() {
    let activity = NSUserActivity(activityType: CSSearchableItemActionType)
    activity.userInfo = [CSSearchableItemActivityIdentifier: "RecipeEntity/iba.last-word"]
    #expect(RecipeActivity.recipeID(in: activity) == "iba.last-word")
    activity.userInfo = [CSSearchableItemActivityIdentifier: "Something/else"]
    #expect(RecipeActivity.recipeID(in: activity) == nil)
  }

  @Test func recipeActivityTypeIsDeclared() throws {
    // Handoff only delivers types the app lists in NSUserActivityTypes (project.yml).
    let spec = try String(contentsOf: Self.repoRoot.appending(path: "project.yml"), encoding: .utf8)
    #expect(spec.contains("NSUserActivityTypes: [\(RecipeActivity.type)]"))
  }

  private static let repoRoot = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()

  // MARK: Ratings

  private func prompt(version: String = "1.0.0") throws -> (ReviewPrompt, UserDefaults) {
    let suite = "tests.reviewPrompt.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    return (ReviewPrompt(defaults: defaults, version: version), defaults)
  }

  /// StoreKit is reached by name, so a rename would otherwise go unnoticed (#187).
  @Test func theRatingPromptExists() async throws {
    let controller = try #require(await ReviewRequest.controllerClass())
    #expect(controller.responds(to: ReviewRequest.request))
  }

  @Test func asksOnlyAfterAgainOnTheThirdDrink() throws {
    let (prompt, _) = try prompt()
    #expect(!prompt.shouldAsk(after: .again, drinksMade: 1))
    #expect(!prompt.shouldAsk(after: .again, drinksMade: 2))
    #expect(!prompt.shouldAsk(after: .fine, drinksMade: 5))
    #expect(!prompt.shouldAsk(after: .notForMe, drinksMade: 5))
    #expect(!prompt.shouldAsk(after: nil, drinksMade: 5))
    #expect(prompt.shouldAsk(after: .again, drinksMade: 3))
  }

  @Test func asksOncePerVersion() throws {
    let (prompt, defaults) = try prompt()
    var asked = 0
    prompt.askIfReady(after: .again, drinksMade: 3) { asked += 1 }
    prompt.askIfReady(after: .again, drinksMade: 4) { asked += 1 }
    #expect(asked == 1)
    let update = ReviewPrompt(defaults: defaults, version: "1.1.0")
    update.askIfReady(after: .again, drinksMade: 5) { asked += 1 }
    #expect(asked == 2)
  }

  @Test func countsEveryDrinkMade() throws {
    let defaults = try #require(UserDefaults(suiteName: "tests.madeTotal.\(UUID().uuidString)"))
    let made = MadeDrinks(defaults: defaults)
    made.recordMade("iba.negroni")
    made.recordMade("iba.negroni")
    made.recordMade("iba.daiquiri")
    #expect(made.totalMade == 3)
  }

  /// Making a drink again asks afresh, so "Again" is one tap and can ask for a rating; the last
  /// answer stands until then (#235).
  @Test func eachMakeAsksAgain() throws {
    let defaults = try #require(UserDefaults(suiteName: "tests.madeAgain.\(UUID().uuidString)"))
    let made = MadeDrinks(defaults: defaults)
    made.setFeedback(.fine, for: "iba.negroni")
    for _ in 1...3 { made.recordMade("iba.negroni") }

    var question = made.question(for: "iba.negroni")
    #expect(question.answer == nil)
    #expect(made.entries["iba.negroni"]?.feedback == .fine)

    question.tap(.again)
    #expect(question.answer == .again && question.recorded == .again)
    let (prompt, _) = try prompt()
    #expect(prompt.shouldAsk(after: question.answer, drinksMade: made.totalMade))

    // Taking it back leaves the last make's answer.
    question.tap(.again)
    #expect(question.answer == nil && question.recorded == .fine)
    question.tap(.notForMe)
    #expect(question.recorded == .notForMe)
  }
}
