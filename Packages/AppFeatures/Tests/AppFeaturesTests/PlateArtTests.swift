import CocktailPlates
import Testing

@testable import AppFeatures

@MainActor
@Suite struct PlateArtTests {
  @Test func recipeArtCarriesEveryStyle() {
    let negroni = Fixtures.recipe("iba.negroni")
    guard case .recipe(let art) = Artwork.recipe(negroni) else {
      Issue.record("expected recipe art")
      return
    }
    #expect(art.slot == .glass)
    #expect(art.plate.name == "Negroni")
    #expect(art.plate.glass == .fluted)
  }

  /// The detail page shows the whole plate card; other slots draw the drink alone.
  @Test func onlyTheCardSlotShowsThePlateCard() {
    let negroni = Fixtures.recipe("iba.negroni")
    #expect(Artwork.recipeCard(negroni).showsPlateCard)
    #expect(!Artwork.recipeHero(negroni).showsPlateCard)
    #expect(!Artwork.recipe(negroni).showsPlateCard)
  }

  /// Seed recipes are numbered in catalogue order (IBA, then classics); the user's own aren't.
  @Test func seedRecipesAreNumbered() {
    #expect(RecipePlates.spec(Fixtures.recipe("iba.negroni")).number == "061")
    var mine = Fixtures.recipe("iba.negroni")
    mine.id = "user.my-negroni"
    #expect(RecipePlates.spec(mine).number == "")
  }

  /// Nearby slot sizes share an image; the shape follows the slot.
  @Test func slotsShareImages() {
    let spec = RecipePlates.spec(Fixtures.recipe("iba.negroni"))
    func request(_ w: Double, _ h: Double) -> PlateRequest {
      RecipePlates.request(
        spec, slot: .glass, style: .engraved, size: .init(width: w, height: h), scale: 3)
    }
    #expect(request(179, 178) == request(185, 178))
    #expect(request(44, 56).layout != request(179, 178).layout)
    #expect(request(179, 178).ground == PlateGround.black.untextured.clear)
  }
}
