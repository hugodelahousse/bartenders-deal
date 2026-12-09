import RecipeKit
import SnapshotTesting
import SwiftUI
import Testing

@testable import AppFeatures

@MainActor
@Suite struct CocktailIllustrationTests {
  private let master = CGSize(width: 1024, height: 1536)

  @Test func heroShowsTheWholeImage() {
    let rect = CocktailIllustration.layout(imageSize: master, in: .init(width: 402, height: 603))
    #expect(rect == CGRect(x: 0, y: 0, width: 402, height: 603))
  }

  @Test func squareUsesTheCardCropAt22Percent() {
    let rect = CocktailIllustration.layout(imageSize: master, in: .init(width: 200, height: 200))
    #expect(rect.width == 200)
    #expect(abs(rect.minY + 0.22 * 300) < 0.001)
  }

  @Test func wideFrameCentersTheSquareCropOnBlack() {
    let rect = CocktailIllustration.layout(imageSize: master, in: .init(width: 400, height: 200))
    #expect(rect.width == 200)
    #expect(rect.minX == 100)
    #expect(abs(rect.minY + 0.22 * 300) < 0.001)
  }

  @Test func inBetweenSlidesTowardTheCardCrop() {
    // 4:5: visible fraction 0.833 of the height, halfway between 2:3 (top 0) and 1:1 (top 0.22).
    let rect = CocktailIllustration.layout(imageSize: master, in: .init(width: 240, height: 300))
    #expect(abs(rect.minY + 0.11 * 360) < 0.001)
  }

  @Test func seededRecipesFindTheirBundledArt() {
    for id in ["iba.negroni", "iba.daiquiri", "iba.espresso-martini"] {
      #expect(CocktailIllustration.hasArt(for: id), "\(id)")
    }
    #expect(!CocktailIllustration.hasArt(for: "iba.does-not-exist"))
  }

  @Test func allBuiltInRecipesHavePaintedArt() {
    let recipes = Fixtures.library.recipes
    #expect(recipes.count == 102)
    for recipe in recipes {
      #expect(CocktailIllustration.hasArt(for: recipe.id), "\(recipe.id)")
    }
  }

  @Test func simultaneousThumbnailRequestsShareTheImage() async throws {
    let request = try #require(
      CocktailThumbnails.Request(
        name: "iba.daiquiri", drawnSize: CGSize(width: 128, height: 192), scale: 2))
    async let firstResult = CocktailThumbnails.load(request)
    async let secondResult = CocktailThumbnails.load(request)
    let (first, second) = await (firstResult, secondResult)
    let image = try #require(first)
    #expect(second === image)
  }

  @Test func artworkForRecipeUsesItsID() {
    let negroni = Fixtures.recipe("iba.negroni")
    guard case .illustration(let name, let fallback) = Artwork.cocktail(negroni) else {
      Issue.record("expected .illustration")
      return
    }
    #expect(name == "iba.negroni")
    #expect(fallback == .recipe(negroni))
    #expect(fallback.art.glass == .rocks)
  }

  @Test func thumbnailMatchesTheDrawnCardAndIsCachedBySize() async throws {
    let frame = CGSize(width: 120, height: 120)
    let rect = CocktailIllustration.layout(imageSize: master, in: frame)
    let card = try #require(
      CocktailThumbnails.Request(name: "iba.negroni", drawnSize: rect.size, scale: 3))
    #expect(card.maxPixelSize == 544)
    let image = try #require(await CocktailThumbnails.load(card))
    #expect(image.cgImage?.height == 544)
    #expect((362...363).contains(image.cgImage?.width ?? 0))
    #expect(CocktailThumbnails.cached(card) === image)

    let hero = try #require(
      CocktailThumbnails.Request(name: card.name, drawnSize: master, scale: 3))
    #expect(hero.maxPixelSize == 1536)
    let heroImage = try #require(await CocktailThumbnails.load(hero))
    #expect(heroImage.cgImage?.height == 1152)
    #expect(CocktailThumbnails.cached(card) === image)
  }

  @Test func stressCopiesKeepPaintedArtUnderUniqueRowIDs() throws {
    let rows = Fixtures.stressRecipes()
    #expect(Set(rows.map(\.id)).count == 1_000)
    let copy = try #require(rows.first { $0.id == "iba.negroni#2" })
    guard case .illustration(let name, _) = Artwork.recipe(copy) else {
      Issue.record("expected an illustration slot")
      return
    }
    #expect(name == "iba.negroni")
    #expect(CocktailIllustration.hasArt(for: name))
  }

  /// Hero, card, wide card and the placeholder fallback, side by side.
  @Test func slots() async {
    let view = VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 12) {
        ArtworkView(.cocktail(id: "iba.negroni")).frame(width: 160, height: 240)
        VStack(spacing: 12) {
          ArtworkView(.cocktail(id: "iba.espresso-martini")).frame(width: 114, height: 114)
          ArtworkView(.cocktail(id: "iba.not-yet-painted")).frame(width: 114, height: 114)
        }
        ArtworkView(.cocktail(id: "iba.french-75")).frame(width: 90, height: 135)
      }
      ArtworkView(.cocktail(id: "iba.john-collins")).frame(width: 378, height: 140)
    }
    .padding(12)
    .background(.black)
    let image = await captureReadySnapshot(
      of: view, config: .init(traits: .init(userInterfaceStyle: .dark)))
    renderSnapshot(of: image, as: .image(precision: 0.99, perceptualPrecision: 0.98))
  }
}
