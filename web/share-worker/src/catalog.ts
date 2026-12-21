// The built-in cocktails, as the site knows them (#216). `cocktails.json` is the app's own export of
// its recipes (`scripts/site-cocktails`): amounts, words for the taste and similar drinks all come
// from the app, so nothing here formats or judges a recipe. Never edit the JSON by hand.
import data from "./cocktails.json" with { type: "json" };
import { axes } from "../public/search.js";
import { version } from "../../plate/pictures.ts";
import type { Pour } from "./recipe.ts";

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
}

const key = (name: string) => name.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();

/** By name. */
export const cocktails = (data as unknown as Cocktail[]).toSorted((a, b) => (key(a.name) < key(b.name) ? -1 : 1));
export const bySlug = new Map(cocktails.map((c) => [c.slug, c]));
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

// A spirit gets a page once there are enough drinks to choose from and something to say about it.
export const spiritPages: SpiritPage[] = [
  {
    slug: "gin",
    title: "Gin cocktails",
    short: "Gin",
    spirits: ["gin"],
    intro:
      "Gin brings its own botanicals, so it needs little help: lemon and sugar for a Tom Collins, vermouth for a Martini, Campari for a Negroni. A London dry suits nearly every drink here.",
    description: "Gin cocktail recipes with exact measures in ml and oz: the Negroni, Dry Martini, Tom Collins, Gimlet and more, sorted by taste.",
  },
  {
    slug: "rum",
    title: "Rum cocktails",
    short: "Rum",
    spirits: ["rum", "rhumAgricole"],
    intro:
      "White rum makes a Daiquiri or a Mojito. Aged and dark rums bring the caramel and spice that punches and tiki drinks are built on, sometimes several in one glass. Buy limes either way.",
    description: "Rum cocktail recipes with exact measures in ml and oz: the Daiquiri, Mojito, Mai Tai, Piña Colada and more, sorted by taste.",
  },
  {
    slug: "whiskey",
    title: "Whiskey cocktails",
    short: "Whiskey",
    spirits: ["whiskey", "scotch"],
    intro:
      "Bourbon is the sweeter one, rye is spicier, and Scotch can bring smoke. Between them they make the Old Fashioned, the Manhattan and the Rob Roy. Swap one for another and you get a different drink, often a good one.",
    description: "Whiskey cocktail recipes with exact measures in ml and oz: the Old Fashioned, Manhattan, Whiskey Sour, Boulevardier and more, sorted by taste.",
  },
  {
    slug: "vodka",
    title: "Vodka cocktails",
    short: "Vodka",
    spirits: ["vodka"],
    intro:
      "Vodka stays out of the way, so these taste of what goes with it: lime and ginger in a Moscow Mule, coffee in an Espresso Martini, tomato and spice in a Bloody Mary. Fresh juice matters more than an expensive bottle.",
    description: "Vodka cocktail recipes with exact measures in ml and oz: the Espresso Martini, Moscow Mule, Cosmopolitan, Bloody Mary and more, sorted by taste.",
  },
  {
    slug: "tequila",
    title: "Tequila and mezcal cocktails",
    short: "Tequila and mezcal",
    spirits: ["tequila", "mezcal"],
    intro:
      "Tequila, orange liqueur and lime make a Margarita, and several of these drinks start from there. Mezcal is the smoky relative. Look for 100% agave on the label of either.",
    description: "Tequila and mezcal cocktail recipes with exact measures in ml and oz: the Margarita, Paloma, Tequila Sunrise, Naked and Famous and more.",
  },
  {
    slug: "brandy",
    title: "Brandy cocktails",
    short: "Brandy",
    spirits: ["brandy", "pisco"],
    intro:
      "Cognac is the usual choice, in a Sidecar, an Alexander or a Sazerac. Apple brandy makes a Jack Rose. Pisco, the grape brandy of Peru and Chile, makes the Pisco Sour.",
    description: "Brandy, Cognac and pisco cocktail recipes with exact measures in ml and oz: the Sidecar, Sazerac, Pisco Sour, Alexander and more, sorted by taste.",
  },
  {
    slug: "wine",
    title: "Champagne and wine cocktails",
    short: "Champagne and wine",
    spirits: ["wine"],
    intro:
      "Something sparkling makes the quickest drinks on this site: a Bellini, a Mimosa or a Spritz is poured, not shaken. Sherry, vermouth and port are wines too, and carry a drink without a strong spirit.",
    description: "Champagne, Prosecco and wine cocktail recipes with exact measures in ml and oz: the Spritz, Mimosa, Bellini, Sangria and more, sorted by taste.",
  },
].map((page) => ({ ...page, drinks: cocktails.filter((c) => c.spirits.some((s) => page.spirits.includes(s))) }));

export const spiritPage = new Map(spiritPages.map((s) => [s.slug, s]));

/** The spirit pages that list a drink, the one for its main spirit first. */
export const spiritPagesOf = (cocktail: Cocktail): SpiritPage[] => [
  ...new Set(cocktail.spirits.flatMap((spirit) => spiritPages.find((page) => page.spirits.includes(spirit)) ?? [])),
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
