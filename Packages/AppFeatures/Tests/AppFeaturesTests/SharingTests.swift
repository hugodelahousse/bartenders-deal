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

  @Test func cardRendersAsASmallJPEG() async throws {
    let card = ShareCardView(subject: .recipe(Fixtures.recipe("iba.negroni")))
    let data = try #require(await card.jpegData())
    #expect(data.starts(with: [0xFF, 0xD8, 0xFF]))
    #expect(data.count < 800_000)  // the share service's limit
    #expect(UIImage(data: data)?.size == ShareCardView.size)
  }

  @Test func coldCacheShareCardJPEGContainsPaintedArtwork() async throws {
    let recipe = Fixtures.recipe("iba.negroni")
    let side = ShareCardView.size.height
    let crop = CocktailIllustration.layout(
      imageSize: CocktailIllustration.masterSize, in: CGSize(width: side, height: side))
    let request = try #require(
      CocktailThumbnails.Request(name: recipe.id, drawnSize: crop.size, scale: 1))
    CocktailThumbnails.clearCache()
    #expect(CocktailThumbnails.cached(request) == nil)

    let data = try #require(await ShareCardView(subject: .recipe(recipe)).jpegData())
    let region = CGRect(x: 110, y: 100, width: 390, height: 410)
    let pixels = try artworkPixels(in: data, region: region)
    let illuminated = stride(from: 0, to: pixels.count, by: 4).count {
      Int(pixels[$0]) > 80 && Int(pixels[$0]) > Int(pixels[$0 + 2]) + 35
    }
    #expect(illuminated > 32)
    #expect(CocktailThumbnails.cached(request) != nil)

    var unpainted = recipe
    unpainted.image = .asset("missing-share-card-art")
    let fallback = try #require(await ShareCardView(subject: .recipe(unpainted)).jpegData())
    let fallbackPixels = try artworkPixels(in: fallback, region: region)
    #expect(fallbackPixels != pixels)
    #expect(
      stride(from: 0, to: fallbackPixels.count, by: 4).contains {
        max(fallbackPixels[$0], fallbackPixels[$0 + 1], fallbackPixels[$0 + 2]) > 40
      })
  }

  private func artworkPixels(in data: Data, region: CGRect) throws -> [UInt8] {
    let image = try #require(UIImage(data: data)?.cgImage?.cropping(to: region))
    let context = try #require(
      CGContext(
        data: nil, width: 16, height: 16, bitsPerComponent: 8, bytesPerRow: 16 * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    context.draw(image, in: CGRect(x: 0, y: 0, width: 16, height: 16))
    let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
    return Array(UnsafeBufferPointer(start: pixels, count: 16 * 16 * 4))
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
    #expect(named.title == "Hugo’s Cocktail Book")
    #expect(named.payload.book?.title == "Hugo’s Cocktail Book")
    #expect(named.payload.sharedBy == "Hugo")
    #expect(ShareContent.book(recipes, volumeUnit: .ml).title == "Cocktail Book")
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
