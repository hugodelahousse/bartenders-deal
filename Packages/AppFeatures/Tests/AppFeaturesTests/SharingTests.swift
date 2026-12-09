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
    ("https://bartenders-deal-share.delaho-h.workers.dev/r/Pb7Prx7H", "Pb7Prx7H"),
    ("https://BARTENDERS-DEAL-SHARE.delaho-h.workers.dev/r/Pb7Prx7H/", "Pb7Prx7H"),
    ("bartendersdeal://r/Pb7Prx7H", "Pb7Prx7H"),
  ])
  func shareLinksParse(_ link: String, _ id: String) {
    #expect(ShareLinks.shareID(in: URL(string: link)!) == id)
  }

  @Test(arguments: [
    "https://example.com/r/Pb7Prx7H",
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
    let preview = SharePreviewText.book(title: "Cocktail Book", recipes: payload.recipes)
    #expect(preview.subtitle == "5 cocktails")
    #expect(preview.description == "Rosemary Negroni, Negroni, Mojito, Mai Tai, and Zombie")
    #expect(ShareText.nameList(["A", "B", "C", "D", "E", "F", "G"]) == "A, B, C, D, E and 2 more")
  }

  @Test func cardRendersAsASmallJPEG() throws {
    let card = ShareCardView(subject: .recipe(Fixtures.recipe("iba.negroni")))
    let data = try #require(card.jpegData())
    #expect(data.starts(with: [0xFF, 0xD8, 0xFF]))
    #expect(data.count < 800_000)  // the share service's limit
    #expect(UIImage(data: data)?.size == ShareCardView.size)
  }

  // MARK: Sharer

  /// Records uploads; fails while `isOffline`.
  final class FakeClient: ShareClient, @unchecked Sendable {
    var uploads = 0
    var isOffline = false

    func create(payload: SharePayload, preview: SharePreviewText, card: Data?) async throws -> URL {
      if isOffline { throw URLError(.notConnectedToInternet) }
      uploads += 1
      #expect(card != nil)
      return ShareLinks.url(id: "Ab3dEf9h")
    }

    func payload(id: String) async throws -> SharePayload { throw ShareClientError.notFound }
  }

  func scratchDefaults() -> UserDefaults {
    let name = "tests.sharer.\(UUID().uuidString)"
    return UserDefaults(suiteName: name)!
  }

  @Test func aLinkIsMadeOnceThenReused() async {
    let client = FakeClient()
    let sharer = Sharer(client: client, defaults: scratchDefaults())
    let content = ShareContent.recipe(Fixtures.recipe("iba.negroni"), volumeUnit: .ml)
    await sharer.share(content, volumeUnit: .ml)
    await sharer.share(content, volumeUnit: .ml)
    #expect(client.uploads == 1)
    #expect(sharer.state == .idle)
  }

  @Test func offlineOffersPlainText() async {
    let client = FakeClient()
    client.isOffline = true
    let sharer = Sharer(client: client, defaults: scratchDefaults())
    let content = ShareContent.recipe(Fixtures.recipe("iba.negroni"), volumeUnit: .ml)
    await sharer.share(content, volumeUnit: .ml)
    guard case .failed = sharer.state else {
      Issue.record("expected a failure")
      return
    }
    #expect(sharer.fallback?.plainText.hasPrefix("Negroni") == true)
    sharer.dismissFailure()
    #expect(sharer.state == .idle)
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
  }

  @Test func keepMineLeavesTheOlderCopy() throws {
    let library = Fixtures.libraryWithOlderImport()
    let model = ShareImportModel(
      payload: .recipe(Fixtures.friendsRecipe(revision: 2)), library: library)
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
      func create(payload: SharePayload, preview: SharePreviewText, card: Data?) async throws -> URL
      { throw URLError(.notConnectedToInternet) }
      func payload(id: String) async throws -> SharePayload { throw ShareClientError.notFound }
    }
    let model = ShareImportModel(shareID: "Ab3dEf9h", library: Fixtures.library, client: Offline())
    await model.load()
    guard case .failed(let message) = model.phase else {
      Issue.record("expected a failure")
      return
    }
    #expect(message == "This link doesn't exist or was removed.")
  }
}
