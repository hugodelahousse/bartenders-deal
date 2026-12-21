// The landing page (#215): the app in the order of its user journeys (docs/user-journeys.md), with
// the App Store screenshots (`scripts/site-assets`). Its copy follows the store listing
// (docs/store/app-store.md): when a feature goes or changes there, change it here too.
import { spiritPages } from "./catalog.ts";
import { getTheApp, render } from "./layout.ts";
import { appSchema, jsonLD, SITE } from "./seo.ts";

const styles = `
.hero h1 { font-size: clamp(56px, 18.4vw, 120px); line-height: .88; text-wrap: wrap; }
.hero .intro { display: grid; gap: 20px; margin: 24px 0 40px; }
.hero .intro > p:first-child { font-size: 20px; line-height: 1.45; max-width: 34em; margin: 0; }
/* The bar every glass and phone on the page stands on. */
.stands { border-bottom: 1px solid var(--line); }
.glasses img { width: 100%; }
.journey { padding-top: 72px; }
.journey h2, .more h2, .get h2 { font-size: clamp(42px, 11vw, 64px); line-height: .94; margin-bottom: 16px; }
.journey .copy p { max-width: 36em; }
.shots { display: flex; align-items: flex-start; gap: 16px; margin: 32px calc(var(--gutter) * -1) 0;
  padding: 0 var(--gutter); height: 470px; overflow: auto hidden; scroll-snap-type: x mandatory;
  scroll-padding: 0 var(--gutter); scrollbar-width: none; }
.shots::-webkit-scrollbar { display: none; }
.phone { flex: none; width: 270px; border: 7px solid #1f1e25; border-radius: 44px; overflow: hidden;
  background: #000; box-shadow: 0 0 0 1px #5a5764; margin-top: 1px; scroll-snap-align: start; }
.phone img { width: 100%; }
.lock { flex: none; width: 320px; border-radius: 24px; margin-top: 96px; scroll-snap-align: end;
  border: 1px solid #3a322b; }
.more { padding-top: 72px; }
.more dl { display: grid; gap: 28px 48px; margin: 24px 0 0; }
.more dt { font-weight: 600; }
.more dd { margin: 4px 0 0; color: var(--muted); max-width: 34em; }
.get { margin-top: 80px; }
.get .muted { margin: 16px 0 0; }
@media (min-width: 900px) {
  .top { min-height: 88px; }
  .hero h1 { font-size: min(14.2vw, 160px); max-width: 7.2em; }
  .hero .intro { grid-template-columns: 1fr auto; align-items: end; gap: 48px; margin: 32px 0 64px; }
  .journey { display: grid; grid-template-columns: 1fr 602px; gap: 56px; align-items: center; padding-top: 112px; }
  .shots { margin: 0; padding: 0 1px; height: 580px; gap: 32px; overflow: hidden; }
  .phone { width: 284px; border-radius: 50px; border-width: 8px; }
  .phone + .phone { margin-top: 72px; }
  .phone:only-child { margin-inline: auto; }
  .lock { width: 316px; margin-left: -32px; margin-top: 150px; }
  .more { padding-top: 112px; }
  .more dl { grid-template-columns: 1fr 1fr; }
  .get { margin-top: 112px; }
}
`;

interface Shot {
  file: string;
  alt: string;
}

const phone = ({ file, alt }: Shot, eager = false) =>
  `<div class="phone"><img src="/screens/${file}.webp" width="660" height="1434" alt="${alt}"${eager ? "" : ' loading="lazy"'}></div>`;

const journey = (title: string, copy: string, shots: string) => `
<section class="wrap journey">
<div class="copy"><h2>${title}</h2>${copy}</div>
<div class="shots stands" tabindex="0" role="group" aria-label="Screenshots">${shots}</div>
</section>`;

export function landingPage(live: boolean): string {
  const description =
    "Last Word is a cocktail recipe app for your home bar. Tick the bottles you own, see which drinks you can make tonight, then make one a step at a time. For iPhone.";
  const body = `<main>
<section class="hero">
<div class="wrap">
<h1>Make drinks from your home bar</h1>
<div class="intro">
<p>Last Word is a cocktail recipe app for iPhone. Tick the bottles you own and it lists the drinks
you can make tonight, then shows the recipe one step at a time.</p>
${getTheApp(live)}
</div>
</div>
<div class="glasses stands"><div class="wrap"><picture>
<source media="(min-width: 700px)" srcset="/drinks-wide.webp" width="3250" height="560">
<img src="/drinks.webp" width="1269" height="560" alt="Cocktails as the app draws them: a Mojito, a Negroni, a Paper Plane and a Hurricane" fetchpriority="high">
</picture></div></div>
</section>
${journey(
  "What can I make tonight?",
  `<p>Pick bottles from the list, add a starter kit, or scan your shelf with the camera. Last Word
lists the drinks you can make now, closest to your taste first.</p>
<p class="muted">Below those are the drinks a substitute covers, then the ones that are one bottle
away. You can keep more than one bar, say your own and a friend’s.</p>`,
  phone({ file: "tonight", alt: "The Recipes screen: the drinks a home bar can make, each with its method, time and taste" }, true) +
    phone({ file: "bar", alt: "The Ingredients screen: limes, lemons, gin and vodka ticked as owned" }),
)}
${journey(
  "Search by name or ingredient",
  `<p>Each result says whether you can make it, or what’s missing. You can also describe what you
want: “like a Negroni, but lighter”.</p>
<p class="muted">Every classic has exact measures, in ml or oz, and its own drawing.</p>`,
  phone({ file: "search", alt: "Search results for lime, each drink saying what’s missing to make it" }) +
    phone({ file: "recipe", alt: "The Mojito recipe: a drawing of the drink, then each ingredient with its measure" }),
)}
${journey(
  "Learn how to make it",
  `<p>Each step fills the screen and includes its measures, for one drink or several. Steps where
you stir or shake have a timer.</p>
<p class="muted">The current step also shows on your Lock Screen and in the Dynamic Island, so you
don’t have to unlock your phone with wet hands.</p>`,
  phone({ file: "make-it", alt: "Step 1 of a Mojito in large type: lightly press 6 mint sprigs with 2 tsp sugar and 20 ml lime juice" }) +
    `<img class="lock" src="/screens/lock-screen.webp" width="720" height="285" loading="lazy" alt="The same step on the Lock Screen, with a button for the next one">`,
)}
${journey(
  "Drinks you’d like",
  `<p>Last Word works out your taste from your favorites and the drinks you make, and suggests
others you’d probably like.</p>
<p class="muted">It also shows which bottle to buy next: the one that adds the most drinks you’d
like. Missing bottles go on a shopping list.</p>`,
  phone({ file: "taste", alt: "Your taste from sweet to fruity, then drinks you’d like" }),
)}
${journey(
  "Your recipes, and your friends’",
  `<p>Type, paste or dictate a recipe, photograph a cocktail menu, or import one from a link. Last
Word reads it on your iPhone and fills in the recipe for you to check.</p>
<p class="muted">Send a recipe, or all your favorites, as a link. Friends with the app can add it
to their recipes. Anyone else can read it in a browser.</p>`,
  phone({ file: "menu", alt: "A new recipe filled in from a menu photo, ready to check" }) +
    phone({ file: "share", alt: "Sam’s favorites, five shared cocktails ready to add" }),
)}
<section class="wrap more">
<h2>Read the recipes here</h2>
<p>Every classic in the app also has a page on this site, with its measures in ml and oz.</p>
<nav class="shelf" aria-label="Cocktails"><a href="/cocktails">All cocktails</a>${spiritPages.map((s) => `<a href="/cocktails/${s.slug}">${s.short}</a>`).join("")}</nav>
</section>
<section class="wrap more">
<h2>Good to know</h2>
<dl>
<div><dt>No accounts, no ads, no tracking</dt>
<dd>Your bars, recipes and notes stay on your iPhone and in your own iCloud. The
<a href="/privacy">privacy policy</a> says what leaves it: a recipe you choose to share.</dd></div>
<div><dt>Works with Spotlight</dt>
<dd>Search for a cocktail or an ingredient on your Home Screen and open the recipe from there.</dd></div>
<div><dt>For iPhone, on iOS 26 or later</dt>
<dd>Filling in a recipe from a description, scanning a shelf and searching in your own words work
best on an iPhone with Apple Intelligence.</dd></div>
<div><dt>For adults of legal drinking age</dt>
<dd>Recipes and strengths are guides. Know your limits.</dd></div>
</dl>
</section>
<section class="wrap get">
<h2>Get Last Word</h2>
${getTheApp(live)}
</section>
</main>`;
  return render(
    {
      title: "Last Word: Cocktail Recipes for Your Home Bar",
      description,
      path: "/",
      social: {
        image: { url: `${SITE}/landing.jpg`, alt: "Make drinks from your home bar: a row of cocktails as the app draws them" },
      },
      banner: {},
      schema: jsonLD(appSchema(live)),
      action: `<a class="pill" href="/cocktails">Cocktails</a>`,
      styles,
      body,
    },
    live,
  );
}
