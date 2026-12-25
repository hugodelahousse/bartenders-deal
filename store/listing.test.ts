// Checks the App Store listing (docs/store/app-store.md, and its French docs/store/app-store.fr.md)
// and the screenshot captions (store/frames.json) against Apple's limits and the listing's own
// rules (#186, #247).
// Run: node --test store/*.test.ts (scripts/test does).
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const root = new URL("../", import.meta.url);
const read = (path: string) => readFileSync(new URL(path, root), "utf8");

type Caption = { headline: string; subline: string; do?: string[] };
const frames = JSON.parse(read("store/frames.json")) as {
  frames: (Caption & { id: string; route: string; fr?: Caption })[];
};

/** The fenced block under a `## <heading>` section: the text pasted into App Store Connect. */
function field(doc: string, heading: string): string {
  const section = doc.split(/^## /m).find((s) => s.startsWith(heading));
  assert.ok(section, `no "## ${heading}" section`);
  const block = section.match(/```text\n([\s\S]*?)\n```/);
  assert.ok(block, `no text block under "## ${heading}"`);
  return block[1];
}

/** A changelog's sections: `## Unreleased` or `## <version> (<date>)`, each a What's New. */
function releases(changelog: string) {
  return changelog
    .split(/^## /m)
    .slice(1)
    .map((chunk) => {
      const [heading, ...body] = chunk.split("\n");
      return { heading, text: body.join("\n").trim() };
    });
}

/** One App Store localization: its listing, its release notes and its captions. */
function listing(lang: "en" | "fr") {
  const doc = read(lang === "en" ? "docs/store/app-store.md" : `docs/store/app-store.${lang}.md`);
  const notes = releases(read(lang === "en" ? "CHANGELOG.md" : `CHANGELOG.${lang}.md`));
  const captions = frames.frames.map((f) => {
    const caption = lang === "en" ? f : f[lang];
    assert.ok(caption, `${f.id} has no "${lang}" captions in store/frames.json`);
    return { id: f.id, ...caption };
  });
  return {
    lang,
    name: field(doc, "Name"),
    subtitle: field(doc, "Subtitle"),
    keywords: field(doc, "Keywords"),
    promo: field(doc, "Promotional text"),
    description: field(doc, "Description"),
    releases: notes,
    whatsNew: notes.map((r) => r.text).join("\n"),
    captions,
    captionText: captions.map((c) => `${c.headline}\n${c.subline}`).join("\n"),
  };
}

const en = listing("en");
const fr = listing("fr");

/**
 * Lowercase words, accents kept, plurals folded ("recipes" → "recipe", "bouteilles" →
 * "bouteille"): the App Store matches both. French also folds an -x plural ("eaux").
 */
const words = (text: string, lang: string) =>
  text
    .toLowerCase()
    .split(/[^\p{L}\p{N}']+/u)
    .flatMap((w) => (lang === "fr" ? w.split("'") : [w])) // l'app, d'un: the article goes
    .filter((w) => w.length > 0)
    .map((w) => (w.length > 3 && /[^s]s$/.test(w) ? w.slice(0, -1) : w))
    .map((w) => (lang === "fr" && w.length > 3 && w.endsWith("aux") ? w.slice(0, -1) : w));

/** Accents off, to compare words the way a search that ignores them would. */
const plain = (word: string) => word.normalize("NFD").replace(/\p{M}/gu, "");

for (const l of [en, fr]) {
  test(`${l.lang}: every field fits Apple's limit`, () => {
    // App Store Connect counts characters (UTF-16 code units are fine for this text).
    const limits: [string, string, number][] = [
      ["name", l.name, 30],
      ["subtitle", l.subtitle, 30],
      ["keywords", l.keywords, 100],
      ["promotional text", l.promo, 170],
      ["description", l.description, 4000],
    ];
    for (const [label, text, max] of limits) {
      assert.ok(text.length <= max, `${label}: ${text.length} > ${max}`);
      assert.ok(text.trim() === text && text.length > 0, `${label}: empty or padded`);
    }
    // Keywords: Apple's 100 is safest read as bytes, which an accented letter counts twice.
    const bytes = Buffer.byteLength(l.keywords, "utf8");
    assert.ok(bytes <= 100, `keywords: ${bytes} bytes > 100`);
  });

  test(`${l.lang}: name and keywords use their space`, () => {
    assert.match(l.name, /^Last Word/);
    // Unused keyword characters are lost search terms.
    const bytes = Buffer.byteLength(l.keywords, "utf8");
    assert.ok(bytes >= 95, `keywords: only ${bytes} of 100 bytes`);
  });

  test(`${l.lang}: keywords: commas only, no repeats of each other, the name or the subtitle`, () => {
    assert.doesNotMatch(l.keywords, /, | ,/, "no spaces around commas");
    const terms = l.keywords.split(",");
    assert.ok(terms.every((t) => t.length > 0), "no empty keyword");
    const indexed = new Set(words(`${l.name} ${l.subtitle}`, l.lang).map(plain));
    const seen = new Set<string>();
    for (const word of words(l.keywords, l.lang).map(plain)) {
      assert.ok(!indexed.has(word), `"${word}" is already in the name or subtitle`);
      assert.ok(!seen.has(word), `"${word}" is repeated in the keywords`);
      seen.add(word);
    }
  });

  test(`${l.lang}: no IBA, brands or trademarked drink names anywhere in the listing or captions`, () => {
    // The changelog may name what it removed (Painted); its own test bans IBA.
    const everything = [l.name, l.subtitle, l.keywords, l.promo, l.description, l.captionText].join("\n");
    // Third parties' marks (2.3.7), and the two drinks named after one (#182) as featured drinks.
    for (const banned of [/\bIBA\b/i, /International Bartenders/i, /\bmartini\b/i, /Campari/i, /Aperol/i,
      /Angostura/i, /Painkiller/i, /Dark 'N' Stormy/i, /Painted/i]) {
      assert.doesNotMatch(everything, banned);
    }
  });

  test(`${l.lang}: the description's opening fits before the More link`, () => {
    // The first ~3 lines (about 170 characters on an iPhone) show before "more": they must say
    // what the app is on their own.
    const opening = l.description.split("\n")[0];
    assert.ok(opening.length <= 180, `first paragraph is ${opening.length} characters`);
    assert.match(opening, /cocktail/i);
  });

  test(`${l.lang}: screenshot captions fit their frames`, () => {
    assert.ok(l.captions.length >= 3 && l.captions.length <= 10);
    for (const c of l.captions) {
      // Short enough to read at the size search results show the first three frames.
      assert.ok(c.headline.length <= 32, `${c.id} headline: ${c.headline.length}`);
      assert.ok(c.subline.length <= 60, `${c.id} subline: ${c.subline.length}`);
    }
  });

  test(`${l.lang}: release notes fit What's New`, () => {
    for (const { heading, text } of l.releases) {
      // What's New takes at most 4000 characters (bullets joined, as scripts/whats-new prints them).
      assert.ok(text.replace(/\n +/g, " ").length <= 4000, `${heading} is too long for What's New`);
      assert.doesNotMatch(text, /\bIBA\b|#\d+|`/, `${heading}: no IBA, issue numbers or code in user-facing notes`);
    }
  });
}

test("the review notes fit App Store Connect's limit", () => {
  const notes = read("docs/store/review-notes.md");
  const text = notes.match(/```text\n([\s\S]*?)\n```/)?.[1] ?? "";
  assert.ok(text.length > 0 && text.length <= 4000, `review notes: ${text.length} of 4000`);
  assert.doesNotMatch(text, /#\d/, "an internal issue number");
});

test("en: no stock marketing phrases", () => {
  // The AI-isms two reviewers took out on #186: keep them out.
  const copy = [en.subtitle, en.promo, en.description, en.whatsNew, en.captionText].join("\n");
  for (const phrase of [/beautiful/i, /seamless/i, /effortless/i, /elevate/i, /unlock (the|more|new)/i,
    /\bnever\b/i, /\bin seconds\b/i, /\bby design\b/i, /\bone tap\b/i, /you'll love/i, /—/, /!/]) {
    assert.doesNotMatch(copy, phrase);
  }
});

test("fr: no stock marketing phrases", () => {
  // The French counterparts of #186's list, and the usual French app-store boilerplate.
  const copy = [fr.subtitle, fr.promo, fr.description, fr.whatsNew, fr.captionText].join("\n");
  for (const phrase of [/sans effort/i, /en (quelques|un clin d'œil|deux) (secondes|clics)/i, /en un (clic|geste|instant)/i,
    /d'un (simple )?(geste|clic|toucher)/i, /révolution/i, /incontournable/i, /ultime/i, /sublim/i,
    /magnifique/i, /époustouflant/i, /parfait/i, /à portée de (main|doigt)/i, /n'attendez plus/i,
    /dès (maintenant|aujourd'hui)/i, /expérience/i, /plongez/i, /l'art de/i, /\bjamais\b/i,
    /en toute simplicité/i, /un jeu d'enfant/i, /vous allez adorer/i, /\bélev(er|ez)\b/i,
    /\bdébloqu/i, /—/, /!/]) {
    assert.doesNotMatch(copy, phrase);
  }
});

test("fr: French typography (docs/l10n/fr-style.md)", () => {
  const copy = [fr.name, fr.subtitle, fr.promo, fr.description, fr.whatsNew, fr.captionText].join("\n");
  assert.doesNotMatch(copy, /\s:/, 'no space before ":"');
  assert.doesNotMatch(copy, /[^\u00a0\u202f][;?!»]/u, 'a no-break space before "; ? ! »"');
  assert.doesNotMatch(copy, /«[^\u00a0\u202f]/u, 'a no-break space after "«"');
  assert.doesNotMatch(copy, /[’‘“”]/, "ASCII apostrophes, « » for quotes");
  assert.doesNotMatch(copy, /\b\d+(\.\d+)? ?ml\b/i, "amounts in cl, not ml");
  assert.doesNotMatch(copy, /\btu\b|\bton\b|\btes\b|\bta\b/i, "vous, not tu");
});

test("fr: captions with their own actions type French", () => {
  // A French shot that types the English frame's text would show English in a French app.
  const typed = (actions?: string[]) => (actions ?? []).filter((a) => a.startsWith("type:"));
  for (const f of frames.frames) {
    for (const action of typed(f.do)) {
      assert.ok(f.fr?.do, `${f.id} does "${action}": give its fr block its own do`);
      assert.ok(!f.fr.do.includes(action), `${f.id}: the French shot also does "${action}"`);
    }
  }
});

test("CHANGELOG.md: Unreleased first, then versions newest first", () => {
  assert.equal(en.releases[0]?.heading, "Unreleased", "the first section is ## Unreleased");
  const versions = en.releases.slice(1);
  assert.ok(versions.length > 0);
  for (const { heading, text } of versions) {
    assert.match(heading, /^\d+\.\d+\.\d+ \(\d{4}-\d{2}-\d{2}\)$/, `"## ${heading}" isn't "<version> (<date>)"`);
    assert.ok(text.length > 0, `${heading} is empty`);
  }
  const order = versions.map((v) => v.heading.split(" ")[0].split(".").map(Number));
  for (let i = 1; i < order.length; i++) {
    const [a, b] = [order[i - 1], order[i]];
    const newer = a[0] - b[0] || a[1] - b[1] || a[2] - b[2];
    assert.ok(newer > 0, `${versions[i - 1].heading} should be newer than ${versions[i].heading}`);
  }
});

test("CHANGELOG.fr.md follows CHANGELOG.md, line for line", () => {
  // The French notes start with French (1.2.0): each of their sections is the English one, with
  // as many lines, from Unreleased down; older English versions have no French section.
  assert.equal(fr.releases[0]?.heading, "Unreleased", "the first section is ## Unreleased");
  const bullets = (text: string) => text.split("\n").filter((line) => line.startsWith("- ")).length;
  fr.releases.forEach(({ heading, text }, i) => {
    const english = en.releases[i];
    assert.equal(heading, english?.heading, `French section ${i + 1} is "${heading}", English "${english?.heading}"`);
    assert.equal(bullets(text), bullets(english.text), `${heading}: ${bullets(text)} French lines for ${bullets(english.text)} English`);
  });
});
