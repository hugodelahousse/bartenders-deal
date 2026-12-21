// The site's pictures of drinks, drawn when they're first asked for and cached for good (#218): the
// built-in cocktails', the lists' link previews and the shares'. `web/plate` draws them, with the
// app's own renderer.
import iba from "../../../Packages/RecipeKit/Sources/RecipeKit/Resources/iba-cocktails.json" with { type: "json" };
import common from "../../../Packages/RecipeKit/Sources/RecipeKit/Resources/common-cocktails.json" with { type: "json" };
import { loadPictures, version, type Pictures } from "../../plate/pictures.ts";
import { bySlug, picture } from "./catalog.ts";
import { ingredientNames, splitPour } from "./recipe.ts";
import { SITE } from "./seo.ts";
import type { StoredShare } from "./shares.ts";

type Recipe = { id: string; glass: string };
const recipes = new Map([...iba.recipes, ...common.recipes].map((r) => [r.id, r as Recipe]));
const recipe = (slug: string) => recipes.get(bySlug.get(slug)?.id ?? "");

let pictures: Pictures | undefined;
let reload = () => {};

/** The two WebAssembly modules. A Worker can't compile them from a file, so its entry (worker.ts)
 * imports them, and the tests read them. */
export function useRenderer(plate: WebAssembly.Module, raster: WebAssembly.Module) {
  reload = () => { pictures = loadPictures(plate, raster); };
  reload();
}

/** Draws a little of everything, so that the first visitor's picture doesn't wait for the engine
 * to optimise the code: its processor time per request is limited, starting up isn't part of it. */
export function warmUp() {
  for (const slug of ["mojito", "clover-club", "mai-tai"]) pictures!.portrait(recipe(slug), 240);
  pictures!.card(recipe("negroni"), "Negroni", bySlug.get("negroni")!.ingredients);
}

/** How tall a drink stands next to a hurricane glass, garnish included. */
const heights: Record<string, number> = {
  cocktail: 0.68, rocks: 0.5, doubleRocks: 0.55, highball: 0.92, flute: 0.96, wine: 0.72, goblet: 0.72,
  hurricane: 1, copo: 0.72, tiki: 0.72, julepCup: 0.6, copperMug: 0.6, irishCoffee: 0.7, clayCup: 0.55,
};
const standing = (recipe: unknown) => ({ recipe, height: heights[(recipe as Recipe)?.glass] ?? 0.68 });

/** The lists' link previews: a headline and a few of their drinks. */
export const lineups: Record<string, { headline: string; drinks: string[] }> = {
  _cocktails: { headline: "Cocktail\nrecipes", drinks: ["mojito", "negroni", "cosmopolitan", "hurricane", "whiskey-sour", "spritz"] },
  _gin: { headline: "Gin\ncocktails", drinks: ["tom-collins", "negroni", "last-word", "gin-and-tonic", "bramble", "clover-club"] },
  _rum: { headline: "Rum\ncocktails", drinks: ["mojito", "daiquiri", "mai-tai", "hurricane", "cuba-libre"] },
  _whiskey: { headline: "Whiskey\ncocktails", drinks: ["old-fashioned", "manhattan", "new-york-sour", "boulevardier", "mint-julep"] },
  _vodka: { headline: "Vodka\ncocktails", drinks: ["espresso-martini", "moscow-mule", "cosmopolitan", "sea-breeze", "bloody-mary"] },
  _tequila: { headline: "Tequila and mezcal\ncocktails", drinks: ["margarita", "paloma", "naked-and-famous", "tequila-sunrise", "spicy-margarita"] },
  _brandy: { headline: "Brandy\ncocktails", drinks: ["sidecar", "horses-neck", "pisco-sour", "vieux-carre", "stinger"] },
  _wine: { headline: "Champagne and wine\ncocktails", drinks: ["spritz", "mimosa", "kir", "bellini", "champagne-cocktail"] },
};

/** `/drinks/…`: a built-in cocktail's picture or a list's. Null when there's no such picture. */
export async function drinkPicture(path: string, ctx?: ExecutionContext): Promise<Response | null> {
  const match =
    path.match(/^\/drinks\/([0-9a-f]{10})\/(_?[a-z0-9-]+?)(-small|-card)?\.png$/) ??
    // Where they were as files (#216), and may still be linked.
    path.match(/^\/drinks\/()(_?[a-z0-9-]+?)(-small)?\.(?:webp|jpg)$/);
  if (!match) return null;
  const [, drawn, name, size] = match;
  const lineup = Object.hasOwn(lineups, name) ? lineups[name] : undefined;
  const drink = recipe(name);
  if (!lineup && !drink) return null;
  const use = lineup || size === "-card" || path.endsWith(".jpg") ? "preview" : size ? "small" : "page";
  const address = picture(name, use);
  // An older drawing's address, from a page someone kept: send them to today's.
  if (drawn !== version || path !== address) return moved(address);
  return cached(address, ctx, {}, () =>
    lineup
      ? pictures!.lineup(lineup.headline, lineup.drinks.map((slug) => standing(recipe(slug))))
      : use === "preview"
        ? pictures!.card(drink, bySlug.get(name)!.name, bySlug.get(name)!.ingredients)
        : pictures!.portrait(drink, use === "small" ? 240 : 800),
  );
}

type Use = "card" | "drink" | "drinks";
/** Where a share's pictures are: `card` is its link preview, `drink` a recipe's drink alone and
 * `drinks` a book's first ones. */
export const sharePicture = (id: string, use: Use) => `/r/${id}/${use}-${version}.png`;

/** `/r/<id>/…`: a share's picture. */
export async function shareDrawing(
  id: string, file: string, ctx: ExecutionContext | undefined, load: () => Promise<StoredShare | null>,
): Promise<Response | null> {
  const match = file.match(/^(card|drinks?)-([0-9a-f]{10})\.png$/);
  // card.jpg: what the app uploaded before the Worker drew them, in previews already sent.
  const use = match ? (match[1] as Use) : file === "card.jpg" ? "card" : null;
  if (!use) return null;
  if (match?.[2] !== version) return (await load()) ? moved(sharePicture(id, use), unlisted) : null;
  // A day, not for good: a share someone asks us to remove goes, and its pictures with it.
  return cached(sharePicture(id, use), ctx, { ...unlisted, "cache-control": "public, max-age=86400" }, async () => {
    const share = await load();
    if (!share) return null;
    const { payload, preview } = share;
    if (use === "drink") return pictures!.portrait(payload.recipes[0], 800);
    const row = () => payload.recipes.slice(0, 5).map(standing);
    if (use === "drinks") return pictures!.row(row());
    if (payload.kind === "recipe") {
      const names = ingredientNames(payload.recipes[0]);
      const lines = preview.sections.find((s) => s.heading === "Ingredients")?.lines ?? [];
      return pictures!.card(payload.recipes[0], preview.title, lines.map((line) => splitPour(line, names)));
    }
    return pictures!.lineup(preview.title, row());
  });
}

/** Share pages and their pictures stay out of search results. A header, not robots.txt: chat apps
 * obey robots.txt too, and they need the page for its link preview. */
export const unlisted = { "x-robots-tag": "noindex" };

const moved = (location: string, headers: Record<string, string> = {}) =>
  new Response(null, { status: 302, headers: { location, "cache-control": "public, max-age=3600", ...headers } });

/** The picture at `address`, from the data center's cache or drawn and put there. The address holds
 * the drawings' version, so what's cached never goes stale. Kept for good unless `headers` say
 * otherwise. Null when there's nothing to draw. */
async function cached(
  address: string, ctx: ExecutionContext | undefined, headers: Record<string, string>,
  draw: () => Uint8Array | null | Promise<Uint8Array | null>,
): Promise<Response | null> {
  // One key whichever host it's asked on. Node has no cache.
  const cache = (globalThis.caches as unknown as { default: Cache } | undefined)?.default;
  const key = SITE + address;
  const hit = await cache?.match(key);
  if (hit) return hit;
  let png: Uint8Array | null;
  try {
    png = await draw();
  } catch (error) {
    // A share can hold a recipe this renderer doesn't know (a newer app's glass, say).
    console.error(`can't draw ${address}: ${error}`);
    // Anything but "not a recipe" is a crash, which can leave the module's memory in a bad state.
    if (!(error instanceof TypeError)) reload();
    return new Response(null, { status: 302, headers: { ...headers, location: "/landing.jpg", "cache-control": "public, max-age=300" } });
  }
  if (!png) return null;
  const response = new Response(png as BodyInit, {
    headers: {
      "content-type": "image/png",
      "content-length": String(png.length),
      "cache-control": "public, max-age=31536000, immutable",
      ...headers,
    },
  });
  if (cache) ctx?.waitUntil(cache.put(key, response.clone()));
  return response;
}
