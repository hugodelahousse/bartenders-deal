// The cocktails page's search: the app's own, in the browser. It ports BrowseQuery (names, other
// names, ingredients) and CatalogKit's TasteQuery with DrinkKinship ("like a Negroni, but lighter").
// The app's Apple Intelligence search isn't here. test/search-cases.json holds the app's answers to a
// list of searches (scripts/site-cocktails writes it) and the tests hold this file to them: change
// the app's search, and change this.
//
// The Worker uses it too, for /cocktails?q=…, so the search works without scripts. What someone types
// is only sent if they load or share that address.

/**
 * @typedef {{ slug: string, id: string, name: string, aliases: string[], ingredients: string[],
 *   taste: number[], words: string[], bottles: string[] }} Item
 *   taste: 0 to 3 on each of `axes`. bottles: the ones that define the drink, as "key@family".
 * @typedef {{ slug: string, name: string, note: string }} Hit
 *   name: the one searched for, when that's another name. note: how it differs, or its taste.
 */

export const axes = ["sweet", "sour", "bitter", "boozy", "herbal", "fruity"];

const comparisons = {
  sweet: ["drier", "sweeter"], sour: ["less sour", "more sour"], bitter: ["less bitter", "more bitter"],
  boozy: ["lighter", "stronger"], herbal: ["less herbal", "more herbal"], fruity: ["less fruity", "fruitier"],
};

/** Phrases for a shift, longest first so "less sweet" wins over "sweet" (TasteQuery.shiftPhrases). */
const shiftPhrases = [
  ["less boozy", "boozy", -1], ["lower abv", "boozy", -1], ["less strong", "boozy", -1],
  ["more boozy", "boozy", 1], ["less sweet", "sweet", -1], ["more sweet", "sweet", 1],
  ["less sour", "sour", -1], ["more sour", "sour", 1], ["less tart", "sour", -1],
  ["more tart", "sour", 1], ["less bitter", "bitter", -1], ["more bitter", "bitter", 1],
  ["less herbal", "herbal", -1], ["more herbal", "herbal", 1],
  ["less fruity", "fruity", -1], ["more fruity", "fruity", 1],
  ["lighter", "boozy", -1], ["weaker", "boozy", -1], ["softer", "boozy", -1],
  ["stronger", "boozy", 1], ["boozier", "boozy", 1], ["sweeter", "sweet", 1],
  ["drier", "sweet", -1], ["sourer", "sour", 1], ["tarter", "sour", 1], ["fruitier", "fruity", 1],
];
const wantWords = [
  ["sweet", "sweet"], ["sour", "sour"], ["tart", "sour"], ["citrusy", "sour"], ["bitter", "bitter"],
  ["boozy", "boozy"], ["strong", "boozy"], ["spirit forward", "boozy"], ["herbal", "herbal"],
  ["fruity", "fruity"], ["tropical", "fruity"],
];

const fold = (text) => text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
const searchKey = (text) => fold(text).replace(/['’]/g, "");
const smallWords = new Set(["and", "&", "a", "an", "the"]);

function searchTerms(text) {
  const words = searchKey(text).split(/\s+/).filter(Boolean);
  const terms = words.filter((word) => !smallWords.has(word));
  return terms.length ? terms : words;
}

/** Lowercased words without punctuation, for taste phrases. */
const phrase = (text) => ` ${fold(text).split(/[^\p{L}\p{N}']+/u).filter(Boolean).join(" ")} `;

/** @param {Item[]} items in the order equal matches keep */
export function makeSearch(items) {
  const drinks = items.map((item) => ({
    ...item,
    level: Object.fromEntries(axes.map((axis, i) => [axis, item.taste[i] / 3])),
    nameKey: searchKey(item.name),
    aliasKeys: item.aliases.map(searchKey),
    ingredientKeys: item.ingredients.map(searchKey),
    fullNames: [item.name, ...item.aliases].map((name) => searchTerms(name).join(" ")),
    phrases: [item.name, ...item.aliases].map(phrase),
    bottleKeys: item.bottles.map((bottle) => bottle.split("@")[0]),
    families: new Set(item.bottles.map((bottle) => bottle.split("@")[1])),
  }));
  const uses = new Map();
  for (const { bottleKeys } of drinks) for (const key of bottleKeys) uses.set(key, (uses.get(key) ?? 0) + 1);

  /** How much of what defines `anchor` is in `drink`, rare bottles counting more: 0 to 1. */
  function kinship(drink, anchor) {
    let total = 0, shared = 0;
    for (const bottle of anchor.bottles) {
      const [key, family] = bottle.split("@");
      const weight = Math.log(drinks.length / uses.get(key)) ** 2;
      total += weight;
      if (drink.bottleKeys.includes(key)) shared += weight;
      else if (family && drink.families.has(family)) shared += 0.75 * weight;
    }
    return total > 0 ? shared / total : 0;
  }

  /** The text as a taste search, if it is one. */
  function readTaste(text) {
    // A drink's full name stays a name search, taste words and all ("Whiskey Sour").
    const named = searchTerms(text).join(" ");
    if (drinks.some((drink) => drink.fullNames.includes(named))) return null;
    let rest = phrase(text), anchor = null;
    const like = rest.indexOf(" like ");
    if (like >= 0) {
      const after = rest.slice(like + 5);
      let best = "";
      for (const drink of drinks) {
        for (const name of drink.phrases) {
          if (!after.includes(name) || name.length < best.length) continue;
          if (name.length === best.length && anchor.id < drink.id) continue;
          [best, anchor] = [name, drink];
        }
      }
      if (anchor) rest = rest.replaceAll(best, " ");
    }
    const shifts = {};
    for (const [words, axis, direction] of shiftPhrases) {
      if (!rest.includes(` ${words} `)) continue;
      shifts[axis] = direction;
      rest = rest.replaceAll(` ${words} `, " ");
    }
    const wants = anchor ? [] : wantWords.filter(([word]) => rest.includes(` ${word} `)).map(([, axis]) => axis);
    return anchor || Object.keys(shifts).length || wants.length ? { anchor, shifts, wants: [...new Set(wants)] } : null;
  }

  function byTaste({ anchor, shifts, wants }) {
    const scored = [];
    for (const drink of drinks) {
      if (drink === anchor) continue;
      const { level } = drink;
      const shifted = Object.entries(shifts).every(
        ([axis, direction]) => (level[axis] - (anchor ? anchor.level[axis] : 0.5)) * direction >= 0.1,
      );
      if (!shifted) continue;
      if (anchor) {
        let distance = 0;
        for (const axis of axes) {
          if (!(axis in shifts)) distance += (level[axis] - anchor.level[axis]) ** 2 * (axis === "boozy" ? 2 : 1);
        }
        scored.push({ drink, score: -Math.sqrt(distance) + 1.5 * kinship(drink, anchor) });
      } else if (wants.every((axis) => level[axis] >= 0.4)) {
        scored.push({ drink, score: wants.reduce((sum, axis) => sum + level[axis], 0) });
      }
    }
    scored.sort((a, b) => b.score - a.score || (a.drink.id < b.drink.id ? -1 : 1));
    return scored.slice(0, 20).map(({ drink }) => ({ slug: drink.slug, name: drink.name, note: note(drink, anchor, shifts) }));
  }

  /** What was asked first ("Lighter"), then the clearest other difference. */
  function note(drink, anchor, shifts) {
    let words = drink.words;
    if (anchor) {
      words = axes.filter((axis) => axis in shifts).map((axis) => comparisons[axis][shifts[axis] < 0 ? 0 : 1]);
      let most = null;
      for (const axis of axes) {
        const delta = drink.level[axis] - anchor.level[axis];
        if (!(axis in shifts) && (!most || Math.abs(delta) > Math.abs(most.delta))) most = { axis, delta };
      }
      if (most && Math.abs(most.delta) >= 0.15) words.push(comparisons[most.axis][most.delta < 0 ? 0 : 1]);
    }
    const line = words.join(", ").toLowerCase();
    return line.charAt(0).toUpperCase() + line.slice(1);
  }

  function byName(text) {
    const terms = searchTerms(text);
    const all = (key) => terms.every((term) => key.includes(term));
    const names = [], aliases = [], ingredients = [];
    for (const drink of drinks) {
      const hit = { slug: drink.slug, name: drink.name, note: "" };
      if (all(drink.nameKey)) names.push(hit);
      // One ingredient ("vodka") is an ingredient search, not half of "Vodka Mule".
      else if (drink.ingredientKeys.some(all)) ingredients.push(hit);
      else if (drink.aliasKeys.some(all)) aliases.push({ ...hit, name: drink.aliases[drink.aliasKeys.findIndex(all)] });
      else if (terms.every((term) => [drink.nameKey, ...drink.ingredientKeys].some((key) => key.includes(term)))) ingredients.push(hit);
    }
    return [...names, ...aliases, ...ingredients];
  }

  /** @returns {{ hits: Hit[], taste: boolean }} taste: the text was read as a taste, not as words */
  return (text, { keywords = false } = {}) => {
    const taste = keywords ? null : readTaste(text);
    return { hits: taste ? byTaste(taste) : byName(text), taste: taste !== null };
  };
}

/** "3 of 184 drinks", or why there are none. */
export const summary = (hits, total, text) =>
  hits.length ? `${hits.length} of ${total} drinks` : `No drinks match “${text.trim()}”. Try another spelling.`;

/** Wires up /cocktails. Its tiles are all on the page: a search orders and hides them. */
async function start() {
  const form = document.querySelector("form.search"), page = document.querySelector("main"), grid = document.querySelector("#drinks");
  const field = form.elements.q, count = form.querySelector(".count"), asWords = form.querySelector(".words");
  const tiles = new Map([...grid.children].map((tile) => [tile.dataset.slug, tile]));
  const items = await (await fetch("/cocktails/search.json")).json();
  const search = makeSearch(items);
  let keywords = "";

  function show() {
    const text = field.value;
    const searching = text.trim() !== "";
    const { hits, taste } = searching
      ? search(text, { keywords: keywords === text })
      : { hits: items.map(({ slug, name }) => ({ slug, name, note: "" })), taste: false };
    page.classList.toggle("searching", searching);
    count.textContent = searching ? summary(hits, items.length, text) : "";
    asWords.hidden = !taste;
    for (const tile of tiles.values()) tile.hidden = true;
    grid.append(
      ...hits.map(({ slug, name, note }) => {
        const tile = tiles.get(slug);
        tile.hidden = false;
        tile.querySelector(".called").textContent = name;
        tile.querySelector(".than").textContent = note;
        return tile;
      }),
    );
    history.replaceState(history.state, "", searching ? `/cocktails?q=${encodeURIComponent(text)}` : "/cocktails");
  }

  field.addEventListener("input", show);
  form.addEventListener("submit", (event) => {
    event.preventDefault();
    field.blur();
  });
  asWords.addEventListener("click", () => {
    keywords = field.value;
    show();
  });
  page.addEventListener("click", (event) => {
    const example = event.target.closest("a.try");
    if (!example || event.metaKey || event.ctrlKey || event.shiftKey) return;
    event.preventDefault();
    field.value = example.textContent;
    show();
  });
  // Typed before this loaded, or put back by the browser.
  if (field.value !== (new URLSearchParams(location.search).get("q") ?? "")) show();
}
if (typeof document !== "undefined") start();
