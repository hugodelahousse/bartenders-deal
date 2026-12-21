# User journeys

The canonical reference for UX decisions in Bartenders Deal. Every screen exists to serve one of
the journeys below. When you change the UI, name the journey it serves, and run the checklist at
the end of this file.

This doc describes intent, not implementation. Screens will change; the journeys, the information
each step needs and the principles should not. When a design is picked or a journey changes, update
this file in the same PR.

## Who we design for

**Home enthusiasts with roughly 10–30 bottles.** They know a Negroni from a Manhattan, own a jigger
and a shaker, and make drinks for themselves and friends a few evenings a week. They are not
professional bartenders: no batching, no 200-bottle back bar, no speed rail.

What that means:
- Their bar is small, so "can I make it?" is the first question about any drink.
- They mix at a kitchen counter with wet, busy hands and a phone propped up an arm's length away.
- They like to learn (why it's stirred, what a substitute does to the drink) but not mid-pour.
- They buy a bottle every few weeks and want it to count.

## Priority journeys

Numbered as in #123, which keeps the numbers of journeys that aren't priorities yet (4 and 5).
Don't design those out, but don't optimise for them at the priorities' expense.

### 1. What can I make right now?

- **Goal:** pick a drink I can make tonight, with what's on the shelf.
- **Context:** at home, in the mood for a drink, often undecided. Wants an answer in seconds.
- **Entry points:** app launch (the first screen, the Recipes tab). At a friend's place: switch bar from the bar's name under the title.
- **Information, in order:**
  1. Drinks I can make now, best first (taste match, then effort).
  2. Per drink: can I make it (and with which substitute), strength, effort/time, a word or two
     of taste.
  3. Then drinks with substitutes, then drinks one ingredient away, grouped by that ingredient.
- **Leave out:** drinks three or more bottles away (they belong to browsing, not tonight),
  garnish nags ("No orange slice") as the headline, settings and art controls in the header.
- **Target:** answer on screen with **0 taps**; recipe open in **1**; make mode in **2**.
- **Design (picked in #123):** the Recipes screen, a "what can I make" list. Sections are Can make (ranked), With
  substitutes, and One ingredient away (grouped by ingredient, adding to a shopping list, never to
  the bar). Each row has a name and a line ("Stirred · 3 min · Bitter · Boozy" or the substitute).
  No strength meter (dropped in #203: the three ticks didn't read); strength shows as words on
  the detail screen and in filters.
  - Built in #123. The screen keeps the name Recipes (Hugo, on #131). **One bar switcher
    pattern, used everywhere:** under the title of Recipes and of Ingredients, the same quiet line
    "Home ⌄ · 21 ingredients · can make 25" (`BarLine`). The bar's name opens the bar menu
    (switch bar, Manage Bars… to add, rename or delete). It's one current bar, so switching in
    either screen switches both and re-ranks the list. No round bar button in headers. Mood chips (Bitter, Sour, Fruity, Light,
    Strong, Quick) narrow every section. Can make is ranked by the taste model, with some range
    at the top. The shopping list is its own page, pushed from a one-line
    summary at the top of Ingredients (no cart in the headers, Hugo on #179; not a sheet, so a
    bottle's page can zoom out of its row). Each bottle says what it's for at the current bar
    ("For Campari Soda, Gin Rickey and 6 more", "No substitute needed in Manhattan") and what to
    look for on the shelf. At the shop you tick bottles into the basket; "Add 2 bottles to Home"
    moves them into the bar and off the list. Below the list, "Buy next" suggests the bar's best
    one-away bottles. The list shares as plain text, follows the user through iCloud with the
    other preferences, and drops a bottle that reached the bar another way (a scan, its page).
    An ingredient's page has "Add to shopping list" under "Not in your bar".
    Every one-tap list or bar edit (a cart, a bar mark, "Add to bar", "Empty the bar", the list's
    remove, clear and check-out) shows a toast above the tab bar, "Added Aperol to your list ·
    Undo", for four seconds; shake to undo works too, with redo. Undo puts back the list and the
    bar together. Taste words name every clear profile, strongest first, two
    at most: "Bitter · Sweet" for a Gin & Tonic. Sodas count as only mildly sweet.
  - An empty bar (a skipped onboarding, a new bar) has nothing to rank, so Recipes shows **Start
    your bar** instead of the moods and sections: the two starter kits that stand on their own
    (Starting out, Home bar), each with its bottle count and what it makes ("9 bottles · Makes
    Daiquiri, Gin & Tonic and 7 more", "+9"), added in one tap with the undo toast; "Pick bottles
    one by one" opens Ingredients. Then **Popular drinks**: the twelve well-known drinks, each
    with what it needs ("Needs: Gin, Campari, Sweet vermouth").

### 2. "I want a Negroni"

- **Goal:** get to a specific drink, see whether I can make it, then make it or note what to buy.
- **Context:** I know the name (or part of it, or a misspelling). A friend asked for it, or I'm
  following a craving.
- **Entry points:** search (the tab, or Spotlight), a share link, a recipe linked from another recipe.
- **Information, in order:**
  1. Search results that already say "Can make", "Can make with a substitute" or "Missing: X".
  2. On the recipe: one line answering "can I make it?", then each ingredient's coverage
     (owned, made from something you own, a substitute and how good it is, optional, missing).
  3. The fix for what's missing: add it to the shopping list in one tap.
  4. Make it, with servings, as the page's one primary action.
- **Leave out:** a coverage legend; explanations of matching; marks on owned items that need no comment.
- **Target:** results while typing; recipe in **1 tap** after typing; make mode in **2**.
- **Design (picked in #123):** coverage on each ingredient line. A quiet mark leads each line,
  and a caption appears only when the line needs one. One status line sits under the title, and
  Make it is a labelled bottom bar with servings, not a corner icon.
  - Built in #123. Search cards say "Can make", "Can make with a substitute", "Missing: Soda
    water" or "Missing 3 ingredients" for the current bar, and nothing when the bar is empty. On
    the recipe, the status line reads "Can make it at Home", "Can make it with ⇆ Bourbon for rye
    whiskey" or "Missing: Soda water" with "Add to list" (the shopping list from J1). "You can make
    this at …" only shows when another bar makes it. Servings moved from the ingredients header
    to the Make it bar.
  - A share link opened without the app is the same recipe on the web (#215): the drink, its name,
    amounts set apart like the app's, then the method, so it can be made from that page. How to get
    the app comes after the recipe. Shared favorites open each drink in place.
  - The recipe page's top (on Hugo's review of the hero, December 2026): the drink's art with
    the name set over the foot of the glass (a size smaller than before) and no eyebrow line
    (method · glass · ice); the picture shows the glass. Under the description, one quiet line
    names every bar that makes it, substitutes included, the current bar first: "✓ Can make it
    at Home and Steven's" (tungsten check when the current bar is one of them). It replaces both
    the status line and the "You can make this at …" line under the ingredients, and is absent
    when no bar makes it. What's missing is on its ingredient line ("Not in your bar"), with "Add
    to list" at the end of the bars line. ml/oz moved to the "…" menu ("Show in oz"): you set it
    once, so it no longer takes a row; make mode keeps its own servings · units menu. It was
    too hard to find there, so a small "ml | oz" is back at the end of the "Can make it" line, over
    the amounts, without a row of its own. Tapping an ingredient's amount switches it too, and new
    lines in the recipe editor start in the unit you use.

  - Other names (#207): people know our drinks by other names, so search and Spotlight also
    match a drink's aliases ("Aperol Spritz", "Rum and Coke"). The result's card then shows the
    name you searched for, with no extra line; searching an ingredient ("vodka") never renames a
    card. The recipe page is titled with our name and lists the others in one quiet line under
    it ("Also called Aperol Spritz"), so you know you landed on the right drink.
  - Typos (#233): when nothing matches what you typed, search reads it as the closest words it
    knows ("margerita", "negorni", "mai thai"), one or two letters off. Short words must be right,
    and a search that matches anything never gets lookalikes.

### 3. Making it

- **Goal:** make the drink right, without fiddling, scrolling back or reading twice.
- **Context:** hands wet or full, phone 50 cm away on the counter, glance-and-pour. Often a second
  round at 2 servings.
- **Entry points:** Make it on the recipe; resuming from the Live Activity.
- **Information, in order:**
  1. The current step, big, with **its quantities inline** ("Pour **30 ml** gin…") at the chosen
     servings and unit. A step that pours more than three things lists them as a pour list.
  2. Where I am (step n of m) and what's next, quietly.
  3. Servings and ml/oz, changeable mid-way without leaving.
  4. A timer only where you'd otherwise count (stir, shake).
- **Finish:** the drink, "made", and one tap of feedback (again / fine / not for me) that feeds
  journey 6. Each make asks afresh; until you answer, the last make's answer stands. A note is
  optional, never required. "Again" on a third drink or later is the one
  place the app asks for an App Store rating, once per version (`ReviewPrompt`, #186).
- **Live Activity:** the same step text with inline quantities and a Next button on the Lock
  Screen; what to pour now in the compact island.
- **Leave out:** tick-every-ingredient chores, scrolling lists of finished steps, anything that
  needs two hands or precise taps, decorative motion.
- **Target:** **1 tap to start, 1 per step**; any big target advances; back is always reachable.
- **Design (picked in #123):** one step per screen.
  - Entry: a read-only "Before you start" screen, then Start.
  - Each step fills the screen, with the next step dimmed below it.
  - In Riso and Engraved, the drink takes shape in front of a quiet shelf of the recipe's ingredients.
    Each action plays once. Tap the drink to replay it. Pours into a shaker go into the open
    tin. A running timer keeps stirring or shaking in motion. Reduce Motion and recipe notes
    show a still frame. The illustration shrinks to fit beside the step number on long steps,
    leaving room for the quantities. Tapping the instruction or Next always advances.
  - A small back button, and a big Next.
  - "⌄" leaves make mode but keeps the session in the Live Activity.
  - The recipe page's method shows the same inline quantities.
  - In ounces, use a familiar base pour and adjust the other measures to suit. For a long
    drink like a Gin & Tonic, show the mixer as a top-up with an estimate for the batch.

### 6. Explore by taste: what to make or shop for

- **Goal:** find drinks I'll like, and the bottle that unlocks the most of them.
- **Context:** curious, not rushed. "Something like a Negroni but lighter", "what would I like if I
  like Daiquiris", "what should I buy next".
- **Entry points:** the Search tab before you type (Explore lives there, not in a tab of its
  own); plain-language search; a light "Like this, but…" entry on the recipe page that leads into
  Explore; feedback after making a drink.
- **Information, in order:**
  1. Your taste on a few fixed axes (sweet, sour, bitter, boozy, herbal, fruity), shown the same
     way everywhere, drinks included.
  2. Drinks you'd like, and nearby drinks with the one dimension that differs ("lighter",
     "more bitter").
  3. Bottles ranked by how many drinks *you'd like* they unlock, not raw counts.
- **Day one:** it must be good with no history.
  - Seed the profile from the bar's bottles and your favorites.
  - Offer one row of well-known drinks to tap ("Tap drinks you already love").
  - Never a questionnaire, never a gate before the page works.
- **Leave out:** star ratings, social signals, scores, a fourth tab.
- **Target:** Explore in **1 tap** (Search); from any recipe to a similar drink in **1 tap**.
- **Design (picked in #123):** an Explore page (option B) in the Search tab.
  - The search field invites plain language.
  - Then come "Your taste", "You'd like" and "Buy next".
  - Typing turns the page into results.
  - Built in #123. Before you type, above "All drinks": **Your taste** (six bars: a first guess
    from your bar, then only the drinks you chose once there are enough), **Tap drinks you already
    love** (a row of twelve well-known drinks with hearts; it stays while you're tapping through it and
    goes once your taste is clear),
    **You'd like** (cards with taste words), and **Buy next** (up to four bottles one ingredient
    away, ranked by how much you'd like the drinks they unlock; once you've chosen drinks, only
    those choices count, not what the bar already makes; the cart adds to the J1 shopping list).
  - The field reads plain taste phrases ("like a Negroni but lighter", "bitter and boozy") and
    ranks by taste; each card says how it differs, what you asked first ("Lighter · more
    herbal"). "Like X but…" also weighs the bottles a drink shares with X (its base spirit,
    bitter liqueur, vermouth; rarer bottles count more, a sibling from the same category counts
    part), so a lighter Negroni is the Americano, Sbagliato, Campari Soda or Spritz before a
    Gin & Tonic. "Search as keywords" turns that off. Other text searches as before.
    A spirit, ingredient or method named with the taste ("bitter and stirred with gin") puts the
    drinks that have it first, spirits and ingredients before the method (#233).
  - On a recipe, under the method: "Like this, but…" with three chips that move away from the
    drink (Lighter or Stronger, Drier or Sweeter, Less bitter / Less sour / More bitter). A tap
    opens Search with that phrase.
  - **The ingredient page** (#163; also J1). A bar row opens it; the mark on the row's right
    adds or removes the ingredient, and nothing else on the row does. The page goes: what it is →
    common brands, with a one-line tip on what to look for, only where the bottle matters (sweet
    vermouth yes; limes, sugar, soda and single-brand bottles like Campari no) → at the current
    bar, the same owned mark as a toggle, then drink cards: owned, the drinks your bar makes with
    it; not owned, what adding it unlocks → "Also used in": every other drink with it, closest to
    makeable first, each card saying what's missing. Each card opens in one tap. No "makes" or
    "stands in for" sections (people know limes make lime juice).
  - Selecting the Search tab still focuses the field (fast for J2); scrolling dismisses the
    keyboard and shows Explore.
- **Taste model:** CatalogKit's `Taste`, `TasteProfile` and `TasteQuery`.
  - **Human judgment is the source of truth.** A drink's taste is what people say it tastes like:
    `Recipe.taste`, six profiles (sweet, sour, bitter, boozy, herbal, fruity) from 0 to 3, several
    at once (a Gin & Tonic is bitter *and* sweet). Every seed recipe has a curated one, written as
    a bartender would describe the drink (a seed test requires it). User recipes get theirs from a
    light taste input in the editor (add, remix or edit): six chips, a tap adds a dot (a little, clearly, a lot), a fourth clears it. Until the
    user sets it, the chips show the app's guess as plain glass with "Looks right"; an untouched
    guess is never saved as theirs. It syncs with the recipe and travels in
    share links (share format version 2).
  - **Derivation is only the fallback,** for recipes without a taste (version 1 share links, older
    user recipes) and as the input's suggestion. Each catalog ingredient has a flavour and an ABV
    (`taste.json`); the estimate blends a drink's ingredients by volume, watered down by its
    technique. It stays internal: the app never presents it as fact.
  - In a row, a drink's taste words are its clear profiles, strongest first, two at most
    ("Bitter · Sweet"). "Boozy" only when it's clearly strong.
  - The profile learns from what you did: your favorites, drinks made, the after-making feedback,
    and, weakly, what your bar can make. It ranks drinks by how near they are to what you liked.
  - The search field reads plain phrases offline: "like a Negroni but lighter", "bitter and boozy".
  - Taste is never shown as a number: bars, and words ("Bitter · Boozy", "lighter").

### Making it mine: adding a recipe

- **Goal:** get a drink I make (or found) into the app, quickly, without a form fight.
- **Entry points:** "+" in Recipes.
- **Design (#146):** "+" opens the editor directly, no chooser. A quiet icon in its title bar
  ("Describe it") opens a text field: type, paste, or dictate with the keyboard's mic. The text
  is read into the form and only fills what's still empty. Anything you filled in by hand stays,
  and a line says which parts were kept. The method's step numbers match the recipe page's. The drink's art (current
  style) and name close the form, like make mode's finish screen.
- **From a link (#205).** Describe It also takes a link: paste it (Paste reads a link right away)
  or type it and tap Import. The phone opens the page itself, with no server of ours, and reads
  its recipe data, or its ingredient list when it has none. An untouched form becomes the page's
  recipe with the guesses highlighted, as with a menu; a form you started keeps what you filled
  in. A line names the site, and the saved recipe links to it. Pictures are never imported. When
  a site refuses apps or has no recipe we can read, the sheet says so and asks for the text.
  Three taps from "+" to review: Describe It, Paste, done.
- **From Safari (#205).** Share › Last Word on a recipe's page opens the app with the
  recipe ready to review (two taps). If iOS won't switch apps, it says so and the recipe opens
  the next time the app does. The app reads the page as Safari shows it, so this also works on sites that refuse apps.
  It never opens over a recipe being edited or made.
- **From a menu.** In a blank editor, Scan Menu sits beside Describe It in the top bar.
  It offers Take Photo and Choose from Library directly. Without a camera it opens the photo
  picker. The phone reads the menu locally and shows the same illustrated rows as Recipes,
  with the ingredients under each name. Pick a drink to see its original menu entry alongside
  an editable estimate for one serving. Check the spelling, pours and method. Save returns
  to the same list, where a check marks each saved drink. Done opens the last one. The photo
  stays out of the recipe and its share links.

### First launch: a stocked bar in a minute

- **Goal:** tell the app roughly what's on my shelf and land on Recipes with drinks I can make
  tonight. About a minute, every step skippable.
- **Context:** just installed it (or updated it and never saw this). Curious, not committed:
  anything that feels like a form loses me.
- **Entry points:** the first launch without the onboarding flag. That includes existing users
  who never saw it (Hugo, on #157); it works over their bar and favorites, so nothing is lost.
  Finishing or skipping sets the flag on that device and it never comes back. A share link or a
  Spotlight result at launch wins; the onboarding then waits for the next launch.
- **Information, in order:**
  1. Welcome: what the app does, in a line, over three drinks. Stock my bar, or Skip.
  2. Your shelf: starter kits first (Starting out, Home bar, Bitter & stirred, Sours &
     margaritas, Tiki), then big bottle tiles by shelf (the common ones; More bottles shows every
     shelf). "N drinks you can make" rises with every tap.
  3. Drinks you love: twelve well-known drinks to heart, the same row Explore starts from
     (journey 6), with "Your taste: Bitter · Sweet" in words as you tap. The hearts are your
     first favorites (see Favorites below).
  4. Recipes, already showing what the bar makes.
- **Leave out:** accounts, permission prompts, questionnaires, percentages, tips. No
  sharing pitch: it hasn't earned a screen.
- **Target:** a stocked bar in **2 taps** (Stock my bar, a kit); Recipes in **4**.
- **Design (picked in #157, direction A · Shelf):** three screens. Taps save as they happen, like
  the Ingredients tab. Taking a kit back out never removes a bottle the user already had, or one
  another chosen kit holds. "Starting out" is kept small (gin, vodka, rum, limes, lemons, sugar,
  soda, tonic, ginger beer: about ten drinks), since "the basics" of a stocked bar oversells a
  casual drinker; "Home bar" is the bigger set.

### Favorites: the drinks I love

- **Goal:** keep my go-to drinks one tap away, and have the app learn from them.
- **Context:** I already know a few drinks I love (onboarding asks), I find more by making them
  ("Again") and browsing, and I come back to them on a normal evening: "which of my favorites can
  I make tonight?", or "what do I buy to make my favorites?".
- **One concept, one symbol:** a favorite is a heart (♥), everywhere. No separate bookmarks,
  "saved" lists or likes. Favorites sync with iCloud (they're `RecipeBook` in code and in the share
  format). Hearts from before (onboarding and Explore, kept on the device) moved into them once.
- **Where you add one:** onboarding's "Drinks you love"; Explore's "Tap drinks you already love";
  the heart in a recipe's top bar; swiping a Recipes row right; long-pressing a Search card;
  "Again" after making a drink (the finish screen then says "♥ In your favorites"; taking "Again"
  back takes it back). A shared book of drinks imports into Favorites.
- **Where you find them:**
  - Recipes (J1): a **♥ Favorites** chip in the mood row (after Any) narrows every section to
    favorites: Can make, With substitutes, One ingredient away (so the shopping list follows what
    you love) and, only here, **Missing more** for favorites two or more bottles away, so every
    favorite has a place. A favorite's row carries a glyph-sized heart after its name, in every
    mood.
  - Search: a **♥ Favorites N** chip, and a heart on each favorite's card.
  - Share: with Search's ♥ Favorites chip on, "Share" on its count line sends "Hugo's
    Favorites". (Search has no toolbar: selecting the tab activates the field, #194.) The name
    shares carry and the iCloud status are in About, at the foot of Ingredients.
- **Taste:** a favorite is the strongest signal "Your taste" and the Can make ranking learn from,
  as strong as "Again".
- **Leave out:** a Favorites tab (a fourth tab), counts on the Recipes chip, ratings or stars,
  manual ordering.
- **Target:** heart a drink in **1 tap** from its page or a row; favorites I can make tonight in
  **1 tap** from launch.

### Not a journey: About

The version, the sharing name and iCloud status (#194), the privacy policy, support, terms and
credits (#183) live in a sheet behind a quiet
"About Last Word" line at the foot of Ingredients, after its last action. Never in a header, a
tab or a journey's path.

## UI principles

- **Relevant information first.** Each screen answers its journey's question above the fold;
  everything else is a scroll or a tap away. If something doesn't help the journey, cut it.
- **Slick, premium, restrained.** Few elements, generous space, one accent (tungsten) for what
  matters (quantities, the current step, the primary action). One primary action per screen.
- **Precise, not cartoony.** Real quantities, tabular figures, honest words ("Squeeze the
  limes", "Missing: Soda water"). No mascots, confetti, badges or exclamation marks.
- **Match quality is words, never numbers.** No percentages or scores anywhere. Follow #121's
  patterns (`CoverageText`); don't invent new ones:
  - A substitute: **"⇆ Bourbon for rye whiskey"**: a small tungsten swap glyph leading, then what
    you pour "for" what it replaces. Several share one glyph, with commas between them
    ("⇆ Bourbon for rye whiskey, Aperol for Campari"). Under a recipe line, the relationship's
    note follows ("⇆ Bourbon for rye whiskey · rounder, sweeter"); a last resort adds "in a
    pinch".
  - VoiceOver reads it in words: "Bourbon instead of rye whiskey".
  - Other lines: "Squeeze the limes" (made from what you own), "Your White rum works", "Not in
    your bar". Fit labels: "Perfect swap", "Close match", "Works", "In a pinch".
- **Icons inside text are glyph-sized, never louder than the words.** About the text's x-height,
  sitting on its baseline, at its weight. An accent colour is allowed when it marks the kind of
  line (the swap glyph); a bigger size or a heavier weight is not.
- **Read at arm's length when making.** Step text is large; the target to advance is huge; nothing
  in make mode needs a precise tap.
- **Quiet when fine, loud when it matters.** Owned ingredients get a soft mark; a missing one gets
  the warning hue. Only blockers interrupt.
- **Show, don't explain.** If a screen needs a legend or a tip, redesign it.
- **The bar is what you bought.** Derived items and substitutes are shown as such (#121), never
  silently treated as owned.
- **Same thing, same look.** Quantities, coverage marks, strength and taste render the same in
  lists, detail, make mode and the Live Activity.

## Wide screens: iPad and iPhone Duo

Same journeys, same order of information; more room means fewer taps, not more things.

- **The list stays, the page opens beside it.** Recipes starts with tonight's top pick already open,
  so journey 1's answer takes 0 taps and make mode 1. Ingredients starts with the shopping list.
- **Fill the page, don't float in it.** A tall or square page puts the name and the drink across the
  top, then ingredients and method: side by side in landscape, stacked in portrait, where the list
  and two more columns would be three narrow ones. Only a space clearly wider than tall gets a poster
  opposite the recipe.
- **Pages meet at the fold.** On iPhone Duo nothing you read or tap sits on the crease. Stood on
  the counter, the drink is on the upright half and the controls are on the flat one (journey 3).
- **Any way up on iPhone Duo.** Closed and on its side (stood like a tent, across the counter) it's
  short and wide, so the drink goes beside the recipe or the step instead of above it. An ordinary
  iPhone stays portrait.
- **Folding or turning never loses your place:** the open drink, the step, the timer, the servings and a recipe
  being edited stay as they were.
- **The space decides, never the device.** A narrow iPad window and a closed iPhone Duo get the
  phone's page.

## Checklist before shipping a UI change

Copy this into the PR and answer each line:

1. **Journey:** which journey (1, 2, 3, 6, or other) does this serve? If none, why ship it?
2. **Hierarchy:** does the screen still show that journey's information in the order above?
3. **Taps:** does it add a tap to any journey's path? Do the target tap counts still hold?
4. **Noise:** does it add an element, label or control? What did you remove or demote for it?
5. **Consistency:** do quantities, coverage, strength and taste look and read like they do
   elsewhere (same words for match quality, no numbers, glyph-sized icons)?
6. **Context:** does it work one-handed, at arm's length (journey 3), at 2 servings and in oz?
7. **Wide screens:** does it use the room on iPad and an open iPhone Duo, and stay off the fold?
8. **Proof:** screenshots of the affected journey (`scripts/shot`), light and dark.
