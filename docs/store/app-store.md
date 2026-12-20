# App Store listing (1.0)

The copy for App Store Connect (#186, epic #188), final for review. Each field's text is the
fenced block under its heading: paste it as is. `store/listing.test.ts` checks the limits and the
keyword rules (`scripts/test` runs it), so edit here and run that. The screenshot captions are in
`store/frames.json` and read as one set with this copy.

Rules the copy follows:
- Every claim is something 1.0 ships. When a feature goes or changes, change the copy with it.
- No "IBA" anywhere in the listing (a third party's trademark, guideline 2.3.7), no brand or
  competitor names, no drinks named after a brand.
- Search indexes the name, subtitle and keywords together: a word in one of them is wasted in
  another. The App Store also matches singular and plural, so a plural of a word already used
  adds nothing.

## Name (≤30)

```text
Last Word: Cocktail Recipes
```

"Last Word" is the app; "Cocktail Recipes" is the category's biggest search, and most of the
category leads with it. The record name "Last Word - Bar tracker" can change until submission.

## Subtitle (≤30)

```text
Make Drinks From Your Home Bar
```

The pitch in one line (journey 1, "what can I make right now?"), and it carries the second-biggest
searches: home bar, drinks, make (as in "what can I make").

## Keywords (≤100)

```text
mixology,bartender,negroni,margarita,mojito,daiquiri,gin,whiskey,bourbon,rum,tequila,mezcal,shaker
```

Not repeated from the name or subtitle (last, word, cocktail, recipe, make, drink, from, your,
home, bar). Chosen for what home bartenders type that the name and subtitle don't cover: the craft
(mixology, bartender, shaker), the spirits people shop their bar by, and the most-searched generic
classics. Left out on purpose: "martini" (also a vermouth brand), "IBA", any brand, and words Apple
adds for free (app, iPhone, free) or that the category name covers (food).

## Promotional text (≤170)

Can change any time without a new build. Use it for seasonal notes later.

```text
Tell it what's on your shelf and see what you can make tonight. Then make it one step at a time, with the next step waiting on your Lock Screen.
```

## Description (≤4000)

The first three lines show before "more": they say what it is, the hook, and the size of the
book.

```text
The cocktail book for your home bar. Tell Last Word which bottles you have and it shows what you can make tonight, then walks you through the drink one step at a time.

More than 140 classic cocktails, from the Negroni and the Daiquiri to the bartender's favorites, each with exact measures and its own drawing.

WHAT CAN I MAKE TONIGHT?
Tick the bottles on your shelf, start from a starter kit, or scan the shelf with your camera. Last Word lists the drinks you can make now, ranked for your taste, then the ones a substitute covers ("Bourbon for rye whiskey"), then the ones a single bottle away. Keep separate bars for home, the cabin or a friend's place.

FIND ANY DRINK
Search by name or ingredient, and every result says whether you can make it or what's missing. Or search in plain words: "like a Negroni, but lighter".

MAKE IT, STEP BY STEP
One big step at a time, with the measures right in the step, for one drink or a round, in ml or oz. A timer when it's time to stir or shake. The current step stays on your Lock Screen and in the Dynamic Island, so you never unlock your phone with sticky fingers.

DRINKS YOU'LL LIKE
Last Word learns your taste from your favorites and the drinks you make, suggests what you'll like next, and tells you which bottle to buy to unlock the most of them. Your shopping list comes with you to the store.

MAKE IT YOURS
Save favorites, remix a classic into your house version, and keep notes on every drink. Add your own recipes: type, paste or dictate one the way you'd scribble it on a napkin, or snap a cocktail menu, and Last Word fills in the recipe on your iPhone.

SHARE A DRINK
Send a recipe, or all your favorites, as a link with a preview card. Friends add it to their own recipes in one tap, or read it in any browser.

ASK SIRI
"What can I make with Last Word?" "How do I make a Daiquiri in Last Word?" Your drinks show up in Spotlight too.

TWO WAYS TO DRAW A DRINK
Riso prints every drink in bright spot inks; Engraved draws it in fine white lines. The app icon changes with it.

PRIVATE BY DESIGN
No account, no ads, no tracking. Your bars, recipes and favorites stay on your iPhone and sync through your own iCloud.

Reading a menu and filling in a recipe from your words work best on an iPhone with Apple Intelligence.

Last Word is for adults of legal drinking age. Please drink responsibly.
```

## What's New

App Store Connect doesn't show this field for an app's first version. For the first update:

```text
Thanks for making drinks with Last Word. This update fixes bugs and polishes the details. Ideas or a recipe that looks wrong? Write to support@lastwordbar.app.
```

## Category

- **Primary: Food & Drink.** It's a recipe app for drinks; that's where people browse for one,
  and where the other cocktail apps compete (the chart is reachable, unlike Reference or
  Utilities, where a cocktail app is noise).
- **Secondary: Lifestyle.** Home bartending is a hobby and an evening ritual (hosting, a drink
  with friends), not a cooking task. Lifestyle is the category such hobby apps sit in, and the
  app is age-rated 18+ like most of its neighbors there.

## URLs

| Field | Value |
|---|---|
| Support URL | `https://lastwordbar.app/support` |
| Marketing URL | `https://lastwordbar.app/` |
| Privacy Policy URL | `https://lastwordbar.app/privacy` |

## Search outside the App Store

- **Share pages** (`web/share-worker`): every shared recipe page has a title, description, Open
  Graph and Twitter cards with the preview card, `schema.org/Recipe` JSON-LD, a canonical URL on
  `lastwordbar.app`, and a Smart App Banner (`apple-itunes-app`, app id 6845817268) that offers
  the app in Safari. Shared links aren't listed in the sitemap: they're the sender's, and
  search engines only find the ones people post publicly. The landing page has the same tags and
  the banner; `robots.txt` and `sitemap.xml` list the site's own pages.
- **On the iPhone**: every recipe is in Spotlight (`RecipeEntity`, an `IndexedEntity`, with its
  ingredients as keywords). The recipe page tells the system which drink is on screen
  (`NSUserActivity` with the entity's identifier), for Handoff, Siri's on-screen awareness and
  Spotlight ranking. App Shortcuts phrases are in `App/AppShortcuts.swift`.

## Ratings

Last Word asks for a rating with the system prompt (`requestReview`), at most once per version,
only at a happy moment: after you tap "Again" on a finished drink, once you've made at least
three drinks, never on first launch or mid-recipe. The system decides whether it shows (three
times a year at most). `ReviewPrompt` holds the rule.
