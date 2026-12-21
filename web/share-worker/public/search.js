// The cocktails page's search: the app's own, in the browser. It ports BrowseQuery (names, other
// names, ingredients), SearchSpelling (typos), CatalogKit's TasteQuery with DrinkKinship ("like a
// Negroni, but lighter") and SearchInterpretation's mentions ("bitter and stirred with gin").
// The app's Apple Intelligence search isn't here. test/search-cases.json holds the app's answers to a
// list of searches (scripts/site-cocktails writes it) and the tests hold this file to them: change
// the app's search, and change this.
//
// The Worker uses it too, for /cocktails?q=…, so the search works without scripts. What someone types
// is only sent if they load or share that address.

/**
 * @typedef {{ slug: string, id: string, name: string, aliases: string[], ingredients: string[],
 *   taste: number[], words: string[], bottles: string[], spirits: string[], method: string }} Item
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

/** A spirit's or a method's other names (SearchInterpretation.synonyms). */
const spiritNames = {
  bourbon: "whiskey", whisky: "whiskey", rye: "whiskey", cognac: "brandy", rhum: "rhumAgricole",
  prosecco: "wine", champagne: "wine",
};
const methodNames = {
  shaken: "Shaken", stirred: "Stirred", blended: "Blended", frozen: "Blended", muddled: "Muddled", swizzled: "Swizzled",
};
const negations = new Set(["no", "not", "without", "isn't", "isnt", "except", "hold", "skip", "nothing", "never"]);
const clauseBreaks = new Set(["and", "with", "but", "that", "or", "plus"]);
/** Words in ingredient names that don't name one on their own (IngredientVocabulary.generic). */
const generic = new Set(
  `fresh juice syrup simple white dry sweet red green sparkling water slice zest peel sprig leaves leaf
  wedge twist wheel cube cubes powder bitters liqueur light dark gold aged old london de of the and a cane
  superfine crushed ice top drops dash fruit cocktail drink spiced superior premium hot cold strong sour
  classic good cuban rich extra fine plain pure brewed made house homemade chilled large small whole
  ground`.split(/\s+/),
);

/** Edits (a letter changed, added, dropped, or two neighbors swapped) from `a` to each prefix of `b`. */
function distances(a, b) {
  let beforeLast = [], last = Array.from({ length: b.length + 1 }, (_, j) => j);
  for (let i = 0; i < a.length; i++) {
    const row = [i + 1];
    for (let j = 0; j < b.length; j++) {
      let edits = Math.min(last[j + 1] + 1, row[j] + 1, last[j] + (a[i] === b[j] ? 0 : 1));
      if (i > 0 && j > 0 && a[i] === b[j - 1] && a[i - 1] === b[j]) edits = Math.min(edits, beforeLast[j - 1] + 1);
      row.push(edits);
    }
    [beforeLast, last] = [last, row];
  }
  return last;
}

/** How far a typed word is from a known one, lower is closer; `null` when it's too far. */
function misspelling(typed, word, mayBeUnfinished) {
  if (typed[0] !== word[0] && typed.length < 8) return null;
  const allowed = Math.max(typed.length, word.length) >= 8 && typed.length >= 7 ? 2 : 1;
  const mayBeStart = mayBeUnfinished && typed.length >= 6 && word.length > typed.length;
  if (Math.abs(typed.length - word.length) > allowed && !mayBeStart) return null;
  const edits = distances(typed, word);
  const whole = edits.at(-1) <= allowed ? edits.at(-1) * 2 : Infinity;
  const score = Math.min(whole, mayBeStart && Math.min(...edits) <= 1 ? 3 : Infinity);
  return score === Infinity ? null : score;
}

/** @param {Item[]} items in the order equal matches keep */
export function makeSearch(items) {
  const drinks = items.map((item) => ({
    ...item,
    level: Object.fromEntries(axes.map((axis, i) => [axis, item.taste[i] / 3])),
    nameKey: searchKey(item.name),
    aliasKeys: item.aliases.map(searchKey),
    ingredientKeys: item.ingredients.map(searchKey),
    foldedIngredients: item.ingredients.map(fold),
    fullNames: [item.name, ...item.aliases].map(searchTerms),
    phrases: [item.name, ...item.aliases].map(phrase),
    bottleKeys: item.bottles.map((bottle) => bottle.split("@")[0]),
    families: new Set(item.bottles.map((bottle) => bottle.split("@")[1])),
  }));
  const uses = new Map();
  for (const { bottleKeys } of drinks) for (const key of bottleKeys) uses.set(key, (uses.get(key) ?? 0) + 1);

  const known = new Set(
    drinks.flatMap((drink) =>
      [drink.nameKey, ...drink.aliasKeys, ...drink.ingredientKeys].flatMap((key) => key.split(/[^\p{L}\p{N}]+/u)),
    ),
  );
  const ingredientNames = [...new Set(drinks.flatMap((drink) => drink.foldedIngredients))];
  const ingredientWords = new Set(ingredientNames.flatMap((name) => name.split(" ")));

  /** What each term may stand for: itself, or the closest known words. */
  function readings(terms) {
    return terms.map((term, index) => {
      if (term.length < (terms.length === 1 ? 5 : 4) || known.has(term)) return [term];
      let best = Infinity, closest = [];
      for (const word of known) {
        if (word.length < 3) continue;
        const score = misspelling(term, word, index === terms.length - 1);
        if (score === null || score > best) continue;
        if (score < best) closest = [];
        best = score;
        closest.push(word);
      }
      return [term, ...closest];
    });
  }

  /** The terms are a drink's full name; each may stand for any of several words. */
  const isNamed = (terms) =>
    drinks.some((drink) =>
      drink.fullNames.some((name) => name.length === terms.length && terms.every((term, i) => term.includes(name[i]))),
    );

  /** `phrase` names an ingredient by whole words, and doesn't start on a generic one. */
  const isIngredient = (words) =>
    !generic.has(words[0]) && words.every((word) => ingredientWords.has(word)) &&
    ingredientNames.some((name) => ` ${name} `.includes(` ${words.join(" ")} `));

  /** What the text names outright besides the taste (SearchInterpretation.addMentions). */
  function mentions(text, anchor) {
    let rest = ` ${fold(text)} `;
    // The gin in "like a gin fizz" is the drink's name, not a request.
    for (const name of anchor ? [anchor.name, ...anchor.aliases] : []) rest = rest.replaceAll(` ${fold(name)}`, " ");
    const spirits = new Set(), methods = new Set(), ingredients = new Set(), avoided = new Set();
    for (const clause of rest.split(/[,.;]/)) {
      const words = clause.replaceAll("’", "'").split(/[^\p{L}']+/u).filter(Boolean);
      let negated = false;
      for (let i = 0; i < words.length; i++) {
        const word = words[i], spirit = spiritNames[word] ?? word;
        if (negations.has(word)) negated = true;
        else if (clauseBreaks.has(word)) negated = false;
        if (drinks.some((drink) => drink.spirits.includes(spirit))) {
          if (negated) avoided.add(word);
          else spirits.add(spirit);
        } else if (methodNames[word]) {
          if (!negated) methods.add(methodNames[word]);
        } else if (i + 1 < words.length && isIngredient([word, words[i + 1]])) {
          (negated ? avoided : ingredients).add(`${word} ${words[++i]}`);
        } else if (isIngredient([word])) (negated ? avoided : ingredients).add(word);
      }
    }
    for (const word of ingredients) avoided.delete(word);
    for (const spirit of spirits) ingredients.delete(spirit);
    return { spirits, methods, ingredients, avoided };
  }

  /** Spirits and ingredients count more than the method; what's ruled out goes last. */
  function mentionScore(drink, { spirits, methods, ingredients, avoided }) {
    const has = (term) => drink.ingredientKeys.some((key) => key.includes(searchKey(term)));
    let score = 3 * [...ingredients].filter(has).length;
    if (drink.spirits.some((spirit) => spirits.has(spirit))) score += 3;
    if (methods.has(drink.method)) score += 2;
    if ([...avoided].some(has)) score -= 100;
    return score;
  }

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
    if (!anchor && !Object.keys(shifts).length && !wants.length) return null;
    // A drink's full name stays a name search, taste words and all ("Whiskey Sour"), typos too.
    const terms = searchTerms(text);
    if (isNamed(terms.map((term) => [term])) || isNamed(readings(terms))) return null;
    return { anchor, shifts, wants: [...new Set(wants)], named: mentions(text, anchor) };
  }

  function byTaste({ anchor, shifts, wants, named }) {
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
    // What the text names first ("bitter and stirred with gin"); equal ones keep their taste order.
    for (const hit of scored) hit.named = mentionScore(hit.drink, named);
    scored.sort((a, b) => b.named - a.named);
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

  /** Read as a misspelling only when nothing matches as typed. */
  function byName(text) {
    const terms = searchTerms(text);
    const hits = matching(terms.map((term) => [term]));
    return hits.length ? hits : matching(readings(terms));
  }

  /** @param {string[][]} terms each may stand for any of several words */
  function matching(terms) {
    const has = (key, term) => term.some((word) => key.includes(word));
    const all = (key) => terms.every((term) => has(key, term));
    const names = [], aliases = [], ingredients = [];
    for (const drink of drinks) {
      const hit = { slug: drink.slug, name: drink.name, note: "" };
      if (all(drink.nameKey)) names.push(hit);
      // One ingredient ("vodka") is an ingredient search, not half of "Vodka Mule".
      else if (drink.ingredientKeys.some(all)) ingredients.push(hit);
      else if (drink.aliasKeys.some(all)) aliases.push({ ...hit, name: drink.aliases[drink.aliasKeys.findIndex(all)] });
      else if (terms.every((term) => [drink.nameKey, ...drink.ingredientKeys].some((key) => has(key, term)))) ingredients.push(hit);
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
