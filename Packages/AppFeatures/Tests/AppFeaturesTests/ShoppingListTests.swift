import CatalogKit
import Foundation
import Testing

@testable import AppFeatures

/// The shopping list (journeys 1, 2 and 6): what's on it, the basket, check-out into the bar,
/// saving, sync and the shared text.
@MainActor
@Suite struct ShoppingListTests {
  let defaults: UserDefaults

  init() {
    let name = "tests.shoppingList.\(UUID().uuidString)"
    defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
  }

  @Test func keepsOrderAndSaves() {
    let list = ShoppingList(defaults: defaults)
    list.add("soda-water")
    list.add("lime")
    list.add("soda-water")
    #expect(list.items == ["soda-water", "lime"])
    list.toggle("soda-water")
    #expect(list.items == ["lime"])
    #expect(ShoppingList(defaults: defaults).items == ["lime"])
  }

  @Test func basketTicksAndSaves() {
    let list = ShoppingList(defaults: defaults)
    list.add("aperol")
    list.add("lager")
    list.add("rye")
    list.toggleBasket("lager")
    list.setInBasket("tequila", true)  // not on the list: ignored
    #expect(list.basket == ["lager"])
    #expect(list.toBuy == ["aperol", "rye"])
    #expect(list.inBasket == ["lager"])

    let reopened = ShoppingList(defaults: defaults)
    #expect(reopened.items == ["aperol", "lager", "rye"])
    #expect(reopened.basket == ["lager"])

    list.remove("lager")
    #expect(list.basket.isEmpty)
  }

  @Test func checkOutTakesTheBasketOff() {
    let list = ShoppingList.preview(["aperol", "lager", "rye"], basket: ["rye", "aperol"])
    #expect(list.checkOut() == ["aperol", "rye"])
    #expect(list.items == ["lager"])
    #expect(list.basket.isEmpty)
    #expect(list.checkOut().isEmpty)
  }

  @Test func untickAndClear() {
    let list = ShoppingList.preview(["aperol", "lager"], basket: ["lager"])
    list.untickAll()
    #expect(list.basket.isEmpty)
    #expect(list.items.count == 2)
    list.clear()
    #expect(list.isEmpty)
  }

  @Test func readsTheOldList() {
    defaults.set(["soda-water", "lime"], forKey: ShoppingList.legacyStorageKey)
    let list = ShoppingList(defaults: defaults)
    #expect(list.items == ["soda-water", "lime"])
    #expect(defaults.object(forKey: ShoppingList.legacyStorageKey) == nil)
    #expect(ShoppingList(defaults: defaults).items == ["soda-water", "lime"])
  }

  @Test func reloadsAnotherDevicesList() {
    let list = ShoppingList(defaults: defaults)
    list.add("aperol")
    let other = ShoppingList(defaults: defaults)
    other.add("lager")
    other.toggleBasket("aperol")
    list.reload()
    #expect(list.items == ["aperol", "lager"])
    #expect(list.basket == ["aperol"])
  }

  @Test func syncsThroughICloud() {
    #expect(PreferenceSync.keys.contains(ShoppingList.storageKey))
    let list = ShoppingList(defaults: defaults)
    list.add("aperol")
    let cloud = FakeKeyValueStore()
    PreferenceSync(defaults: defaults, cloud: cloud).push()
    #expect(cloud.values[ShoppingList.storageKey] as? String != nil)
  }

  @Test func boughtElsewhereComesOff() {
    let list = ShoppingList.preview(["aperol", "lager"])
    let home = Bar(name: "Home", ingredients: ["gin"])
    var stocked = home
    stocked.ingredients.insert("aperol")
    list.barChanged(from: home, to: stocked)
    #expect(list.items == ["lager"])

    // Switching to a bar that has lager buys nothing.
    let friend = Bar(name: "Sam's", ingredients: ["lager"])
    list.barChanged(from: stocked, to: friend)
    #expect(list.items == ["lager"])
  }

  @Test func textListsWhatsLeftToBuy() {
    let list = ShoppingList.preview(["aperol", "rye", "lager"], basket: ["lager"])
    let text = list.text(name: { $0.rawValue.capitalized }) {
      $0 == "rye" ? "e.g. Rittenhouse" : nil
    }
    #expect(text == "Shopping list\n• Aperol\n• Rye (e.g. Rittenhouse)")
  }

  @Test func shortList() {
    #expect(ShoppingListView.shortList(["Negroni"]) == "Negroni")
    #expect(ShoppingListView.shortList(["Negroni", "Americano"]) == "Negroni and Americano")
    #expect(
      ShoppingListView.shortList(["Negroni", "Americano", "Spritz", "Boulevardier"])
        == "Negroni, Americano and 2 more")
  }

  @Test func hintsWhatToLookFor() throws {
    let catalog = try #require(Fixtures.catalog)
    let rye = try #require(catalog.item("cat.whiskey.rye"))
    #expect(rye.shoppingHint == rye.lookFor)
    let campari = try #require(catalog.item("cat.campari"))
    #expect(campari.commonBrands.isEmpty)
  }
}
