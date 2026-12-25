# Changelog

What changed for people using Last Word, newest first. A version's section is its App Store
"What's New" and its TestFlight "What to Test": `scripts/whats-new <version>` prints it ready to
paste.

How to keep it (AGENTS.md, Releasing):
- A PR that changes something a user can see or feel adds a line under **Unreleased**, in the
  same PR. Write what they'll notice, not how it was built: "Ounce measures keep a drink's
  proportions", not "Round ounce pours together". Scripts, tests, docs and refactors get no line.
- One line per change, starting with what changed. Plain words, no slogans (the listing check
  holds every section to the App Store copy's rules).
- Releasing: rename **Unreleased** to `<version> (<date>)` and start a new empty **Unreleased**
  above it, in the commit you tag. `scripts/testflight` refuses a version without a section.

## Unreleased

- Last Word speaks French: the app, its recipes and ingredients follow your iPhone's language, with
  amounts in centilitres. Search finds drinks and ingredients by their French or English names.

## 1.1.0 (2026-12-22)

- The Kir Royale is now the Kir Royal, its French name. Searching for either still finds it.
- Last Word fills the screen on iPad. Your recipes stay on the left while the drink you picked opens
  beside them.
- Made for iPhone Duo. Open it like a book and the two pages meet at the fold. Stand it on the
  counter and the drink is upright, with the step and Next on the flat half.
- Closed, iPhone Duo works on its side too: stand it up and the drink sits next to its recipe or
  the step you're on.
- Fold, unfold or turn iPhone Duo while making a drink and you stay on the same step, timer included.
- On iPad and an open iPhone Duo, Ingredients shows your shopping list beside your shelf, and Search
  shows more drinks at once.
- With a keyboard, the arrow keys move through the steps of a drink, Command-Return starts making it
  and Command-N starts a new recipe.

## 1.0.0 (2026-12-21)

- Search on your Home Screen shows each cocktail with its own drawing, and tapping one opens its
  recipe.
- Siri shortcuts are gone, so searching for Last Word on your Home Screen stays tidy. Every
  cocktail still shows up there.
- Describe It no longer makes up a drink when there's no recipe in what you said.
- VoiceOver reaches the buttons beside the Recipes and Ingredients titles: new recipe, the shelf
  scanner and the bar switcher.
- Describe a recipe in ounces and it stays in ounces, if that's what you use.
- Scan a menu and the amounts come in ml or oz, whichever you use.
- Make a drink again and Last Word asks how it was afresh. Your last answer stays until you give a new one.
- Without camera access, scanning a menu or your shelf says how to turn it on.
- At the largest text sizes, Make it and the finish screen's buttons stay whole and on the screen.
- The recipe editor, make mode, the starter shelves and a recipe's notes read whole at the largest
  text sizes.
- VoiceOver says "A little" for a taste with a short bar, and reads each taste once.
- With Reduce Motion on, switching bars, units or servings, and undoing, no longer slide or roll.
- Last Word opens faster.
- With only an ingredient or two in your bar, Recipes shows popular drinks to aim for.
- Empty pages show a faded cocktail instead of a glowing symbol.
- Search forgives typos: "margerita" finds the Margarita and "negorni" the Negroni.
- Describe a drink with a spirit or a method, like "bitter and stirred with gin", and the drinks
  that have them come first.
- Remix opens in ounces if that's what you use, with the measures the recipe page shows.

## 0.5.0 (2026-12-20)

- In Engraved, watch each step as you make a drink. Tap the illustration to replay it.
- The Bloody Mary comes in a tall glass, over ice.
- Find a drink by its other names: search "Aperol Spritz", "Rum and Coke" or "Brandy Alexander".
- 38 more cocktails, including the Limoncello Spritz, Tom Collins, Strawberry Daiquiri and Pegu Club.
- Scan a cocktail menu: Last Word reads the photo on your iPhone and drafts a recipe for each
  drink, for you to check and save.
- Import a recipe from a link: paste it in Describe It and Last Word reads the page on your iPhone,
  fills in the recipe for you to check, and credits the site.
- Share a recipe's page from Safari to Last Word, and it opens in the app ready to check.
- Ounce measures keep a drink's proportions, anchored to the base spirit, and highballs show an
  estimated top-up for the soda or tonic.
- Switch between ml and oz right above a recipe's ingredients, or by tapping any amount.
- Ingredients you add to your own recipes start in the unit you use, ml or oz.
- Foam sits in the glass as one layer in the drink drawings, most visibly on an Espresso Martini.
- Bottles in Ingredients are drawn as generic bottles, without brand labels.
- Ingredient names no longer show up twice in recipes and in the ingredient picker.
- About Last Word, at the foot of Ingredients: the version, privacy policy, support and terms,
  your sharing name and iCloud status.
- Share Favorites now sits on the Favorites count in Search, where you can reach it.
- Share links now use lastwordbar.app. Links you sent before still open.
- Friends without the app can read every recipe in the favorites you share, not only their names.
- Recipe rows drop the strength meter. Strength is still on the recipe page and in the filters.
- The Painted art style is gone: drinks are drawn in Riso or Engraved, and the app is a much
  smaller download.
- Recipes found in Spotlight match their ingredients, and the recipe page works with Handoff
  and with Siri's on-screen awareness.
- After you've made a few drinks and tapped Again on one, Last Word may ask for a rating, at
  most once per version.

## 0.4.0 (2026-12-17)

- An empty bar shows "Start your bar": two starter kits you add in one go, and popular drinks
  with what each one needs.
- Favorites: one heart for the drinks you love, from the first launch to the end of make mode.

## 0.3.3 (2026-12-16)

- The shopping list is its own screen: tick bottles into the basket at the shop, see what each
  bottle is for, share the list, and keep it in sync through iCloud.
- The recipe page puts the name over the drink, one line saying which of your bars can make it,
  and ml or oz in the "…" menu.

## 0.3.2 (2026-12-11)

- Taps on the Recipes and Ingredients titles work again.

## 0.3.1 (2026-12-10)

- Section headers in Recipes and Ingredients stay at the top while you scroll.
- Opening a drink zooms from its picture in the row.

## 0.3.0 (2026-12-10)

- Each ingredient has a page: what it is, brands worth looking for, and the drinks it's in.
  Tapping a bar row opens it.
- Recipes and Ingredients scroll more smoothly.
- Riso drawings print cleaner, including behind the Dynamic Island.

## 0.2.0 (2026-12-10)

The first TestFlight build named Last Word.

- First launch walks you through stocking your bar in about a minute, every step skippable.
- Recipes lists what you can make tonight, then drinks with a substitute, then drinks one bottle
  away.
- Search says whether you can make each drink, or what's missing.
- Explore by taste in Search: your taste, drinks you'd like, the bottle to buy next, and plain
  phrases like "like a Negroni, but lighter".
- Every drink has a curated taste, and your own recipes get a taste picker.
- Make mode's Live Activity shows the step with its measures and a Next button, and what to
  pour now in the Dynamic Island.
- New recipes open straight in the editor, with "Describe it" to fill it in from your words.
- Riso is the default art style and app icon.
