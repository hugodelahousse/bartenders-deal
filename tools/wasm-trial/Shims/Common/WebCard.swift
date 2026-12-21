// The card for the web, as Hugo asked for it on #218: no line of text above the riso drink, and
// only `margin` between the top of the card and the drink. The card's height follows the drink, so
// a coupe's is shorter than a highball's.
nonisolated(unsafe) var webCard = false

/// How much to cut off the top of the 300 x 400 card.
func webCardCut(_ m: DrinkModel, _ v: PlateView, margin: Double) -> Double {
  webCard ? max(0, v.by - m.top * cosTilt * v.s - margin) : 0
}
