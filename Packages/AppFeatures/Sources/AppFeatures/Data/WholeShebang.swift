import RecipeKit

#if DEBUG || AUTOMATION

extension Fixtures {
  /// A long-form Make It example, entered exactly like a blank editor draft.
  public static var wholeShebang: Recipe {
    var draft = RecipeDraft.new(id: "user.ed3c629c-eb4f-41ea-9017-4fd7ccb57b98")
    draft.name = "The Whole Shebang"
    draft.summary =
      "A pineapple rum highball with honeyed black tea, mint and a ginger kick. Sip through the coconut foam or turn the glass for a little salt."
    draft.technique = .shake
    draft.glass = .highball
    draft.ice = .pebble
    draft.ingredients = [
      .init(name: "Black tea", quantity: "30", note: "Brew it double strength"),
      .init(name: "Honey", quantity: "10"),
      .init(name: "Mint", quantity: "6", unit: .measure(.leaf)),
      .init(name: "Aged rum", quantity: "45"),
      .init(name: "Fresh lime juice", quantity: "20"),
      .init(name: "Pineapple juice", quantity: "35"),
      .init(name: "Angostura bitters", quantity: "2", unit: .measure(.dash)),
      .init(name: "Ginger beer", quantity: "30"),
      .init(name: "Grenadine", quantity: "5"),
      .init(
        name: "Sparkling water", quantity: "30", note: "Chilled, on the side", isOptional: true),
    ]
    draft.garnishes = [
      .init(name: "Sea salt rim", unit: .none),
      .init(
        name: "Coconut foam", quantity: "15", unit: .measure(.ml),
        note: "Lightly whip cold coconut cream until it just holds its shape"),
      .init(name: "Orange bitters", quantity: "3", unit: .measure(.drop)),
      .init(name: "Mint sprig", unit: .none),
      .init(name: "Lime wedge", unit: .none),
    ]
    draft.steps = [
      "Warm a heatproof mixing glass with hot water, then pour it out.",
      "Stir the honey into the hot black tea until dissolved. Let it cool.",
      "Pulse the pineapple juice into the tea with a milk frother until frothy.",
      "Add pebble ice and stir for 10 seconds to chill.",
      "Strain the chilled tea into a shaker.",
      "Empty the spent ice from the mixing glass.",
      "Rim half the highball with a lime wedge and fine sea salt.",
      "Gently muddle the mint in the shaker with the tea.",
      "Add the aged rum and fresh lime juice to the shaker.",
      "Dash the Angostura bitters into the shaker.",
      "Add pebble ice and shake hard for 10 seconds.",
      "Fine strain into the highball over fresh pebble ice.",
      "Top with ginger beer and stir once, gently.",
      "Drizzle the grenadine down the inside of the glass so it sinks.",
      "Top with more pebble ice, leaving room for the foam.",
      "Spoon a generous cap of lightly whipped coconut foam over the ice.",
      "Dot the foam with three drops of orange bitters.",
      "Garnish with a mint sprig and lime wedge. Serve with a straw and optional sparkling water on the side.",
    ].map { .init(text: $0) }
    return draft.recipe()
  }
}

#endif
