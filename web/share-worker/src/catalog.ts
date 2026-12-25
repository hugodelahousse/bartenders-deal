// The built-in cocktails, as the site knows them (#216). `cocktails.json` is the app's own export of
// its recipes (`scripts/site-cocktails`): amounts, words for the taste and similar drinks all come
// from the app, so nothing here formats or judges a recipe. Never edit the JSON by hand.
import data from "./cocktails.json" with { type: "json" };
import { axes } from "../public/search.js";
import { version } from "../../plate/pictures.ts";
import type { Pour } from "./recipe.ts";
import { copy, localized, type Lang } from "./i18n.ts";

export interface Cocktail {
  slug: string;
  id: string;
  name: string;
  /** Other names people know it by. */
  aliases?: string[];
  summary: string;
  /** The International Bartenders Association's page, for its official cocktails. */
  iba?: string;
  /** "Shaken" */
  method: string;
  glass: string;
  ice: string;
  minutes: number;
  /** RecipeKit's `BaseSpirit`s, the main one first. */
  spirits: string[];
  /** 1 to 3 on each axis it has. */
  taste: Record<string, number>;
  /** The app's one or two words for the taste. */
  words: string[];
  ingredients: Pour[];
  garnish: Pour[];
  steps: string[];
  /** Its defining bottles, as "key@family", for the search. */
  bottles: string[];
  related: { slug: string; than?: string }[];
  /** Its place among the app's "Popular drinks". */
  popular?: number;
  /** The recipe as the app shows it in French, when it's translated (#247). Its page is then also
   * at /fr/cocktails/<slug>. */
  fr?: Translated;
}

/** A recipe's text in another language. Amounts there are in its unit ("4,5 cl"), and its steps
 * carry their measures. */
export interface Translated {
  /** Its name in that language, only when people there call it something else ("Negroni blanc"). */
  name?: string;
  summary: string;
  /** Names people use for it in that language. */
  aliases?: string[];
  method: string;
  glass: string;
  ice: string;
  words: string[];
  ingredients: Pour[];
  garnish: Pour[];
  steps: string[];
  related: { slug: string; than?: string }[];
}

/** Whether a drink has its page in a language. */
export const isIn = (drink: Cocktail, lang: Lang) => lang === "en" || drink.fr !== undefined;

/** A drink as its page in `lang` shows it: the French text over the English, when there is one. */
export function shown(drink: Cocktail, lang: Lang): Cocktail {
  if (lang === "en" || !drink.fr) return drink;
  const { aliases, name, ...french } = drink.fr;
  // Its English name stays one to find it by.
  const names = [...(name ? [drink.name] : []), ...(drink.aliases ?? []), ...(aliases ?? [])];
  return { ...drink, ...french, name: name ?? drink.name, aliases: names.length ? names : undefined };
}

/** A drink's page: in `lang` when it's there, otherwise in English. */
export const drinkPath = (drink: Cocktail, lang: Lang) =>
  localized(`/cocktails/${drink.slug}`, isIn(drink, lang) ? lang : "en");

const key = (name: string) => name.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();

/** By name. */
export const cocktails = (data as unknown as Cocktail[]).toSorted((a, b) => (key(a.name) < key(b.name) ? -1 : 1));
export const bySlug = new Map(cocktails.map((c) => [c.slug, c]));
/** By recipe ID ("iba.negroni"), as share payloads name the built-in recipes. */
export const byID = new Map(cocktails.map((c) => [c.id, c]));
export const popular = cocktails
  .filter((c) => c.popular !== undefined)
  .sort((a, b) => a.popular! - b.popular!);

/** What the search needs of each drink (public/search.js), by name. */
export const searchItems = cocktails.map((c) => ({
  slug: c.slug,
  id: c.id,
  name: c.name,
  aliases: c.aliases ?? [],
  ingredients: [...c.ingredients, ...c.garnish].map((i) => i.name),
  taste: axes.map((axis) => c.taste[axis] ?? 0),
  words: c.words,
  bottles: c.bottles,
  spirits: c.spirits,
  method: c.method,
}));

export const slugify = (text: string) =>
  key(text)
    .replace(/['’.]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");

/** Where a drawing is served: a drink's (by slug) or a list's preview (`_gin`). drawings.ts draws it.
 * page: 800 px square; small: 240 px, for lists; preview: 1200×630, for links. */
export const picture = (name: string, use: "page" | "small" | "preview") =>
  `/drinks/${version}/${name}${{ page: "", small: "-small", preview: "-card" }[use]}.png`;

export interface SpiritPage {
  slug: string;
  /** "Gin cocktails" */
  title: string;
  /** "Gin" */
  short: string;
  /** The `BaseSpirit`s it covers. */
  spirits: string[];
  intro: string;
  /** The search description. */
  description: string;
  drinks: Cocktail[];
}

/** Spirits with a page, and the `BaseSpirit`s each covers. Their words are in copy/<lang>.ts. A
 * spirit gets a page once there are enough drinks to choose from and something to say about it. */
const spirits: [slug: string, covers: string[]][] = [
  ["gin", ["gin"]],
  ["rum", ["rum", "rhumAgricole"]],
  ["whiskey", ["whiskey", "scotch"]],
  ["vodka", ["vodka"]],
  ["tequila", ["tequila", "mezcal"]],
  ["brandy", ["brandy", "pisco"]],
  ["wine", ["wine"]],
];

const pagesIn = (lang: Lang, drinks: Cocktail[]): SpiritPage[] =>
  spirits.map(([slug, covers]) => ({
    slug,
    spirits: covers,
    ...copy[lang].cocktails.spirits[slug],
    drinks: drinks.filter((c) => c.spirits.some((s) => covers.includes(s))),
  }));

export const spiritPages: SpiritPage[] = pagesIn("en", cocktails);

/** The drinks translated into French, by name. */
export const frenchCocktails = cocktails.filter((c) => c.fr);

/** A French spirit page lists only translated drinks, so it waits until there are this many. */
export const frenchSpiritMinimum = 3;
export const frenchSpiritPages = pagesIn("fr", frenchCocktails).filter((p) => p.drinks.length >= frenchSpiritMinimum);

export const spiritPagesIn = (lang: Lang) => (lang === "en" ? spiritPages : frenchSpiritPages);

export const spiritPage = new Map(spiritPages.map((s) => [s.slug, s]));
export const frenchSpiritPage = new Map(frenchSpiritPages.map((s) => [s.slug, s]));

/** The spirit pages that list a drink, the one for its main spirit first. */
export const spiritPagesOf = (cocktail: Cocktail, lang: Lang = "en"): SpiritPage[] => [
  ...new Set(cocktail.spirits.flatMap((spirit) => spiritPagesIn(lang).find((page) => page.spirits.includes(spirit)) ?? [])),
];

/** Addresses people may guess, that lead to a drink or spirit under another name. */
export const redirects = new Map<string, string>([
  ["whisky", "whiskey"],
  ["mezcal", "tequila"],
  ["cognac", "brandy"],
  ["champagne", "wine"],
  ...cocktails.flatMap((c) => [c.name, ...(c.aliases ?? [])].map((name): [string, string] => [slugify(name), c.slug])),
]);

/** A drink's group on a spirit page, by what you notice first when you taste it. */
const groups: [title: string, has: (taste: (axis: string) => number) => boolean][] = [
  ["Bitter", (t) => t("bitter") >= 2],
  ["Strong", (t) => t("boozy") >= 3],
  ["Fresh and sour", (t) => t("sour") >= 2],
  ["Easygoing", (t) => t("boozy") <= 1],
  ["On the sweet side", () => true],
];

/** The page's drinks by taste, the largest group first. A group of one or two isn't a choice: those
 * go together at the end. */
export function byTaste(drinks: Cocktail[]): { title: string; drinks: Cocktail[] }[] {
  const all = groups.map(([title]) => ({ title, drinks: [] as Cocktail[] }));
  for (const drink of drinks) all[groups.findIndex(([, has]) => has((axis) => drink.taste[axis] ?? 0))].drinks.push(drink);
  const large = all.filter((g) => g.drinks.length > 2).sort((a, b) => b.drinks.length - a.drinks.length);
  const rest = drinks.filter((d) => !large.some((g) => g.drinks.includes(d)));
  return rest.length ? [...large, { title: "And a few more", drinks: rest }] : large;
}

export const cocktailPaths = [
  "/cocktails",
  ...spiritPages.map((s) => `/cocktails/${s.slug}`),
  ...cocktails.map((c) => `/cocktails/${c.slug}`),
];

/** The French pages: those that exist, each the mirror of an English one. */
export const frenchCocktailPaths = [
  "/fr/cocktails",
  ...frenchSpiritPages.map((s) => `/fr/cocktails/${s.slug}`),
  ...frenchCocktails.map((c) => `/fr/cocktails/${c.slug}`),
];
