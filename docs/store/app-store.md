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
mixology,bartender,mixer,liquor,spirits,alcohol,booze,shaker,party,guide,classic,happy,hour,gin,rum
```

Not repeated from the name or subtitle (last, word, cocktail, recipe, make, drink, from, your,
home, bar). General words over drink names (Hugo, on #186): the craft (mixology, bartender, mixer,
shaker), what's in the bottle (liquor, spirits, alcohol, booze, plus the two commonest spirits),
and the occasion (party, happy hour, classic, guide). Apple combines keywords, so "happy" and
"hour" match "happy hour", and "cocktail guide" or "home bar party" match across fields. Left out
on purpose: "martini" (also a vermouth brand), "IBA", any brand, and words Apple
adds for free (app, iPhone, free) or that the category name covers (food).

## Promotional text (≤170)

Can change any time without a new build. It walks the main journeys in order: what can I make,
find a drink, make it, explore by taste (docs/user-journeys.md).

```text
See what you can make with the bottles you own. Look up a drink by name. Learn how to make it, then find others that suit your taste.
```

## Description (≤4000)

The first lines show before "more": they say what the app is and what it does first. Plain
labels for headings, no slogans (edited against AI-isms by two reviewers on #186; the test bans
the usual offenders).

```text
Last Word is a cocktail recipe app for your home bar. Tick the bottles you own and it lists the drinks you can make tonight, then shows the recipe one step at a time.

More than 180 classic cocktails, including the Negroni and the Daiquiri, each with exact measures and its own drawing.

WHAT CAN I MAKE TONIGHT?
Pick bottles from the list, add a starter kit, or scan your shelf with the camera. Last Word lists the drinks you can make now, closest to your taste first. Below those are the drinks a substitute covers ("Bourbon for rye whiskey"), then the ones that are one bottle away. You can keep more than one bar, say your own and a friend's.

SEARCH
Search by name or ingredient. Each result says whether you can make it, or what's missing. You can also describe what you want: "like a Negroni, but lighter".

MAKING A DRINK
Each step fills the screen and includes its measures, for one drink or several, in ml or oz. Steps where you stir or shake have a timer. The current step also shows on your Lock Screen and in the Dynamic Island, so you don't have to unlock your phone with wet hands.

YOUR TASTE
Last Word works out your taste from your favorites and the drinks you make, and suggests others you'd probably like. It also shows which bottle to buy next: the one that adds the most drinks you'd like. Missing bottles go on a shopping list.

YOUR OWN RECIPES
Heart the drinks you like and keep notes on them. Remix a classic to save your own version. To add a recipe, type, paste or dictate it in your own words, or photograph a cocktail menu. Last Word reads it on your iPhone and fills in the recipe for you to check.

SHARING
Send a recipe, or all your favorites, as a link with a preview card. Friends with the app can add it to their recipes. Anyone else can read it in a browser.

SPOTLIGHT
Every recipe is in Spotlight. Search for a cocktail or an ingredient on your Home Screen and open the recipe from there.

Filling in a recipe from a description, scanning a shelf and searching in your own words work best on an iPhone with Apple Intelligence.

Last Word is for adults of legal drinking age. Please drink responsibly.
```

## What's New

Comes from `CHANGELOG.md`: `scripts/whats-new <version>` prints the version's section ready to
paste (App Store Connect doesn't show the field for an app's first version). TestFlight's "What
to Test" takes the same text; `scripts/testflight` prints it after an upload.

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

- **The website** (`web/share-worker`): the landing page presents the app with the store screenshots
  and this copy (change them together), with a link preview image and a canonical URL. It says
  "Coming soon to the App Store" until `APP_STORE` is switched to live on release day, which adds
  Apple's badge and the Smart App Banner (`apple-itunes-app`, app id 6845817268). `robots.txt` and
  `sitemap.xml` list the site's own pages.
- **Share pages** have Open Graph and Twitter cards with the preview card and `schema.org/Recipe`
  JSON-LD for recipe managers, but are `noindex`: they're the sender's link and can show their name.
- **On the iPhone**: every recipe is in Spotlight (`RecipeEntity`, an `IndexedEntity`, with its
  ingredients as keywords). The recipe page tells the system which drink is on screen
  (`NSUserActivity` with the entity's identifier), for Handoff, Siri's on-screen awareness and
  Spotlight ranking. There are no App Shortcuts: they cluttered search (`SiriIntents.swift`).

## Ratings

Last Word asks for a rating with the system prompt (`requestReview`), at most once per version,
only at a happy moment: after you tap "Again" on a finished drink, once you've made at least
three drinks, never on first launch or mid-recipe. The system decides whether it shows (three
times a year at most). `ReviewPrompt` holds the rule.
