// The pages behind share links (#215): a recipe, someone's favorites, and links that lead nowhere.
// Whoever opens one was sent a drink, probably on a phone and without the app: the page is the
// recipe, laid out like the app's own, and only then says how to get it into Last Word.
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
/* A book's link preview, without its headline: the drinks along its foot. */
.book .art { aspect-ratio: 1200 / 330; margin: 12px auto 0; -webkit-mask: none; mask: none; }
.book .art img { height: 100%; object-fit: cover; object-position: bottom; }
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
  const card = SITE + sharePicture(id, "card");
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
<div class="art">${isRecipe
  ? `<img src="${sharePicture(id, "drink")}" alt="" width="800" height="800">`
  : `<img src="${sharePicture(id, "card")}" alt="" width="1200" height="630">`}</div>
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
        image: { url: card, alt: preview.title },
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
      : ["Nothing in this glass", "There’s no page at this address. If you were after a drink, it may be in the list."];
  const body = `<main class="wrap nowhere">
<img class="glass" src="/empty.webp" width="622" height="560" alt="">
<h1>${title}</h1>
<p>${message}</p>
<p>${kind === "share" ? "" : `<a href="/cocktails">All cocktails</a><br>`}<a href="/">See what Last Word does</a></p>
</main>`;
  const html = render({ title: "Not found · Last Word", description: message, noindex: true, styles, body }, live);
  return new Response(html, { status: 404, headers: { "content-type": "text/html; charset=utf-8" } });
}
