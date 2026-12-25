// The built-in cocktails' public pages (#216): /cocktails, one page per spirit, one per drink. In
// French under /fr/cocktails (#247), for the drinks translated so far: a French page shows only
// French recipes, and links to the English ones for the rest.
// Someone searched for a drink and has a shaker in the other hand: the measures and the method come
// first, the app last and quietly. Only the app's own recipes are here, never a user's or a share's.
import {
  bySlug,
  byTaste,
  cocktails,
  drinkPath,
  frenchCocktails,
  frenchSpiritPage,
  isIn,
  picture,
  popular,
  redirects,
  searchItems,
  shown,
  slugify,
  spiritPage,
  spiritPagesIn,
  spiritPagesOf,
  type Cocktail,
  type SpiritPage,
} from "./catalog.ts";
import { copy, localized, type Lang } from "./i18n.ts";
import { axes, makeSearch, summary } from "../public/search.js";
import { escape, getTheApp, render } from "./layout.ts";
import { clip } from "./page.ts";
import { methodHTML, pourHTML, recipeStyles } from "./recipe.ts";
import { breadcrumbSchema, cocktailSchema, collectionSchema, jsonLD, SITE } from "./seo.ts";

const styles = `
.hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap; }
.crumbs { font: 14px/1.5 var(--mono); }
.crumbs ol { list-style: none; display: flex; flex-wrap: wrap; margin: 0; padding: 0; }
.crumbs li + li::before { content: "/"; margin: 0 10px; color: var(--muted); }
.crumbs a { display: inline-block; padding: 10px 0; color: var(--muted); text-decoration: none; }
.crumbs a:hover { color: var(--paper); text-decoration: underline; }
.tiles { list-style: none; padding: 0; margin: 20px 0 0; display: grid; gap: 28px 12px;
  grid-template-columns: repeat(auto-fill, minmax(104px, 1fr)); }
.tiles a { display: block; color: var(--paper); text-decoration: none; }
/* Glasses to scale, more or less, standing on one line. The drawings' own foot margin is 6%. */
.shelfed { --size: 1; display: flex; align-items: end; justify-content: center; aspect-ratio: 1 / 1.12; overflow: hidden; }
.shelfed img { flex: none; width: calc(100% * var(--size)); max-width: none; margin-bottom: calc(6% * (1 - var(--size))); }
.shelfed.tall { --size: 1.18; }
.shelfed.low { --size: .8; }
/* The drawings are on black: blended, a drink on its way to its page doesn't bring a black square. */
::view-transition-group(drink) { mix-blend-mode: lighten; }
.tiles a { text-align: center; }
.tiles .called { display: block; font: 800 21px/.98 var(--title); text-transform: uppercase; margin: 10px auto 0; text-wrap: balance; }
.tiles a:hover .called { text-decoration: underline; text-decoration-thickness: 2px; text-underline-offset: 4px; }
.tiles .than { display: block; margin-top: 4px; }
.tiles .than:empty { display: none; }
@media (min-width: 900px) { .tiles { grid-template-columns: repeat(auto-fill, minmax(144px, 1fr)); gap: 40px 20px; } }
`;

const drinkStyles = `${recipeStyles}${styles}
/* The recipe comes first: on a phone the drawing sits beside the facts, so the ingredients are on
   the first screen. */
.drink { display: grid; grid-template-columns: 1fr 1fr; gap: 0 24px; align-items: center; }
.drink > * { grid-column: 1 / -1; }
.drink h1 { order: -1; margin: 8px 0 16px; }
.drink .portrait { grid-column: 1; width: 100%; max-width: 240px; }
.drink .facts { grid-column: 2; grid-row: 2; }
.drink .summary { font-size: 19px; line-height: 1.45; margin: 16px 0 0; }
.drink .summary + .mono { margin: 8px 0 0; }
.facts { display: grid; gap: 8px; margin: 0; }
.facts dt { font: 14px/1.4 var(--mono); color: var(--muted); }
.facts dd { margin: 0; font-size: 17px; }
.sheet h2 { margin: 44px 0 4px; }
.sheet > section:first-child { margin-top: 28px; }
.sheet > section:first-child h2 { margin: 0; }
.measures { display: flex; align-items: center; justify-content: space-between; gap: 20px; }
.units { display: flex; margin: 0; padding: 3px; border: 1px solid var(--line); border-radius: 999px; }
.units label { position: relative; font: 15px/1 var(--mono); padding: 11px 16px; border-radius: 999px; cursor: pointer; }
.units input { position: absolute; inset: 0; margin: 0; opacity: 0; cursor: pointer; }
.units label:has(:checked) { background: var(--paper); color: #000; }
.units label:has(:focus-visible) { outline: 3px solid var(--yellow); outline-offset: 3px; }
.sheet:not(:has([value=oz]:checked)) .amount.oz, .sheet:has([value=oz]:checked) .amount.ml { display: none; }
.taste { list-style: none; margin: 14px 0 0; padding: 0; display: grid; gap: 12px 40px; }
.taste li { display: grid; grid-template-columns: 5em 1fr; align-items: center; }
.taste .meter { display: grid; grid-template-columns: repeat(3, 1fr); gap: 4px; }
.taste i { height: 10px; background: #efe7d91f; }
.taste i.on { background: var(--pink); }
.similar { margin: 64px 0 48px; }
.keep h2 { margin: 0 0 10px; }
@media (min-width: 560px) { .taste { grid-template-columns: 1fr 1fr; } }
@media (min-width: 900px) {
  .page { display: grid; grid-template-columns: 5fr 6fr; gap: 0 88px; align-items: start; }
  .drink { display: block; position: sticky; top: 0; padding-bottom: 32px; }
  .drink .portrait { max-width: 400px; }
  .drink h1 { margin: 18px 0 12px; }
  .drink .summary { margin: 0 0 20px; }
  .facts { grid-template-columns: 1fr 1fr; gap: 14px 20px; padding: 18px 0 0; border-top: 1px solid var(--line); }
  .sheet > section:first-child { margin-top: 16px; }
  .similar .tiles { grid-template-columns: repeat(6, 1fr); }
}
`;

const listStyles = `${styles}
.lead { font-size: 20px; line-height: 1.45; max-width: 36em; margin: 20px 0 0; }
.list h1 { margin-top: 12px; }
.list section { margin-top: 64px; }
.list h2 { font-size: clamp(34px, 9vw, 48px); }
.search { margin: 32px 0 0; }
.search label { position: relative; display: block; max-width: 640px; }
.search input { width: 100%; height: 60px; font: 19px var(--body); color: var(--paper); background: var(--stock);
  border: 1px solid #efe7d966; border-radius: 16px; padding: 0 18px; -webkit-appearance: none; appearance: none; }
.search input::placeholder { color: var(--muted); opacity: 1; }
.search input:focus { outline: 3px solid var(--yellow); outline-offset: 0; border-color: transparent; }
.search p { margin: 10px 0 0; min-height: 44px; display: flex; flex-wrap: wrap; align-items: center; gap: 0 18px; }
.search .tries { color: var(--muted); font-size: 16px; }
.search .try { padding: 9px 0; }
.search button { font: inherit; font-size: 16px; color: var(--yellow); background: none; border: 0; padding: 9px 0;
  text-decoration: underline; text-underline-offset: 3px; cursor: pointer; }
main.searching .browse, main.searching .tries, main:not(.searching) .found { display: none !important; }
main.searching .all { margin-top: 12px; }
[hidden] { display: none !important; }
.rows { list-style: none; margin: 16px 0 0; padding: 0; display: grid; gap: 0 48px; }
.rows a { display: grid; grid-template-columns: 84px 1fr; gap: 16px; align-items: center; padding: 14px 0;
  border-bottom: 1px solid var(--line); color: var(--paper); text-decoration: none; height: 100%; }
.rows .called { display: block; font: 800 26px/1 var(--title); text-transform: uppercase; }
.rows a:hover .called { text-decoration: underline; text-decoration-thickness: 2px; text-underline-offset: 4px; }
.rows .what { display: block; font-size: 16px; line-height: 1.4; margin: 6px 0 4px; }
@media (min-width: 900px) { .rows { grid-template-columns: 1fr 1fr; } .rows a { grid-template-columns: 112px 1fr; } }
`;

/** The drawing and name you tapped grow into the drink's page, and shrink back when you return: both
 * pages give the same `view-transition-name`s to one image and one title just before the browser compares them. A page can
 * show a drink twice and lists two hundred, so the names can't be in the CSS. Browsers without
 * cross-page view transitions ignore all of it. */
const morph = `(() => {
  let tapped;
  addEventListener("click", (e) => { tapped = e.target.closest?.("a")?.querySelector("img"); });
  const clear = () => {
    for (const old of document.querySelectorAll("[style*=view-transition-name]")) old.style.viewTransitionName = old.style.width = "";
  };
  const name = (url) => {
    clear();
    const portrait = document.querySelector(".portrait");
    const path = url && new URL(url, location.href).pathname;
    const there = [...document.querySelectorAll("main a img")].filter((img) => img.closest("a").pathname === path);
    const seen = (img) => { const r = img.getBoundingClientRect(); return r.width && r.bottom > 0 && r.top < innerHeight; };
    const image = there.includes(tapped) ? tapped : there.find(seen) ?? portrait;
    if (!image) return;
    image.style.viewTransitionName = "drink";
    const title = image === portrait ? document.querySelector("h1") : image.closest("a").querySelector(".called");
    if (!title) return;
    title.style.viewTransitionName = "title";
    // A name on two lines has a box wider than its text: without this it ghosts on the way.
    const text = document.createRange();
    text.selectNodeContents(title);
    title.style.width = Math.ceil(text.getBoundingClientRect().width) + 1 + "px";
  };
  addEventListener("pageswap", (e) => { if (e.viewTransition) name(e.activation?.entry?.url ?? tapped?.closest("a").href); });
  addEventListener("pagereveal", (e) => { if (e.viewTransition) name(globalThis.navigation?.activation?.from?.url ?? document.referrer); e.viewTransition?.finished.then(clear); });
})()`;

/** Every drawing fills its square, so side by side a tumbler would be as tall as a highball. */
const tall = new Set(["Highball", "Hurricane", "Flute"]);
// A copo or a tiki mug is drawn as whatever glass comes closest, so those keep their size.
const low = new Set(["Rocks glass", "Double rocks", "Copper mug", "Julep cup"]);

/** A drink's drawing. 240 px for lists, 800 for its own page. Sized by its English glass. */
const thumb = ({ slug, glass }: Cocktail, eager: boolean) =>
  `<span class="shelfed ${tall.has(glass) ? "tall" : low.has(glass) ? "low" : ""}"><img src="${picture(slug, "small")}" width="240" height="240" alt=""${eager ? "" : ' loading="lazy"'}></span>`;

/** A drink in a list of `lang`'s pages: its own page in that language, or the English one, marked so. */
const tile = (drink: Cocktail, lang: Lang, small = "", eager = false) => {
  const other = isIn(drink, lang) ? "" : ' hreflang="en"';
  return `<li data-slug="${drink.slug}"><a href="${drinkPath(drink, lang)}"${other}>${thumb(drink, eager)}<span class="called">${escape(drink.name)}</span> <span class="than mono">${escape(small)}</span></a></li>`;
};

const capitalized = (text: string) => text.charAt(0).toUpperCase() + text.slice(1);

interface Crumb {
  name: string;
  path: string;
}
const home = (lang: Lang): Crumb => ({ name: copy[lang].cocktails.home, path: localized("/cocktails", lang) });

const crumbsHTML = (crumbs: Crumb[], lang: Lang) =>
  `<nav class="crumbs" aria-label="${escape(copy[lang].cocktails.breadcrumb)}"><ol>${crumbs
    .map(({ name, path }) => `<li><a href="${path}">${escape(name)}</a></li>`)
    .join("")}</ol></nav>`;

const shelf = (lang: Lang, current?: SpiritPage) =>
  `<nav class="shelf" aria-label="${escape(copy[lang].cocktails.bySpirit)}">${spiritPagesIn(lang)
    .map((s) => `<a href="${localized(`/cocktails/${s.slug}`, lang)}"${s === current ? ' aria-current="page"' : ""}>${escape(s.short)}</a>`)
    .join("")}</nav>`;

/** ml or oz, as in the app ("cl" in French: the same amounts, as French recipes write them). The
 * switch itself is CSS, so it works without scripts. The script right after it, before the measures
 * are drawn, starts Americans on ounces and keeps what you last picked (in the browser only). */
const unitsHTML = (lang: Lang) => `<fieldset class="units" aria-label="${escape(copy[lang].cocktails.measuresIn)}">
<label><input type="radio" name="units" value="ml" autocomplete="off" checked>${copy[lang].cocktails.metric}</label>
<label><input type="radio" name="units" value="oz" autocomplete="off">oz</label>
</fieldset>
<script>(() => {
  const units = document.querySelector(".units");
  const set = () => {
    let unit;
    try { unit = localStorage.getItem("units"); } catch {}
    unit ??= navigator.language === "en-US" ? "oz" : "ml";
    for (const input of units.querySelectorAll("input")) input.checked = input.value === unit;
  };
  set();
  addEventListener("pageshow", (e) => { if (e.persisted) set(); });
  units.addEventListener("change", (e) => { try { localStorage.setItem("units", e.target.value); } catch {} });
})()</script>`;

const tasteHTML = ({ taste }: Cocktail, lang: Lang) => {
  const words = copy[lang].cocktails;
  return `<ul class="taste">${axes
    .map((axis) => {
      const level = taste[axis] ?? 0;
      const bars = [1, 2, 3].map((n) => `<i${n <= level ? ' class="on"' : ""}></i>`).join("");
      return `<li><span>${escape(words.axes[axis])}</span><span class="hidden">: ${words.levels[level]}</span><span class="meter" aria-hidden="true">${bars}</span></li>`;
    })
    .join("")}</ul>`;
};

const list = (names: string[], lang: Lang) => new Intl.ListFormat(lang, { type: "conjunction" }).format(names);

/** The same page in both languages, when both exist. */
const both = (path: string, inFrench: boolean) => (inFrench ? { en: path, fr: localized(path, "fr") } : undefined);

export function drinkPage(original: Cocktail, live: boolean, lang: Lang = "en"): string {
  const drink = shown(original, lang);
  const words = copy[lang].cocktails;
  const { name, slug, aliases, summary, ingredients, garnish } = drink;
  const path = `/cocktails/${slug}`;
  const spirit = spiritPagesOf(drink, lang)[0];
  const crumbs = [home(lang), ...(spirit ? [{ name: spirit.short, path: localized(`/cocktails/${spirit.slug}`, lang) }] : [])];
  const similar = drink.related.map(({ slug, than }) => tile(bySlug.get(slug)!, lang, than && capitalized(than)));
  const pours = (items: typeof ingredients) => `<ul class="pours">${items.map(pourHTML).join("")}</ul>`;
  const measures = ingredients.map((i) => `${i.amount ? `${i.amount} ` : ""}${i.name}`).join(", ");

  const body = `<main class="wrap">
${crumbsHTML(crumbs, lang)}
<article class="page">
<div class="drink">
<img class="portrait" src="${picture(slug, "page")}" width="800" height="800" alt="${escape(words.drawn(name))}" fetchpriority="high" style="background: url('${picture(slug, "small")}') center / 100%">
<h1>${escape(name)}</h1>
<p class="summary">${escape(summary)}</p>
${aliases ? `<p class="mono">${escape(words.alsoCalled(list(aliases, lang)))}</p>` : ""}
<dl class="facts">
<div><dt>${words.technique}</dt><dd>${escape(drink.method)}</dd></div>
<div><dt>${words.glass}</dt><dd>${escape(drink.glass)}</dd></div>
<div><dt>${words.ice}</dt><dd>${original.ice === "Up" ? escape(words.servedUp) : escape(drink.ice)}</dd></div>
<div><dt>${words.time}</dt><dd>${words.minutes(drink.minutes)}</dd></div>
</dl>
</div>
<div class="sheet">
<section><div class="measures"><h2>${words.ingredients}</h2>${ingredients.some((i) => i.oz) ? unitsHTML(lang) : ""}</div>${pours(ingredients)}</section>
${garnish.length ? `<section><h2>${words.garnish}</h2>${pours(garnish)}</section>` : ""}
<section><h2>${words.method}</h2>${methodHTML(drink.steps)}</section>
<section><h2>${words.taste}</h2>${tasteHTML(drink, lang)}</section>
<aside class="keep">
<h2>${escape(words.keepTitle)}</h2>
<p>${words.keepText}</p>
${getTheApp(live, lang)}
</aside>
</div>
</article>
<section class="similar"><h2>${words.similar}</h2><ul class="tiles">${similar.join("")}</ul></section>
${shelf(lang)}
</main>`;
  return render(
    {
      lang,
      alternates: both(path, isIn(original, "fr")),
      // Many people search for a drink by its other name ("Aperol Spritz"): the title has the first.
      title: words.pageTitle(name, aliases?.[0]),
      description: clip(words.pageDescription(summary, measures)),
      path: localized(path, lang),
      social: {
        type: "article",
        title: words.socialTitle(name),
        description: summary,
        image: { url: SITE + picture(slug, "preview"), alt: `${name}: ${measures}` },
      },
      banner: {},
      schema: `${jsonLD(cocktailSchema(drink, lang))}\n${jsonLD(breadcrumbSchema([...crumbs, { name, path: localized(path, lang) }]))}`,
      styles: drinkStyles,
      script: morph,
      action: `<a class="pill" href="${localized("/cocktails", lang)}">${words.allCocktails}</a>`,
      body,
    },
    live,
  );
}

function spiritListPage(spirit: SpiritPage, live: boolean, lang: Lang = "en"): string {
  const words = copy[lang].cocktails;
  const path = localized(`/cocktails/${spirit.slug}`, lang);
  const groups = byTaste(spirit.drinks).map(
    ({ title, drinks }, group) => `<section><h2>${escape(words.groups[title] ?? title)}</h2><ul class="rows">${drinks
      .map((d) => shown(d, lang))
      .map(
        (drink, i) => `<li><a href="${drinkPath(drink, lang)}">${thumb(drink, group === 0 && i < 4)}<span><span class="called">${escape(drink.name)}</span> <span class="what">${escape(drink.summary)}</span> <span class="mono">${escape([drink.method, words.minutes(drink.minutes), ...drink.words.map((w) => w.toLowerCase())].join(", "))}</span></span></a></li>`,
      )
      .join("")}</ul></section>`,
  );
  const body = `<main class="wrap list">
${crumbsHTML([home(lang)], lang)}
<h1>${escape(spirit.title)}</h1>
<p class="lead">${escape(spirit.intro)}</p>
${groups.join("\n")}
<section><h2>${words.anotherBottle}</h2>${shelf(lang, spirit)}</section>
</main>`;
  return render(
    {
      lang,
      alternates: both(`/cocktails/${spirit.slug}`, frenchSpiritPage.has(spirit.slug)),
      title: words.spiritTitle(spirit.title),
      description: spirit.description,
      path,
      social: {
        title: spirit.title,
        image: { url: SITE + picture(`_${spirit.slug}`, "preview"), alt: words.lineupAlt(spirit.title) },
      },
      banner: {},
      schema: `${jsonLD(collectionSchema(spirit.title, spirit.description, path, spirit.drinks, lang))}\n${jsonLD(
        breadcrumbSchema([home(lang), { name: spirit.title, path }]),
      )}`,
      styles: listStyles,
      script: morph,
      action: `<a class="pill" href="${localized("/cocktails", lang)}">${words.allCocktails}</a>`,
      body,
    },
    live,
  );
}

const search = makeSearch(searchItems);
const examples = ["campari", "bitter and boozy", "like a Negroni, but lighter"];

/** `query` is the text of a search that was loaded or shared as a link. In the page, public/search.js
 * answers as you type. */
function indexPage(live: boolean, query: string): string {
  const searching = query.trim() !== "";
  const { hits } = search(query);
  const found = searching ? hits.map((hit) => ({ ...bySlug.get(hit.slug)!, name: hit.name, note: hit.note })) : [];
  const rest = searching ? cocktails.filter((c) => !hits.some((h) => h.slug === c.slug)) : [];
  const words = copy.en.cocktails;
  const description = words.indexDescription;
  const body = `<main class="wrap list${searching ? " searching" : ""}">
<h1>${words.indexHeading}</h1>
<form class="search" action="/cocktails" role="search">
<label><span class="hidden">Search drinks or ingredients</span>
<input type="search" name="q" value="${escape(query)}" placeholder="Search drinks or ingredients" maxlength="100" autocomplete="off" autocapitalize="off" spellcheck="false" enterkeyhint="search"></label>
<p class="tries">Try ${examples.map((text) => `<a class="try" rel="nofollow" href="/cocktails?q=${encodeURIComponent(text)}">${text}</a>`).join(" ")}</p>
<p class="found"><span class="count mono" role="status">${searching ? escape(summary(hits, cocktails.length, query)) : ""}</span>
<button class="words" type="button" hidden>Search as keywords</button></p>
</form>
<div class="browse">${shelf("en")}</div>
<section class="browse"><h2>${words.popular}</h2><ul class="tiles">${popular.map((drink, i) => tile(drink, "en", "", i < 6)).join("")}</ul></section>
<section class="all"><h2 class="browse">${words.allDrinks}</h2><p class="lead browse">${words.allLead}</p><ul class="tiles" id="drinks">${
    searching
      ? found.map((drink, i) => tile(drink, "en", drink.note, i < 6)).join("") + rest.map((d) => tile(d, "en").replace("<li", "<li hidden")).join("")
      : cocktails.map((d) => tile(d, "en")).join("")
  }</ul></section>
</main>
<script type="module" src="/search.js"></script>`;
  return render(
    {
      alternates: both("/cocktails", !searching),
      title: words.indexTitle,
      description,
      noindex: searching,
      path: "/cocktails",
      social: {
        title: words.indexHeading,
        image: { url: SITE + picture("_cocktails", "preview"), alt: words.indexAlt },
      },
      banner: {},
      schema: jsonLD(collectionSchema(words.indexHeading, description, "/cocktails", cocktails)),
      styles: listStyles,
      script: morph,
      action: `<a class="pill" href="/">${words.getTheApp}</a>`,
      body,
    },
    live,
  );
}

/** /fr/cocktails: the recipes translated so far, and the way to the others in English. The search
 * is the app's English one, so it stays on /cocktails. */
function frenchIndexPage(live: boolean): string {
  const lang: Lang = "fr";
  const words = copy.fr.cocktails;
  const path = "/fr/cocktails";
  const body = `<main class="wrap list">
<h1>${escape(words.indexHeading)}</h1>
<p class="lead">${escape(words.allLead)}</p>
${spiritPagesIn(lang).length ? `<div class="browse">${shelf(lang)}</div>` : ""}
<section class="all"><h2>${escape(words.allDrinks)}</h2><ul class="tiles">${frenchCocktails.map((d, i) => tile(d, lang, "", i < 6)).join("")}</ul>
<p class="lead">${words.untranslated}</p></section>
</main>`;
  return render(
    {
      lang,
      alternates: both("/cocktails", true),
      title: words.indexTitle,
      description: words.indexDescription,
      path,
      social: {
        title: words.indexHeading,
        image: { url: SITE + picture("_cocktails", "preview"), alt: words.indexAlt },
      },
      banner: {},
      schema: jsonLD(collectionSchema(words.indexHeading, words.indexDescription, path, frenchCocktails, lang)),
      styles: listStyles,
      script: morph,
      action: `<a class="pill" href="/fr/">${escape(words.getTheApp)}</a>`,
      body,
    },
    live,
  );
}

/** What's at an address under /cocktails (or /fr/cocktails, with `lang` "fr" and the path without
 * "/fr"): a page, a better address, or nothing. A drink or spirit with no French page yet sends its
 * French address to the English page, for now. */
export function cocktailRoute(
  path: string,
  live: boolean,
  query = "",
  lang: Lang = "en",
): { html: string } | { redirect: string; status?: number } | null {
  const name = path.replace(/^\/cocktails\/?/, "");
  const here = (p: string) => localized(p, lang);
  if (name === "") {
    if (path !== "/cocktails") return { redirect: here("/cocktails") };
    return { html: lang === "en" ? indexPage(live, query.slice(0, 100)) : frenchIndexPage(live) };
  }
  const spirit = (lang === "en" ? spiritPage : frenchSpiritPage).get(name);
  if (spirit) return { html: spiritListPage(spirit, live, lang) };
  const drink = bySlug.get(name);
  if (drink && isIn(drink, lang)) return { html: drinkPage(drink, live, lang) };
  if (drink || spiritPage.has(name)) return { redirect: `/cocktails/${name}`, status: 302 };
  // Another name for it, a trailing slash or capitals: "Aperol-Spritz/" is the Spritz.
  let slug: string;
  try {
    slug = slugify(decodeURIComponent(name));
  } catch {
    return null;
  }
  const target = spiritPage.has(slug) || bySlug.has(slug) ? slug : redirects.get(slug);
  return target ? { redirect: here(`/cocktails/${target}`) } : null;
}
