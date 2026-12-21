import Foundation
import RecipeKit
import Testing
import UIKit

@testable import AppFeatures

@Suite("Sharing")
@MainActor
struct SharingTests {
  // MARK: Links

  @Test(arguments: [
    ("https://lastwordbar.app/r/Pb7Prx7H", "Pb7Prx7H"),
    ("https://LastWordBar.app/r/Pb7Prx7H/", "Pb7Prx7H"),
    // Links sent before #195 moved the service to its own domain.
    ("https://bartenders-deal-share.delaho-h.workers.dev/r/Pb7Prx7H", "Pb7Prx7H"),
    ("https://BARTENDERS-DEAL-SHARE.delaho-h.workers.dev/r/Pb7Prx7H/", "Pb7Prx7H"),
    ("bartendersdeal://r/Pb7Prx7H", "Pb7Prx7H"),
  ])
  func shareLinksParse(_ link: String, _ id: String) {
    #expect(ShareLinks.shareID(in: URL(string: link)!) == id)
  }

  @Test(arguments: [
    "https://example.com/r/Pb7Prx7H",
    "https://lastwordbar.app.example.com/r/Pb7Prx7H",
    "https://lastwordbar.app/r/Pb7Prx7H/card.jpg",
    "https://lastwordbar.app/privacy",
    "https://bartenders-deal-share.delaho-h.workers.dev/r/Pb7Prx7H/card.jpg",
    "https://bartenders-deal-share.delaho-h.workers.dev/r/short",
    "https://bartenders-deal-share.delaho-h.workers.dev/api/shares/Pb7Prx7H",
    "bartendersdeal://recipe/Pb7Prx7H",
    "bartendersdeal://r/Pb7Prx7%2F",
  ])
  func otherLinksAreIgnored(_ link: String) {
    #expect(ShareLinks.shareID(in: URL(string: link)!) == nil)
  }

  @Test func linksRoundTrip() {
    #expect(ShareLinks.shareID(in: ShareLinks.url(id: "Ab3dEf9h")) == "Ab3dEf9h")
  }

  // MARK: Content

  @Test func sameContentReusesItsLink() {
    let negroni = Fixtures.recipe("iba.negroni")
    let today = ShareContent.recipe(negroni, volumeUnit: .ml, now: Fixtures.day(1))
    let later = ShareContent.recipe(negroni, volumeUnit: .ml, now: Fixtures.day(9))
    #expect(today.cacheKey == later.cacheKey)

    var edited = negroni
    edited.summary += " Edited."
    #expect(ShareContent.recipe(edited, volumeUnit: .ml).cacheKey != today.cacheKey)

    // A book's page shows its pours too, so its link follows the unit.
    let inML = ShareContent.book([negroni], volumeUnit: .ml, now: Fixtures.day(1))
    #expect(ShareContent.book([negroni], volumeUnit: .ml).cacheKey == inML.cacheKey)
    #expect(ShareContent.book([negroni], volumeUnit: .oz).cacheKey != inML.cacheKey)
  }

  /// Real uploads (payload, page text) for looking at share pages on a local Worker: one
  /// JSON file per share, when `artifacts/share-seeds/` exists (`npm run seed` in
  /// web/share-worker makes the folder and runs this).
  @Test func writeShareSeeds() throws {
    struct Upload: Encodable {
      let payload: SharePayload, preview: SharePreviewText
    }
    // …/Packages/AppFeatures/Tests/AppFeaturesTests/SharingTests.swift, up to the repo.
    var folder = URL(fileURLWithPath: #filePath)
    for _ in 1...5 { folder.deleteLastPathComponent() }
    folder.append(path: "artifacts/share-seeds")
    guard FileManager.default.fileExists(atPath: folder.path) else { return }
    let book = Fixtures.friendsBookPayload
    let contents = [
      "recipe": ShareContent.recipe(
        Fixtures.recipe("iba.gin-basil-smash"), sharedBy: "Sam", volumeUnit: .ml),
      "remix": .recipe(Fixtures.friendsRecipe(), volumeUnit: .ml),
      "long": .recipe(Fixtures.recipe("iba.zombie"), sharedBy: "Sam", volumeUnit: .oz),
      "topped": .recipe(Fixtures.recipe("iba.mojito"), sharedBy: "Sam", volumeUnit: .ml),
      "book": .book(book.recipes, sharedBy: "Sam", volumeUnit: .ml),
    ]
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    for (name, content) in contents {
      let upload = Upload(payload: content.payload, preview: content.preview)
      try encoder.encode(upload).write(to: folder.appending(path: "\(name).json"))
    }
  }

  @Test func recipePreviewReadsLikeTheApp() {
    let preview = SharePreviewText.recipe(Fixtures.recipe("iba.negroni"), volumeUnit: .ml)
    #expect(preview.title == "Negroni")
    #expect(preview.subtitle == "Built · Rocks · Cubed ice")
    #expect(preview.sections.map(\.heading) == ["Ingredients", "Garnish", "Method"])
    #expect(preview.sections[0].lines == ["30 ml Gin", "30 ml Campari", "30 ml Sweet vermouth"])
    #expect(preview.sections[2].numbered)
  }

  @Test func bookPreviewListsItsDrinks() {
    let payload = Fixtures.friendsBookPayload
    let preview = SharePreviewText.book(
      title: "Favorite Cocktails", recipes: payload.recipes, volumeUnit: .ml)
    #expect(preview.subtitle == "5 cocktails")
    #expect(preview.description == "Rosemary Negroni, Negroni, Mojito, Mai Tai, and Zombie")
    // Each drink in full, for reading on the web page.
    let negroni = SharePreviewText.recipe(Fixtures.recipe("iba.negroni"), volumeUnit: .ml)
    #expect(preview.recipes?.count == 5)
    #expect(preview.recipes?[1] == negroni)
    #expect(ShareText.nameList(["A", "B", "C", "D", "E", "F", "G"]) == "A, B, C, D, E and 2 more")
  }

  @Test func cardRendersAsASmallJPEG() throws {
    let card = ShareCardView(subject: .recipe(Fixtures.recipe("iba.negroni")))
    let data = try #require(card.jpegData())
    #expect(data.starts(with: [0xFF, 0xD8, 0xFF]))
    #expect(data.count < 800_000)
    #expect(UIImage(data: data)?.size == ShareCardView.size)
  }

  // MARK: Sharer

  /// Records uploads; fails while `isOffline`.
  final class FakeClient: ShareClient, @unchecked Sendable {
    var uploads = 0
    var isOffline = false

    func create(payload: SharePayload, preview: SharePreviewText) async throws -> URL {
      if isOffline { throw URLError(.notConnectedToInternet) }
      uploads += 1
      return ShareLinks.url(id: "Ab3dEf9h")
    }

    func payload(id: String) async throws -> SharePayload { throw ShareClientError.notFound }
  }

  func scratchDefaults() -> UserDefaults {
    let name = "tests.sharer.\(UUID().uuidString)"
    return UserDefaults(suiteName: name)!
  }

  /// A sharer that already has a name, so sharing doesn't stop at the prompt.
  func namedSharer(_ client: FakeClient) -> Sharer {
    let sharer = Sharer(client: client, defaults: scratchDefaults())
    sharer.setDisplayName("Hugo")
    return sharer
  }

  @Test func aLinkIsMadeOnceThenReused() async {
    let client = FakeClient()
    let sharer = namedSharer(client)
    let request = ShareRequest.recipe(Fixtures.recipe("iba.negroni"))
    await sharer.share(request, volumeUnit: .ml)
    await sharer.share(request, volumeUnit: .ml)
    #expect(client.uploads == 1)
    #expect(sharer.state == .idle)

    // A new name is new content: a new link.
    sharer.setDisplayName("Hugo D.")
    await sharer.share(request, volumeUnit: .ml)
    #expect(client.uploads == 2)
  }

  @Test func offlineOffersPlainText() async {
    let client = FakeClient()
    client.isOffline = true
    let sharer = namedSharer(client)
    await sharer.share(.recipe(Fixtures.recipe("iba.negroni")), volumeUnit: .ml)
    guard case .failed = sharer.state else {
      Issue.record("expected a failure")
      return
    }
    #expect(sharer.fallback?.plainText.hasPrefix("Negroni") == true)
    sharer.dismissFailure()
    #expect(sharer.state == .idle)
  }

  @Test func firstShareAsksForANameThenShares() async {
    let client = FakeClient()
    let defaults = scratchDefaults()
    let sharer = Sharer(client: client, defaults: defaults)
    let request = ShareRequest.book([Fixtures.recipe("iba.negroni")])
    await sharer.share(request, volumeUnit: .ml)
    #expect(sharer.state == .askingName(pending: request))
    #expect(client.uploads == 0)

    await sharer.finishAskingName("  Hugo ")
    #expect(sharer.displayName == "Hugo")
    #expect(client.uploads == 1)
    #expect(Sharer(client: client, defaults: defaults).displayName == "Hugo")
  }

  @Test func notNowIsntAskedAgain() async {
    let client = FakeClient()
    let sharer = Sharer(client: client, defaults: scratchDefaults())
    let request = ShareRequest.recipe(Fixtures.recipe("iba.negroni"))
    await sharer.share(request, volumeUnit: .ml)
    await sharer.finishAskingName(nil)
    #expect(sharer.displayName == nil)
    #expect(client.uploads == 1)
    await sharer.share(.recipe(Fixtures.recipe("iba.mojito")), volumeUnit: .ml)
    #expect(sharer.state == .idle)
    #expect(client.uploads == 2)
  }

  @Test func editingTheNameSharesNothing() async {
    let client = FakeClient()
    let sharer = namedSharer(client)
    sharer.editDisplayName()
    #expect(sharer.state == .askingName(pending: nil))
    await sharer.finishAskingName("Sam")
    #expect(sharer.displayName == "Sam")
    #expect(client.uploads == 0)
  }

  @Test func sharedBooksAreTitledAfterTheSender() {
    let recipes = [Fixtures.recipe("iba.negroni")]
    let named = ShareContent.book(recipes, sharedBy: "Hugo", volumeUnit: .ml)
    #expect(named.title == "Hugo’s Favorites")
    #expect(named.payload.book?.title == "Hugo’s Favorites")
    #expect(named.payload.sharedBy == "Hugo")
    #expect(ShareContent.book(recipes, volumeUnit: .ml).title == "Favorite Cocktails")
    #expect(ShareText.sharedBy("Hugo") == "Shared by Hugo")
    #expect(ShareText.sharedBy(" ") == "Shared with you")
  }

  // MARK: Import

  @Test func importingABookAddsItToMyBookInOrder() throws {
    let library = Fixtures.scratchLibrary()
    let model = ShareImportModel(payload: Fixtures.friendsBookPayload, library: library)
    guard case .ready(let plan) = model.phase else { Issue.record("not ready"); return }
    #expect(plan.newCount == 1)

    model.importShare(now: Fixtures.day(6))
    guard case .imported(_, let localIDs) = model.phase else {
      Issue.record("not imported")
      return
    }
    let friendCopy = try #require(localIDs["user.friend-rosemary"])
    #expect(library.recipe(id: friendCopy)?.name == "Rosemary Negroni")
    #expect(
      library.book.entries.map(\.recipeID)
        == [friendCopy, "iba.negroni", "iba.mojito", "iba.mai-tai", "iba.zombie"])
    #expect(model.localRecipe(for: plan.items[0])?.id == friendCopy)
    #expect(library.recipe(id: friendCopy)?.importedFrom?.sharedBy == "Sam")
  }

  @Test func keepMineLeavesTheOlderCopy() throws {
    let library = Fixtures.libraryWithOlderImport()
    let model = ShareImportModel(
      payload: Fixtures.friendsRecipePayload(revision: 2), library: library)
    guard case .ready(let plan) = model.phase, case .update(let localID) = plan.items[0].status
    else {
      Issue.record("expected an update")
      return
    }
    model.importShare(includingUpdates: false)
    #expect(library.recipe(id: localID)?.importedFrom?.revision == 1)
  }

  @Test func downloadFailuresAreShown() async {
    struct Offline: ShareClient {
      func create(payload: SharePayload, preview: SharePreviewText) async throws -> URL {
        throw URLError(.notConnectedToInternet)
      }
      let error: any Error
      func payload(id: String) async throws -> SharePayload { throw error }
    }
    for (error, expected) in [
      (ShareClientError.notFound as any Error, "This link doesn't exist or was removed."),
      (URLError(.notConnectedToInternet), "Check your connection, then open the link again."),
    ] {
      let model = ShareImportModel(
        shareID: "Ab3dEf9h", library: Fixtures.library, client: Offline(error: error))
      await model.load()
      guard case .failed(let message) = model.phase else {
        Issue.record("expected a failure")
        return
      }
      #expect(message == expected)
    }
  }
}
