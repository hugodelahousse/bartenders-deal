// The built-in cocktails' public pages (#216): /cocktails, one page per spirit, one per drink.
// Someone searched for a drink and has a shaker in the other hand: the measures and the method come
// first, the app last and quietly. Only the app's own recipes are here, never a user's or a share's.
import {
  bySlug,
  byTaste,
  cocktails,
  picture,
  popular,
  redirects,
  slugify,
  spiritPage,
  spiritPages,
  spiritPagesOf,
  type Cocktail,
  type SpiritPage,
} from "./catalog.ts";
import { escape, getTheApp, render } from "./layout.ts";
import { clip } from "./page.ts";
import { methodHTML, pourHTML, recipeStyles } from "./recipe.ts";
import { breadcrumbSchema, cocktailSchema, collectionSchema, jsonLD, SITE } from "./seo.ts";

const styles = `
.crumbs { font: 14px/1.5 var(--mono); }
.crumbs ol { list-style: none; display: flex; flex-wrap: wrap; margin: 0; padding: 0; }
.crumbs li + li::before { content: "/"; margin: 0 10px; color: var(--muted); }
.crumbs a { display: inline-block; padding: 10px 0; color: var(--muted); text-decoration: none; }
.crumbs a:hover { color: var(--paper); text-decoration: underline; }
.tiles { list-style: none; padding: 0; margin: 20px 0 0; display: grid; gap: 28px 12px;
  grid-template-columns: repeat(auto-fill, minmax(104px, 1fr)); }
.tiles a { display: block; color: var(--paper); text-decoration: none; }
.tiles img { width: 100%; }
.tiles .called { display: block; font: 800 21px/1.05 var(--title); text-transform: uppercase; margin-top: 10px; text-wrap: balance; }
.tiles a:hover .called { text-decoration: underline; text-decoration-thickness: 2px; text-underline-offset: 4px; }
.tiles .than { display: block; margin-top: 4px; }
@media (min-width: 900px) { .tiles { grid-template-columns: repeat(auto-fill, minmax(144px, 1fr)); gap: 40px 20px; } }
`;

const drinkStyles = `${recipeStyles}${styles}
.portrait { width: min(86%, 380px); margin: 4px auto 0; }
.drink h1 { margin: 18px 0 12px; }
.drink .summary { font-size: 19px; line-height: 1.45; margin: 0 0 20px; }
.facts { display: grid; grid-template-columns: 1fr 1fr; gap: 14px 20px; margin: 0; padding: 18px 0 0;
  border-top: 1px solid var(--line); }
.facts dt { font: 14px/1.4 var(--mono); color: var(--muted); }
.facts dd { margin: 0; font-size: 17px; }
.sheet h2 { margin: 44px 0 4px; }
.taste { list-style: none; margin: 14px 0 0; padding: 0; display: grid; gap: 12px 40px; }
.taste li { display: grid; grid-template-columns: 5em 1fr; align-items: center; }
.taste .meter { display: grid; grid-template-columns: repeat(3, 1fr); gap: 4px; }
.taste i { height: 10px; background: #efe7d91f; }
.taste i.on { background: var(--pink); }
.hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap; }
.similar { margin: 64px 0 48px; }
.credit { margin: 40px 0 0; font-size: 15px; color: var(--muted); }
.keep h2 { margin: 0 0 10px; }
@media (min-width: 560px) { .taste { grid-template-columns: 1fr 1fr; } }
@media (min-width: 900px) {
  .page { display: grid; grid-template-columns: 5fr 6fr; gap: 0 88px; align-items: start; }
  .drink { position: sticky; top: 0; padding-bottom: 32px; }
  .portrait { width: 100%; max-width: 400px; margin: 0; }
  .sheet > section:first-child h2 { margin-top: 24px; }
  .similar .tiles { grid-template-columns: repeat(6, 1fr); }
}
`;

const listStyles = `${styles}
.lead { font-size: 20px; line-height: 1.45; max-width: 36em; margin: 20px 0 0; }
.list h1 { margin-top: 12px; }
.list section { margin-top: 64px; }
.list h2 { font-size: clamp(34px, 9vw, 48px); }
.letters { display: flex; flex-wrap: wrap; gap: 0 2px; margin: 12px 0 0 -11px; }
.letters a { font: 800 22px/1 var(--title); text-decoration: none; padding: 11px; min-width: 40px; text-align: center; }
.letter { scroll-margin-top: 16px; }
.letter h3 { font-size: 34px; color: var(--yellow); margin-top: 40px; }
.letter .tiles { margin-top: 12px; }
.rows { list-style: none; margin: 16px 0 0; padding: 0; display: grid; gap: 0 48px; }
.rows a { display: grid; grid-template-columns: 84px 1fr; gap: 16px; align-items: center; padding: 14px 0;
  border-bottom: 1px solid var(--line); color: var(--paper); text-decoration: none; height: 100%; }
.rows .called { display: block; font: 800 26px/1 var(--title); text-transform: uppercase; }
.rows a:hover .called { text-decoration: underline; text-decoration-thickness: 2px; text-underline-offset: 4px; }
.rows .what { display: block; font-size: 16px; line-height: 1.4; margin: 6px 0 4px; }
@media (min-width: 900px) { .rows { grid-template-columns: 1fr 1fr; } .rows a { grid-template-columns: 112px 1fr; } }
`;

/** A drink's drawing. 240 px for lists, 800 for its own page. */
const thumb = ({ slug }: Cocktail, eager: boolean) =>
  `<img src="${picture(slug, "small")}" width="240" height="240" alt=""${eager ? "" : ' loading="lazy"'}>`;

const tile = (drink: Cocktail, small = "", eager = false) =>
  `<li><a href="/cocktails/${drink.slug}">${thumb(drink, eager)}<span class="called">${escape(drink.name)}</span>${
    small ? ` <span class="than mono">${escape(small)}</span>` : ""
  }</a></li>`;

const capitalized = (text: string) => text.charAt(0).toUpperCase() + text.slice(1);

interface Crumb {
  name: string;
  path: string;
}
const home: Crumb = { name: "Cocktails", path: "/cocktails" };

const crumbsHTML = (crumbs: Crumb[]) =>
  `<nav class="crumbs" aria-label="Breadcrumb"><ol>${crumbs
    .map(({ name, path }) => `<li><a href="${path}">${escape(name)}</a></li>`)
    .join("")}</ol></nav>`;

const shelf = (current?: SpiritPage) =>
  `<nav class="shelf" aria-label="By spirit">${spiritPages
    .map((s) => `<a href="/cocktails/${s.slug}"${s === current ? ' aria-current="page"' : ""}>${s.short}</a>`)
    .join("")}</nav>`;

const axes = ["sweet", "sour", "bitter", "boozy", "herbal", "fruity"];
const levels = ["none", "a little", "some", "a lot"];

const tasteHTML = ({ taste }: Cocktail) =>
  `<ul class="taste">${axes
    .map((axis) => {
      const level = taste[axis] ?? 0;
      const bars = [1, 2, 3].map((n) => `<i${n <= level ? ' class="on"' : ""}></i>`).join("");
      return `<li><span>${capitalized(axis)}</span><span class="hidden">: ${levels[level]}</span><span class="meter" aria-hidden="true">${bars}</span></li>`;
    })
    .join("")}</ul>`;

const list = (names: string[]) => new Intl.ListFormat("en", { type: "conjunction" }).format(names);

export function drinkPage(drink: Cocktail, live: boolean): string {
  const { name, slug, aliases, summary, ingredients, garnish } = drink;
  const path = `/cocktails/${slug}`;
  const spirit = spiritPagesOf(drink)[0];
  const crumbs = [home, ...(spirit ? [{ name: spirit.short, path: `/cocktails/${spirit.slug}` }] : [])];
  const similar = drink.related.map(({ slug, than }) => tile(bySlug.get(slug)!, than && capitalized(than)));
  const pours = (items: typeof ingredients) => `<ul class="pours">${items.map(pourHTML).join("")}</ul>`;
  const measures = ingredients.map((i) => `${i.amount ? `${i.amount} ` : ""}${i.name}`).join(", ");

  const body = `<main class="wrap">
${crumbsHTML(crumbs)}
<article class="page">
<div class="drink">
<img class="portrait" src="${picture(slug, "page")}" width="800" height="800" alt="${escape(`${name}, drawn in its glass`)}" fetchpriority="high">
<h1>${escape(name)}</h1>
<p class="summary">${escape(summary)}</p>
${aliases ? `<p class="mono">Also called ${escape(list(aliases))}</p>` : ""}
<dl class="facts">
<div><dt>Technique</dt><dd>${escape(drink.method)}</dd></div>
<div><dt>Glass</dt><dd>${escape(drink.glass)}</dd></div>
<div><dt>Ice</dt><dd>${drink.ice === "Up" ? "None, served up" : escape(drink.ice)}</dd></div>
<div><dt>Time</dt><dd>${drink.minutes} min</dd></div>
</dl>
</div>
<div class="sheet">
<section><h2>Ingredients</h2>${pours(ingredients)}</section>
${garnish.length ? `<section><h2>Garnish</h2>${pours(garnish)}</section>` : ""}
<section><h2>Method</h2>${methodHTML(drink.steps)}</section>
<section><h2>Taste</h2>${tasteHTML(drink)}</section>
${
  drink.iba
    ? `<p class="credit">The measures follow the <a href="${escape(drink.iba)}">International Bartenders Association’s recipe</a>. The description and method are written for Last Word, which isn’t affiliated with the IBA.</p>`
    : ""
}
<aside class="keep">
<h2>What else can you make?</h2>
<p>Last Word is an iPhone app with this recipe and the rest. Tick the bottles you own and it lists
the drinks they make. <a href="/">See how it works</a></p>
${getTheApp(live)}
</aside>
</div>
</article>
<section class="similar"><h2>Similar drinks</h2><ul class="tiles">${similar.join("")}</ul></section>
${shelf()}
</main>`;
  return render(
    {
      // Many people search for a drink by its other name ("Aperol Spritz"): the title has the first.
      title: `${name}${aliases ? ` (${aliases[0]})` : ""} Recipe · Last Word`,
      description: clip(`${summary} Recipe: ${measures}.`),
      path,
      social: {
        type: "article",
        title: `${name} recipe`,
        description: summary,
        image: { url: SITE + picture(slug, "preview"), alt: `${name}: ${measures}` },
      },
      banner: {},
      schema: `${jsonLD(cocktailSchema(drink))}\n${jsonLD(breadcrumbSchema([...crumbs, { name, path }]))}`,
      styles: drinkStyles,
      action: `<a class="pill" href="/cocktails">All cocktails</a>`,
      body,
    },
    live,
  );
}

function spiritListPage(spirit: SpiritPage, live: boolean): string {
  const path = `/cocktails/${spirit.slug}`;
  const groups = byTaste(spirit.drinks).map(
    ({ title, drinks }, group) => `<section><h2>${title}</h2><ul class="rows">${drinks
      .map(
        (drink, i) => `<li><a href="/cocktails/${drink.slug}">${thumb(drink, group === 0 && i < 4)}<span><span class="called">${escape(drink.name)}</span> <span class="what">${escape(drink.summary)}</span> <span class="mono">${escape([drink.method, `${drink.minutes} min`, ...drink.words.map((w) => w.toLowerCase())].join(", "))}</span></span></a></li>`,
      )
      .join("")}</ul></section>`,
  );
  const body = `<main class="wrap list">
${crumbsHTML([home])}
<h1>${spirit.title}</h1>
<p class="lead">${escape(spirit.intro)}</p>
${groups.join("\n")}
<section><h2>Another bottle</h2>${shelf(spirit)}</section>
</main>`;
  return render(
    {
      title: `${spirit.title}: Recipes · Last Word`,
      description: spirit.description,
      path,
      social: {
        title: spirit.title,
        image: { url: SITE + picture(`_${spirit.slug}`, "preview"), alt: `${spirit.title}: a row of them as the app draws them` },
      },
      banner: {},
      schema: `${jsonLD(collectionSchema(spirit.title, spirit.description, path, spirit.drinks))}\n${jsonLD(
        breadcrumbSchema([home, { name: spirit.title, path }]),
      )}`,
      styles: listStyles,
      action: `<a class="pill" href="/cocktails">All cocktails</a>`,
      body,
    },
    live,
  );
}

function indexPage(live: boolean): string {
  const letters = new Map<string, Cocktail[]>();
  for (const drink of cocktails) {
    const letter = slugify(drink.name).charAt(0).toUpperCase();
    letters.set(letter, [...(letters.get(letter) ?? []), drink]);
  }
  const description =
    "Classic cocktail recipes with exact measures in ml and oz, the method, the glass and a drawing of each drink. Browse them by spirit or from A to Z.";
  const body = `<main class="wrap list">
<h1>Cocktail recipes</h1>
<p class="lead">The classics, each with exact measures in ml and oz, the method and its own drawing. Start from
a bottle you have, or a drink you know.</p>
${shelf()}
<section><h2>Popular drinks</h2><ul class="tiles">${popular.map((drink, i) => tile(drink, "", i < 6)).join("")}</ul></section>
<section><h2>A to Z</h2>
<nav class="letters" aria-label="By letter">${[...letters.keys()].map((l) => `<a href="#${l}">${l}</a>`).join("")}</nav>
${[...letters].map(([l, drinks]) => `<div class="letter" id="${l}"><h3>${l}</h3><ul class="tiles">${drinks.map((d) => tile(d)).join("")}</ul></div>`).join("\n")}
</section>
<p class="muted credit">Many of these measures follow the International Bartenders Association’s official list; each of those pages
links to it. Last Word isn’t affiliated with the IBA.</p>
</main>`;
  return render(
    {
      title: "Cocktail Recipes from A to Z · Last Word",
      description,
      path: "/cocktails",
      social: {
        title: "Cocktail recipes",
        image: { url: SITE + picture("_cocktails", "preview"), alt: "Cocktail recipes: a row of drinks as the app draws them" },
      },
      banner: {},
      schema: jsonLD(collectionSchema("Cocktail recipes", description, "/cocktails", cocktails)),
      styles: `${listStyles}.list .credit { margin-top: 56px; font-size: 15px; max-width: 40em; }`,
      action: `<a class="pill" href="/">Get the app</a>`,
      body,
    },
    live,
  );
}

/** What's at an address under /cocktails: a page, a better address, or nothing. */
export function cocktailRoute(path: string, live: boolean): { html: string } | { redirect: string } | null {
  const name = path.replace(/^\/cocktails\/?/, "");
  if (name === "") return path === "/cocktails" ? { html: indexPage(live) } : { redirect: "/cocktails" };
  const spirit = spiritPage.get(name);
  if (spirit) return { html: spiritListPage(spirit, live) };
  const drink = bySlug.get(name);
  if (drink) return { html: drinkPage(drink, live) };
  // Another name for it, a trailing slash or capitals: "Aperol-Spritz/" is the Spritz.
  let slug: string;
  try {
    slug = slugify(decodeURIComponent(name));
  } catch {
    return null;
  }
  const target = spiritPage.has(slug) || bySlug.has(slug) ? slug : redirects.get(slug);
  return target ? { redirect: `/cocktails/${target}` } : null;
}
