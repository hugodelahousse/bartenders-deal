<p align="center">
  <img src="docs/readme/icon.png" width="120" alt="Last Word app icon">
</p>

<h1 align="center">Last Word</h1>

<p align="center"><b>The classics, poured right.</b><br>A cocktail app for iPhone.</p>

<p align="center">
  <img src="docs/readme/tonight.jpg" width="24%" alt="What can I make tonight? The drinks your bottles make">
  <img src="docs/readme/recipe.jpg" width="24%" alt="Over 180 classic cocktails: the Mojito's recipe page">
  <img src="docs/readme/make-it.jpg" width="24%" alt="Learn how to make it: a Mojito step, also on the Lock Screen">
  <img src="docs/readme/taste.jpg" width="24%" alt="Drinks you'd like, from your bar and your favorites">
</p>

Last Word is a cocktail book for home bars: every drink on the IBA list and the classics
that never made it, made to read at arm's length with a shaker in your other hand.

**What can I make tonight?** Open the app and it lists the drinks your bottles can make, best
first. Then come the ones that work with a substitute, and the ones a single bottle away.

**Can I make it?** Search for a drink and each result tells you: can make, with a substitute, or
what's missing. One tap puts the missing bottle on your shopping list.

**One step at a time.** Tap Make it and each step fills the screen, quantities inline, scaled to
your servings in ml or oz. The current step stays on your Lock Screen.

**Drinks you'll love.** Search learns your taste from your bar and the drinks you love. Ask for
"a Negroni, but lighter", and see which bottle to buy next.

---

### Developers

Native SwiftUI, iOS 26+, Swift 6. Start with [AGENTS.md](AGENTS.md).

Releasing: `git tag v0.x.y && git push origin v0.x.y` uploads that build to TestFlight
([`.github/workflows/testflight.yml`](.github/workflows/testflight.yml), which runs
[`scripts/testflight`](scripts/testflight); the same script works on a Mac with an App Store
Connect API key). See AGENTS.md, "Releasing".
