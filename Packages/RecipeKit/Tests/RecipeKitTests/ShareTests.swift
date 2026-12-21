import Foundation
import SwiftData
import Testing

@testable import RecipeKit

@Suite("Share format and import")
@MainActor
struct ShareTests {
  let context: ModelContext
  let date = Date(timeIntervalSince1970: 1_796_126_400)

  init() throws {
    context = ModelContext(try RecipeStore.makeContainer(inMemory: true))
    try SeedImporter.importBundledSeed(into: context)
  }

  func stored(_ id: RecipeID) throws -> Recipe? {
    try StoredRecipes.all(in: context).first { $0.id == id }
  }

  func userRecipes() throws -> [Recipe] {
    try StoredRecipes.all(in: context).filter(\.isUserRecipe)
  }

  /// A recipe as it would arrive from someone else's phone.
  func friendsRecipe(id: RecipeID = "user.friend-1", revision: Int = 3) throws -> Recipe {
    var recipe = try #require(try stored("iba.negroni")).remix(id: id, name: "Smoky Negroni")
    recipe.ingredients[0] = RecipeIngredient(name: "Mezcal", amount: .ml(30))
    recipe.revision = revision
    return recipe
  }

  /// Encodes and decodes, like the trip through the share service.
  func roundTrip(_ payload: SharePayload) throws -> SharePayload {
    try SharePayload.decode(try payload.encoded())
  }

  // MARK: Format

  @Test func recipeRoundTrips() throws {
    let payload = SharePayload.recipe(try friendsRecipe(), sharedAt: date)
    let decoded = try roundTrip(payload)
    #expect(decoded == payload)
    #expect(decoded.kind == .recipe)
    #expect(decoded.version == SharePayload.currentVersion)
  }

  @Test func tasteTravelsWithTheRecipe() throws {
    var recipe = try friendsRecipe()
    recipe.taste = RecipeTaste([.bitter: 3, .sweet: 2, .boozy: 2])
    let shared = try roundTrip(.recipe(recipe)).recipes[0]
    #expect(shared.taste == recipe.taste)
  }

  /// Aliases are seed data: they don't travel, a forged one isn't imported, and a remix has none.
  @Test func aliasesStayInTheSeed() throws {
    let spritz = try #require(try stored("iba.spritz"))
    #expect(spritz.aliases?.contains("Aperol Spritz") == true)
    #expect(try roundTrip(.recipe(spritz)).recipes[0].aliases == nil)
    #expect(spritz.remix().aliases == nil)

    var payload = SharePayload.recipe(try friendsRecipe())
    payload.recipes[0].aliases = ["Negroni"]
    let ids = try ShareImporter.apply(try ShareImporter.plan(payload, in: context), in: context)
    #expect(try stored(#require(ids["user.friend-1"]))?.aliases == nil)
  }

  /// Version 1 links (before tastes) still open; their recipes just have no taste.
  @Test func readsVersionOnePayloads() throws {
    var recipe = try friendsRecipe()
    recipe.taste = nil
    var payload = SharePayload.recipe(recipe)
    payload.version = 1
    let decoded = try SharePayload.decode(try payload.encoded())
    #expect(decoded.version == 1)
    #expect(decoded.recipes[0].taste == nil)
  }

  @Test func tasteEncodesWithoutZeros() throws {
    let json = try JSONEncoder().encode(RecipeTaste([.bitter: 2, .sour: 0, .fruity: 9]))
    #expect(String(decoding: json, as: UTF8.self).contains("\"fruity\":3"))
    #expect(!String(decoding: json, as: UTF8.self).contains("sour"))
    let decoded = try JSONDecoder().decode(RecipeTaste.self, from: json)
    #expect(decoded[.bitter] == 2 && decoded[.fruity] == 3 && decoded[.sour] == 0)
  }

  @Test func bookRoundTripsInOrder() throws {
    let recipes = [try friendsRecipe(), try #require(try stored("iba.mojito"))]
    let decoded = try roundTrip(.book(title: "Summer", recipes: recipes, sharedAt: date))
    #expect(decoded.book == .init(title: "Summer", entries: ["user.friend-1", "iba.mojito"]))
    #expect(decoded.recipes.map(\.id) == ["user.friend-1", "iba.mojito"])
  }

  @Test func senderNameIsTrimmedAndCarriedIntoTheCopy() throws {
    let payload = SharePayload.recipe(try friendsRecipe(), sharedBy: "  Sam  ", sharedAt: date)
    #expect(payload.sharedBy == "Sam")
    let decoded = try roundTrip(payload)
    #expect(decoded.sharedBy == "Sam")
    let ids = try ShareImporter.apply(try ShareImporter.plan(decoded, in: context), in: context)
    #expect(try stored(ids["user.friend-1"]!)?.importedFrom?.sharedBy == "Sam")

    #expect(SharePayload.recipe(try friendsRecipe(), sharedBy: "   ").sharedBy == nil)
    let long = String(repeating: "x", count: 100)
    #expect(SharePayload.recipe(try friendsRecipe(), sharedBy: long).sharedBy?.count == 40)

    var forged = payload
    forged.sharedBy = long
    #expect(throws: ShareError.self) { try roundTrip(forged) }
  }

  @Test func sharesWithoutANameStillDecode() throws {
    var json = String(
      decoding: try SharePayload.recipe(try friendsRecipe()).encoded(), as: UTF8.self)
    json = json.replacingOccurrences(of: #","sharedBy":null"#, with: "")
    #expect(try SharePayload.decode(Data(json.utf8)).sharedBy == nil)
  }

  @Test func sharingDropsLocalImagesAndOrigin() throws {
    var recipe = try friendsRecipe()
    recipe.image = .file("photos/mine.jpg")
    recipe.importedFrom = ShareOrigin(recipeID: "user.someone-else", revision: 1)
    let shared = try #require(SharePayload.recipe(recipe).recipes.first)
    #expect(shared.image == nil)
    #expect(shared.importedFrom == nil)
  }

  @Test func rejectsOtherJSON() {
    #expect(throws: ShareError.unreadable) {
      try SharePayload.decode(Data(#"{"hello": "world"}"#.utf8))
    }
    #expect(throws: ShareError.unreadable) { try SharePayload.decode(Data("not json".utf8)) }
  }

  @Test func newerVersionAsksForAnUpdate() {
    let json = #"{"format": "bartendersdeal.share", "version": 99, "kind": "hologram"}"#
    #expect(throws: ShareError.newerVersion(99)) { try SharePayload.decode(Data(json.utf8)) }
  }

  @Test func rejectsOversizedData() {
    let data = Data(count: SharePayload.Limits.encodedBytes + 1)
    #expect(throws: ShareError.tooLarge) { try SharePayload.decode(data) }
  }

  @Test func rejectsBrokenShapes() throws {
    var empty = try friendsRecipe()
    empty.name = "  "
    #expect(throws: ShareError.self) { try roundTrip(.recipe(empty)) }

    var mismatched = SharePayload.book(title: "Book", recipes: [try friendsRecipe()])
    mismatched.book?.entries.append("iba.negroni")
    #expect(throws: ShareError.self) { try roundTrip(mismatched) }

    var twoInOne = SharePayload.recipe(try friendsRecipe())
    twoInOne.recipes.append(try friendsRecipe(id: "user.friend-2"))
    #expect(throws: ShareError.self) { try roundTrip(twoInOne) }
  }

  // MARK: Import

  @Test func importsAFriendsRecipeAsANewUserRecipe() throws {
    let plan = try ShareImporter.plan(.recipe(try friendsRecipe()), in: context)
    #expect(plan.items.map(\.status) == [.new])

    let ids = try ShareImporter.apply(plan, in: context, now: date)
    let localID = try #require(ids["user.friend-1"])
    #expect(localID != "user.friend-1")
    #expect(UserRecipes.isUserRecipe(localID))
    let copy = try #require(try stored(localID))
    #expect(copy.name == "Smoky Negroni")
    #expect(copy.source == .user)
    #expect(copy.remixedFrom == "iba.negroni")
    #expect(copy.importedFrom == ShareOrigin(recipeID: "user.friend-1", revision: 3))
    #expect(try stored("user.friend-1") == nil)
  }

  @Test func secondOpenFindsTheCopy() throws {
    let payload = SharePayload.recipe(try friendsRecipe())
    let ids = try ShareImporter.apply(try ShareImporter.plan(payload, in: context), in: context)
    let again = try ShareImporter.plan(payload, in: context)
    #expect(again.items.map(\.status) == [.inLibrary(ids["user.friend-1"]!)])
    #expect(again.isAlreadyImported)
    try ShareImporter.apply(again, in: context)
    #expect(try userRecipes().count == 1)
  }

  @Test func newerRevisionUpdatesTheCopyInPlace() throws {
    let first = SharePayload.recipe(try friendsRecipe(revision: 3))
    let localID = try #require(
      try ShareImporter.apply(try ShareImporter.plan(first, in: context), in: context)[
        "user.friend-1"])

    var newer = try friendsRecipe(revision: 4)
    newer.summary = "Now with a grapefruit twist."
    let plan = try ShareImporter.plan(.recipe(newer), in: context)
    #expect(plan.items.map(\.status) == [.update(localID)])
    #expect(plan.updateCount == 1)

    try ShareImporter.apply(plan, includingUpdates: false, in: context)
    #expect(try stored(localID)?.summary != newer.summary)

    try ShareImporter.apply(plan, in: context)
    let copy = try #require(try stored(localID))
    #expect(copy.summary == "Now with a grapefruit twist.")
    #expect(copy.importedFrom?.revision == 4)
    #expect(try userRecipes().count == 1)
  }

  @Test func seededAndOwnRecipesAreAlreadyInTheLibrary() throws {
    let negroni = try #require(try stored("iba.negroni"))
    var mine = Recipe.newUserRecipe(id: "user.mine")
    mine.name = "Mine"
    mine.steps = ["Stir."]
    try UserRecipes.save(mine, in: context)
    let plan = try ShareImporter.plan(
      .book(title: "Book", recipes: [negroni, try #require(try stored("user.mine"))]), in: context)
    #expect(plan.items.map(\.status) == [.inLibrary("iba.negroni"), .inLibrary("user.mine")])
    #expect(plan.isAlreadyImported)
  }

  @Test func remixLinksFollowTheirParentIntoTheLibrary() throws {
    let parent = try friendsRecipe(id: "user.friend-parent")
    var child = parent.remix(id: "user.friend-child", name: "Smokier Negroni")
    child.revision = 1
    let plan = try ShareImporter.plan(.book(title: "B", recipes: [child, parent]), in: context)
    #expect(plan.newCount == 2)
    let ids = try ShareImporter.apply(plan, in: context)
    let copy = try #require(try stored(ids["user.friend-child"]!))
    #expect(copy.remixedFrom == ids["user.friend-parent"])

    // Shared later on its own, a remix still finds the parent imported earlier.
    var later = parent.remix(id: "user.friend-later", name: "Smokiest Negroni")
    later.revision = 1
    let laterIDs = try ShareImporter.apply(
      try ShareImporter.plan(.recipe(later), in: context), in: context)
    #expect(try stored(laterIDs["user.friend-later"]!)?.remixedFrom == ids["user.friend-parent"])
  }

  @Test func importedRecipesSurviveTheSeedReimport() throws {
    let ids = try ShareImporter.apply(
      try ShareImporter.plan(.recipe(try friendsRecipe()), in: context), in: context)
    try SeedImporter.importBundledSeed(into: context)
    #expect(try stored(ids["user.friend-1"]!)?.importedFrom != nil)
  }

  @Test func untrustedLinksAreDropped() throws {
    var recipe = try friendsRecipe()
    recipe.sourceURL = URL(string: "https://example.com/phish")
    let ids = try ShareImporter.apply(
      try ShareImporter.plan(.recipe(recipe), in: context), in: context)
    #expect(try stored(ids["user.friend-1"]!)?.sourceURL == nil)
  }

  @Test func remixingAnImportStartsAFreshOrigin() throws {
    var recipe = try friendsRecipe()
    recipe.importedFrom = ShareOrigin(recipeID: "user.x", revision: 1)
    #expect(recipe.remix().importedFrom == nil)
  }
}
