# RecipeKit

The recipe data model, its SwiftData store, and the IBA official cocktails seed.
It's a standalone pure-Swift package: `cd Packages/RecipeKit && swift test`.

Platforms: iOS 26, plus macOS 26 so the tests run on the host Mac without a simulator.

## Model

```
Recipe                       value type: Codable, Hashable, Sendable
├─ id: RecipeID              "iba.negroni" (seed) / "user.<uuid>" (later)
├─ source: .iba | .user
├─ ibaCategory?              .unforgettables | .contemporaryClassics | .newEra
├─ remixedFrom: RecipeID?    parent recipe of a remix (unused by the seed)
├─ revision: Int             content revision, starts at 1
├─ name, summary
├─ ingredients: [RecipeIngredient]
│    ├─ name, note?          "Crème de cacao" + "brown"
│    ├─ amount: Amount?      nil only for garnishes
│    └─ isOptional, isGarnish
├─ steps: [String]
├─ technique                 shake, stir, build, blend, swizzle, muddle
├─ glass                     cocktail, rocks, highball, flute, copo, julepCup…
├─ ice                       none (served up), cubes, crushed, cracked, pebble
├─ tags                      baseSpirits: [BaseSpirit], flavors: [FlavorProfile], strength
├─ image: ImageReference?    .asset(name) | .file(path), nil until art lands
└─ sourceURL: URL?           the IBA page the spec came from

Amount
├─ .measured(Measure)        value, upTo? (ranges like 6–8 leaves), unit
└─ .approximate(kind, unit?) few dashes, splash, top up, to taste
```

- **Amounts are structured, never strings.** `Recipe.scaled(by:)` multiplies every
  measured amount (garnishes and "top up" stay as they are). `Measure.converted(to:)`
  converts between volume units: ml, oz, bar spoon, teaspoon, tablespoon. Ounces use
  the bar convention 1 oz = 30 ml, the basis the IBA specs are written on (22.5 ml = ¾ oz).
  Dashes, drops, leaves and so on are counts and don't convert.
- **Garnishes are ingredients** with `isGarnish = true`, so they get amounts,
  optional flags and notes like everything else. `recipe.garnishes` and
  `recipe.mixIngredients` split them.
- **Tags** are our judgement, used for browsing. `strength` is a rough
  light/medium/strong read of the spec, not a computed ABV.

### Why the user-recipe and remix fields exist now

Nothing creates user recipes or remixes yet, but changing IDs or the persisted
schema after release is the expensive part, so these are fixed now:

- **Stable, namespaced string IDs.** Seed recipes use `iba.<slug>`, so an ID is
  the same on every device and survives re-imports. Favourites, history and
  remixes can point at it safely. User recipes will use `user.<uuid>`, so the two
  can never collide.
- **`source`** tells seed rows from user rows. The importer only touches rows
  whose source is in the seed and never modifies or deletes user recipes.
- **`remixedFrom`** points a remix at its parent, so a "Mezcal Negroni" can show
  "remix of Negroni" and the Negroni can list its remixes. Editing a seed recipe
  is meant to create a remix (a `user.*` copy with `remixedFrom` set), so seed
  rows stay read-only and seed updates never overwrite a user's work.
- **`revision`** is the recipe's content version. The importer overwrites a
  stored seed recipe only when the bundled one has a higher revision, so fixing
  a spec in a later app version reaches existing installs. User edits will bump
  it too, which later lets sync pick the newer copy.

## Persistence: SwiftData

`RecipeRecord` is the `@Model`. It stores the whole `Recipe` as encoded JSON
(`payload`) plus copies of the fields we query on: `id` (unique), `name`,
`source`, `ibaCategory`, `remixedFrom`, `revision`, `strength`, and two facet
strings, `baseSpiritsFacet` (`|gin|vodka|`) and `ingredientsFacet`
(`|gin|campari|sweet vermouth|`). `RecipeRecord.facetToken("gin")` builds the
search token.

Why this shape:

- The value type stays the single source of truth for UI, seed and tests.
  Adding a field to `Recipe` doesn't need a SwiftData migration unless we want to
  query on it.
- `Amount` and `ImageReference` are enums with associated values, which
  SwiftData's composite attributes don't store reliably. A JSON payload has no
  such problem.
- Facets are strings because SwiftData crashes evaluating `contains` predicates
  on `[String]` attributes (reproduced in this package's tests). String
  `contains` on `|gin|` works and can't match "ginger".

Wiring it in the app:

```swift
let container = try RecipeStore.makeContainer()
try SeedImporter.importBundledSeed(into: container.mainContext) // every launch
```

The import is idempotent: it inserts missing seed recipes, updates ones whose
revision went up, leaves everything else alone, and reports seed recipes that
are no longer in the bundled file (`orphaned`) without deleting them. Re-running
it costs one fetch of ~100 rows, so the app can call it on every launch.

## Seed data

`Sources/RecipeKit/Resources/iba-cocktails.json`: all 102 IBA official cocktails
(34 per category) from <https://iba-world.com/cocktails/all-cocktails/>, read
2026-12-08. The file records the source URL and date, and every recipe links its
IBA page.

Specs (ingredients, measures, glass, garnish) follow IBA. Summaries and method
steps are written by us, not copied from IBA. Bump `seedVersion` when the file
changes, and a recipe's `revision` when that recipe changes.

### Interpretation notes

Where an IBA page was ambiguous or had a typo, we read it like this:

- Typos fixed: "90 Fresh Pineapple Juice" and "30 Fresh Lime Juice" (IBA Tiki) read
  as ml. Two merged lines in Three Dots and a Dash split into 7.5 ml allspice dram +
  15 ml lime. "Malbech" → Malbec. "Ron" → rum. "Gengibre" → ginger.
- Brand names kept only where IBA makes the brand part of the drink (Campari,
  Aperol, Chartreuse, Fernet-Branca, Lillet, Gosling's, Havana Club in the IBA
  Tiki). Generic where it's incidental: "Smirnoff vodka" → vodka, "Kahlúa" →
  coffee liqueur with a note.
- Rinses: absinthe in the Sazerac and Remember the Maine keeps IBA's measure and
  has the note "for rinsing the glass".
- Ice and glass come from IBA's method text. Where it doesn't say, the drink is
  served up if strained into a cocktail glass, and on the glass's usual ice
  otherwise (e.g. Singapore Sling on cubes, Mai Tai on cracked ice).
- The Whiskey Sour's "cobbler glass" maps to `goblet`, and the Canchanchara
  (traditionally a clay cup) uses `rocks` because IBA says "glass".
- Variants IBA mentions in notes (White Russian, Kir Royal, Caipiroska, Tom
  Collins…) are in the steps, not separate recipes.
