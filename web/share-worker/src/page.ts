// The pages behind share links (#215): a recipe, someone's favorites, and links that lead nowhere.
// Whoever opens one was sent a drink, probably on a phone and without the app: the page is the
// recipe, laid out like the app's own, and only then says how to get it into Last Word.
//
// A built-in drink is shown in the reader's language (Accept-Language), from cocktails.json, as its
// page on the site would show it: in French when it's translated, otherwise in English, whatever
// language the sender's app was in. A user's own recipe stays as the sender's app wrote it (#247).
import { byID, shown, type Cocktail } from "./catalog.ts";
import { copy, type Lang } from "./i18n.ts";
import { escape, getTheApp, render } from "./layout.ts";
import { sharePicture } from "./drawings.ts";
import { ingredientNames, methodHTML, pourHTML, recipeStyles, splitPour } from "./recipe.ts";
import { jsonLD, recipeSchema, SITE } from "./seo.ts";
import type { RecipeText, Section, StoredShare } from "./shares.ts";

const styles = `${recipeStyles}
.share { padding-bottom: 8px; }
.from { position: relative; z-index: 1; margin: 4px 0 0; }
/* The name goes over the foot of the glass, as in the app. */
.art { width: min(100%, 400px); aspect-ratio: 1; margin: -8px auto -26%; overflow: hidden;
  -webkit-mask: linear-gradient(#000 62%, #0004 88%, transparent); mask: linear-gradient(#000 62%, #0004 88%, transparent); }
.art img { width: 100%; height: auto; }
.book .art { aspect-ratio: auto; margin: 12px auto 0; -webkit-mask: none; mask: none; }
.share h1 { position: relative; margin: 20px 0 14px; }
.share .description { font-size: 18px; margin: 0 0 8px; }
.share h2 { margin: 40px 0 4px; }
.names { list-style: none; padding: 0; margin: 0; }
.names li { display: flex; flex-direction: row-reverse; justify-content: space-between; align-items: baseline;
  gap: 20px; padding: 12px 0; border-bottom: 1px solid var(--line); }
.names li:last-child { border-bottom: 0; }
.share .names h2 { margin: 6px 0; }
.drinks { border-top: 1px solid var(--line); margin-top: 28px; }
.drinks details { border-bottom: 1px solid var(--line); }
.drinks summary { display: grid; grid-template-columns: 1fr auto 14px; gap: 14px; align-items: baseline;
  padding: 18px 0; cursor: pointer; list-style: none; }
.drinks summary::-webkit-details-marker { display: none; }
.drinks summary h2 { margin: 0; }
.drinks summary::after { content: "+"; font: 800 26px/1 var(--title); color: var(--yellow); }
.drinks details[open] summary::after { content: "\\2013"; }
.drinks .recipe { padding: 0 0 28px; }
.drinks h3 { margin: 24px 0 0; }
.nowhere .glass { width: min(52%, 220px); margin: 24px 0 32px; }
.nowhere p { font-size: 18px; max-width: 32em; margin-top: 16px; }
@media (min-width: 900px) {
  .share { display: grid; grid-template-columns: 5fr 6fr; gap: 0 88px; align-items: start; }
  .share .drink { position: sticky; top: 0; padding: 8px 0 32px; }
  .share .art { width: 100%; max-width: 460px; margin-left: -20px; }
  .share .sheet { padding-top: 24px; }
  .share .sheet > section:first-child h2 { margin-top: 0; }
  .drinks { margin-top: 0; }
}
`;

/** A meta description: at most `max` characters, cut at a word. */
export function clip(text: string, max = 160): string {
  const clean = text.replace(/\s+/g, " ").trim();
  if (clean.length <= max) return clean;
  const cut = clean.slice(0, max - 1);
  const space = cut.lastIndexOf(" ");
  return `${(space > max / 2 ? cut.slice(0, space) : cut).replace(/[,;:.\s]+$/, "")}…`;
}

function sectionHTML(section: Section, names: string[], tag: "h2" | "h3"): string {
  let list: string;
  if (section.numbered) {
    list = methodHTML(section.lines);
  } else {
    list = `<ul class="pours">${section.lines.map((line) => pourHTML(splitPour(line, names))).join("")}</ul>`;
  }
  return `<section><${tag}>${escape(section.heading)}</${tag}>${list}</section>`;
}

/** A built-in recipe, if a payload recipe is one: payloads name them by their recipe ID. */
export function builtIn(recipe: unknown): Cocktail | undefined {
  const id = (recipe as { id?: unknown } | null)?.id;
  return typeof id === "string" ? byID.get(id) : undefined;
}

/** A built-in drink as share text in `lang`, laid out like the app's preview. */
function builtInText(drink: Cocktail, lang: Lang): RecipeText & { names: string[] } {
  const { name, method, glass, summary, ingredients, garnish, steps } = shown(drink, lang);
  const words = copy[lang].share;
  const line = ({ amount, name, note }: Cocktail["ingredients"][number]) =>
    `${amount ? `${amount} ` : ""}${name}${note ? ` (${note})` : ""}`;
  return {
    title: name,
    subtitle: `${method} · ${glass}`,
    description: summary,
    sections: [
      { heading: words.ingredients, lines: ingredients.map(line) },
      { heading: words.garnish, lines: garnish.map(line) },
      { heading: words.method, lines: steps, numbered: true },
    ],
    names: [...ingredients, ...garnish].map((i) => i.name),
  };
}

/** A recipe's text as this page shows it: a built-in drink's in the page's language, anything else as
 * the sender's app wrote it. */
function textOf(text: RecipeText, recipe: unknown, lang: Lang): RecipeText & { names: string[] } {
  const drink = builtIn(recipe);
  return drink ? builtInText(drink, lang) : { ...text, names: ingredientNames(recipe) };
}

const sectionsHTML = (text: RecipeText & { names: string[] }, tag: "h2" | "h3") =>
  text.sections
    .filter((s) => s.lines.length > 0)
    .map((s) => sectionHTML(s, text.names, tag))
    .join("\n");

/** A book's drinks, each opening to its recipe. Shares made before the app sent the recipes' text
 * (#215) only have a list of names. */
function drinksHTML({ preview, payload }: StoredShare, lang: Lang): string {
  if (!preview.recipes?.length) {
    const lines = preview.sections.flatMap((s) => s.lines).map((line) => {
      const [name, ...rest] = line.split(" · ");
      return `<li><span class="mono">${escape(rest.join(", "))}</span><h2>${escape(name)}</h2></li>`;
    });
    return `<ul class="names drinks">${lines.join("")}</ul>`;
  }
  const byName = (name: string) => payload.recipes.find((r) => (r as { name?: unknown } | null)?.name === name);
  const items = preview.recipes.map((sent) => textOf(sent, byName(sent.title), lang)).map(
    (text) => `<details${preview.recipes?.length === 1 ? " open" : ""}>
<summary><h2>${escape(text.title)}</h2><span class="mono">${escape(text.subtitle.split(" · ")[0])}</span></summary>
<div class="recipe">${text.description ? `<p>${escape(text.description)}</p>` : ""}
<p class="mono">${escape(text.subtitle)}</p>
${sectionsHTML(text, "h3")}</div>
</details>`,
  );
  return `<div class="drinks">${items.join("\n")}</div>`;
}

/** The page behind a share link: the recipe (or book) as something to make a drink from, link
 * previews (Open Graph), and schema.org/Recipe for recipe managers. Search engines are asked not to
 * list it: it's the sender's link and can carry their name. URLs in the head name the canonical
 * site, whichever host served the page.
 *
 * `reader` is the reader's language. The page is in French when they read French and every recipe
 * in it is a built-in one translated into French; otherwise in English. `followsReader` says the
 * page would differ for another reader (`Vary: Accept-Language`). */
export function sharePage(
  share: StoredShare,
  id: string,
  appScheme: string,
  live: boolean,
  reader: Lang = "en",
): { html: string; lang: Lang; followsReader: boolean } {
  const { payload } = share;
  const drinks = payload.recipes.map(builtIn);
  const translated = drinks.length > 0 && drinks.every((d) => d?.fr);
  const lang: Lang = reader === "fr" && translated ? "fr" : "en";
  const words = copy[lang].share;
  const isRecipe = payload.kind === "recipe";
  // A recipe share shows its one recipe; a book keeps the sender's title and subtitle.
  const recipeText = isRecipe ? textOf(share.preview, payload.recipes[0], lang) : null;
  const preview = recipeText ? { ...share.preview, ...recipeText } : share.preview;
  const url = `${SITE}/r/${id}`;
  const card = SITE + sharePicture(id, "card");
  const socialDescription = preview.description || preview.subtitle;
  const ingredients = preview.sections.find((s) => !s.numbered)?.lines ?? [];
  const description = clip(
    isRecipe && ingredients.length > 0
      ? `${preview.description ? `${preview.description} ` : ""}${words.howToMakeIt(ingredients.join(", "))}`
      : socialDescription,
  );
  const schema = recipeSchema({ ...share, preview }, url, card);
  const sharedBy = typeof payload.sharedBy === "string" ? payload.sharedBy.trim() : "";
  const appLink = `${escape(appScheme)}://r/${id}`;

  const body = `<main class="wrap">
<article class="share${isRecipe ? "" : " book"}">
<div class="drink">
<p class="from mono">${sharedBy ? escape(words.sharedBy(sharedBy)) : words.sharedWithYou}</p>
<div class="art">${isRecipe
  ? `<img src="${sharePicture(id, "drink")}" alt="" width="800" height="800">`
  : `<img src="${sharePicture(id, "drinks")}" alt="" width="1000" height="400">`}</div>
<h1>${escape(preview.title)}</h1>
${isRecipe && preview.description ? `<p class="description">${escape(preview.description)}</p>` : ""}
<p class="mono">${escape(preview.subtitle)}</p>
</div>
<div class="sheet">
${recipeText ? sectionsHTML(recipeText, "h2") : drinksHTML(share, lang)}
<aside class="keep">
<h2>${escape(words.keep(isRecipe))}</h2>
<p>${words.pitch}</p>
${getTheApp(live, lang)}
<p class="have">${words.have(appLink, isRecipe)}</p>
</aside>
</div>
</article>
</main>`;
  const html = render(
    {
      lang,
      noSwitch: true,
      title: words.pageTitle(preview.title, isRecipe),
      description,
      path: `/r/${id}`,
      social: {
        type: "article",
        title: preview.title,
        description: socialDescription,
        image: { url: card, alt: preview.title },
      },
      noindex: true,
      banner: { appArgument: url },
      schema: schema ? jsonLD(schema) : undefined,
      styles,
      action: `<a class="pill" href="${appLink}">${escape(words.openInApp)}</a>`,
      body,
    },
    live,
  );
  return { html, lang, followsReader: drinks.some((d) => d?.fr) };
}

/** A page for an address with nothing behind it, in the language of the address (or the reader's,
 * for a share link). */
export function notFoundPage(kind: "share" | "page", live: boolean, lang: Lang = "en"): Response {
  const words = copy[lang].notFound;
  const title = words.title;
  const message = kind === "share" ? words.share : words.page;
  const home = lang === "en" ? "/" : "/fr/";
  const body = `<main class="wrap nowhere">
<img class="glass" src="/empty.webp" width="622" height="560" alt="">
<h1>${escape(title)}</h1>
<p>${escape(message)}</p>
<p>${kind === "share" ? "" : `<a href="${lang === "en" ? "/cocktails" : "/fr/cocktails"}">${escape(words.allCocktails)}</a><br>`}<a href="${home}">${escape(words.whatItDoes)}</a></p>
</main>`;
  const html = render({ lang, title: words.pageTitle, description: message, noindex: true, styles, body }, live);
  return new Response(html, { status: 404, headers: { "content-type": "text/html; charset=utf-8" } });
}
