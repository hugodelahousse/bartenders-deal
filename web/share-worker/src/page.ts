// The pages behind share links (#215): a recipe, someone's favorites, and links that lead nowhere.
// Whoever opens one was sent a drink, probably on a phone and without the app: the page is the
// recipe, laid out like the app's own, and only then says how to get it into Last Word.
import { escape, getTheApp, render } from "./layout.ts";
import { jsonLD, recipeSchema, SITE } from "./seo.ts";
import type { RecipeText, Section, StoredShare } from "./shares.ts";

const styles = `
.share { padding-bottom: 8px; }
.from { position: relative; z-index: 1; margin: 4px 0 0; }
/* The card's left half is the drink on black; the name goes over the foot of the glass, as in the
   app. The drawing's margins run under the text, so it doesn't leave a hole. */
.art { width: min(100%, 400px); aspect-ratio: 1; margin: -8px auto -26%; overflow: hidden;
  -webkit-mask: linear-gradient(#000 62%, #0004 88%, transparent); mask: linear-gradient(#000 62%, #0004 88%, transparent); }
.art img { height: 100%; width: auto; max-width: none; }
.book .art { margin-bottom: -10%; }
.share h1 { position: relative; margin: 20px 0 14px; }
.share .description { font-size: 18px; margin: 0 0 8px; }
.share h2 { margin: 40px 0 4px; }
.pours, .method, .names { list-style: none; padding: 0; margin: 0; }
.pours li, .names li { display: flex; flex-direction: row-reverse; justify-content: space-between;
  align-items: baseline; gap: 20px; padding: 12px 0; border-bottom: 1px solid var(--line); }
.pours li:last-child, .names li:last-child { border-bottom: 0; }
.pours .name { flex: 1; font-size: 18px; }
.pours .note { display: block; }
.amount { font: 800 30px/1 var(--title); color: var(--yellow); white-space: nowrap; }
.amount small { font: 14px/1 var(--mono); color: var(--muted); margin-left: 5px; }
.method { counter-reset: step; }
.method li { counter-increment: step; display: grid; grid-template-columns: 40px 1fr; padding: 10px 0;
  font-size: 19px; line-height: 1.45; }
.method li::before { content: counter(step); font: 800 30px/.95 var(--title); color: var(--yellow); }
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
.keep { margin-top: 56px; background: var(--stock); border-radius: 20px; padding: 28px 24px; }
.keep h2 { margin: 0 0 10px; }
.keep > p:not(.soon) { margin: 0 0 20px; }
.keep .have { margin: 20px 0 0 !important; font-size: 15px; color: var(--muted); }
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

/** The names of a payload recipe's ingredients. The Worker doesn't validate payloads, so anything
 * unexpected just means no names. */
function ingredientNames(recipe: unknown): string[] {
  const ingredients = (recipe as { ingredients?: unknown } | null)?.ingredients;
  if (!Array.isArray(ingredients)) return [];
  return ingredients.map((i) => i?.name).filter((n): n is string => typeof n === "string" && n !== "");
}

/** An ingredient line the app formatted ("45 ml White rum (Cuban)"), split where the ingredient's
 * name starts, so the page can set the amount apart. Without a match it's all name. */
export function splitPour(line: string, names: string[]): { amount: string; name: string; note: string } {
  const candidates = names
    .map((name) => ({ name, at: line === name || line.startsWith(`${name} (`) ? 0 : line.indexOf(` ${name}`) + 1 }))
    .filter(({ name, at }) => {
      const rest = line.slice(at + name.length);
      return line.startsWith(name, at) && (rest === "" || (rest.startsWith(" (") && rest.endsWith(")")));
    })
    // "Lime juice" also ends "20 ml Fresh lime juice": the longest name is the ingredient's own.
    .sort((a, b) => b.name.length - a.name.length);
  const match = candidates[0];
  if (!match) return { amount: "", name: line, note: "" };
  return {
    amount: line.slice(0, match.at).trim().replace(/^Top up with$/, "Top up"),
    name: match.name,
    note: line.slice(match.at + match.name.length).trim().slice(1, -1),
  };
}

function amountHTML(amount: string): string {
  // "22.5 ml", "1½ oz": the number is what you read at the counter; the unit is small print.
  const measure = amount.match(/^([\d.,/½¼¾⅓⅔⅛⅜⅝⅞–-]+(?: [½¼¾⅓⅔⅛⅜⅝⅞])?) (.+)$/);
  return `<span class="amount">${measure ? `${escape(measure[1])} <small>${escape(measure[2])}</small>` : escape(amount)}</span> `;
}

function sectionHTML(section: Section, names: string[], tag: "h2" | "h3"): string {
  let list: string;
  if (section.numbered) {
    list = `<ol class="method">${section.lines.map((line) => `<li>${escape(line)}</li>`).join("")}</ol>`;
  } else {
    const items = section.lines.map((line) => {
      const { amount, name, note } = splitPour(line, names);
      const small = note ? ` <span class="note mono">${escape(note)}</span>` : "";
      return `<li>${amount ? amountHTML(amount) : ""}<span class="name">${escape(name)}${small}</span></li>`;
    });
    list = `<ul class="pours">${items.join("")}</ul>`;
  }
  return `<section><${tag}>${escape(section.heading)}</${tag}>${list}</section>`;
}

const sectionsHTML = (text: RecipeText, recipe: unknown, tag: "h2" | "h3") =>
  text.sections
    .filter((s) => s.lines.length > 0)
    .map((s) => sectionHTML(s, ingredientNames(recipe), tag))
    .join("\n");

/** A book's drinks, each opening to its recipe. Shares made before the app sent the recipes' text
 * (#215) only have a list of names. */
function drinksHTML({ preview, payload }: StoredShare): string {
  if (!preview.recipes?.length) {
    const lines = preview.sections.flatMap((s) => s.lines).map((line) => {
      const [name, ...rest] = line.split(" · ");
      return `<li><span class="mono">${escape(rest.join(", "))}</span><h2>${escape(name)}</h2></li>`;
    });
    return `<ul class="names drinks">${lines.join("")}</ul>`;
  }
  const byName = (name: string) => payload.recipes.find((r) => (r as { name?: unknown } | null)?.name === name);
  const items = preview.recipes.map(
    (text) => `<details${preview.recipes?.length === 1 ? " open" : ""}>
<summary><h2>${escape(text.title)}</h2><span class="mono">${escape(text.subtitle.split(" · ")[0])}</span></summary>
<div class="recipe">${text.description ? `<p>${escape(text.description)}</p>` : ""}
<p class="mono">${escape(text.subtitle)}</p>
${sectionsHTML(text, byName(text.title), "h3")}</div>
</details>`,
  );
  return `<div class="drinks">${items.join("\n")}</div>`;
}

/** The page behind a share link: the recipe (or book) as something to make a drink from, link
 * previews (Open Graph), and schema.org/Recipe for recipe managers. Search engines are asked not to
 * list it: it's the sender's link and can carry their name. URLs in the head name the canonical
 * site, whichever host served the page. */
export function sharePage(share: StoredShare, id: string, appScheme: string, live: boolean): string {
  const { preview, payload } = share;
  const url = `${SITE}/r/${id}`;
  const card = share.hasCard ? `${url}/card.jpg` : null;
  const isRecipe = payload.kind === "recipe";
  const socialDescription = preview.description || preview.subtitle;
  const ingredients = preview.sections.find((s) => s.heading === "Ingredients")?.lines ?? [];
  const description = clip(
    isRecipe && ingredients.length > 0
      ? `${preview.description ? `${preview.description} ` : ""}How to make it: ${ingredients.join(", ")}.`
      : socialDescription,
  );
  const schema = recipeSchema(share, url, card);
  const sharedBy = typeof payload.sharedBy === "string" ? payload.sharedBy.trim() : "";
  const appLink = `${escape(appScheme)}://r/${id}`;
  const what = isRecipe ? "this recipe" : "these recipes";

  const body = `<main class="wrap">
<article class="share${isRecipe ? "" : " book"}">
<div class="drink">
<p class="from mono">${sharedBy ? `Shared by ${escape(sharedBy)}` : "Shared with you"}</p>
${card ? `<div class="art"><img src="/r/${id}/card.jpg" alt="" width="1200" height="630"></div>` : ""}
<h1>${escape(preview.title)}</h1>
${isRecipe && preview.description ? `<p class="description">${escape(preview.description)}</p>` : ""}
<p class="mono">${escape(preview.subtitle)}</p>
</div>
<div class="sheet">
${isRecipe ? sectionsHTML(preview, payload.recipes[0], "h2") : drinksHTML(share)}
<aside class="keep">
<h2>Keep ${isRecipe ? "it" : "them"} in Last Word</h2>
<p>Last Word is an iPhone app that shows which drinks your own bottles make, then walks you through
them a step at a time. <a href="/">See what it does</a></p>
${getTheApp(live)}
<p class="have">Have the app? <a href="${appLink}">Open ${what} in Last Word</a> to save ${isRecipe ? "it" : "them"}.</p>
</aside>
</div>
</article>
</main>`;
  return render(
    {
      title: `${preview.title} · ${isRecipe ? "Cocktail recipe · " : ""}Last Word`,
      description,
      path: `/r/${id}`,
      social: {
        type: "article",
        title: preview.title,
        description: socialDescription,
        ...(card ? { image: { url: card, alt: preview.title } } : {}),
      },
      noindex: true,
      banner: { appArgument: url },
      schema: schema ? jsonLD(schema) : undefined,
      styles,
      action: `<a class="pill" href="${appLink}">Open in app</a>`,
      body,
    },
    live,
  );
}

/** A page for an address with nothing behind it. */
export function notFoundPage(kind: "share" | "page", live: boolean): Response {
  const [title, message] =
    kind === "share"
      ? [
          "Nothing in this glass",
          "This link doesn’t lead to a recipe. It may have been removed, or part of the address got lost on the way. Ask whoever sent it for a new link.",
        ]
      : ["Nothing in this glass", "There’s no page at this address."];
  const body = `<main class="wrap nowhere">
<img class="glass" src="/empty.webp" width="622" height="560" alt="">
<h1>${title}</h1>
<p>${message}</p>
<p><a href="/">See what Last Word does</a></p>
</main>`;
  const html = render({ title: "Not found · Last Word", description: message, noindex: true, styles, body }, live);
  return new Response(html, { status: 404, headers: { "content-type": "text/html; charset=utf-8" } });
}
