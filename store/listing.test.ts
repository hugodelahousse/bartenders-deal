// Checks the App Store listing (docs/store/app-store.md) and the screenshot captions
// (store/frames.json) against Apple's limits and the listing's own rules (#186).
// Run: node --test store/*.test.ts (scripts/test does).
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const root = new URL("../", import.meta.url);
const doc = readFileSync(new URL("docs/store/app-store.md", root), "utf8");
const frames = JSON.parse(readFileSync(new URL("store/frames.json", root), "utf8")) as {
  frames: { id: string; headline: string; subline: string }[];
};

/** The fenced block under a `## <heading>` section: the text pasted into App Store Connect. */
function field(heading: string): string {
  const section = doc.split(/^## /m).find((s) => s.startsWith(heading));
  assert.ok(section, `no "## ${heading}" section`);
  const block = section.match(/```text\n([\s\S]*?)\n```/);
  assert.ok(block, `no text block under "## ${heading}"`);
  return block[1];
}

const name = field("Name");
const subtitle = field("Subtitle");
const keywords = field("Keywords");
const promo = field("Promotional text");
const description = field("Description");
const whatsNew = field("What's New");

// App Store Connect counts characters (UTF-16 code units are fine for this text).
const limits: [string, string, number][] = [
  ["name", name, 30],
  ["subtitle", subtitle, 30],
  ["keywords", keywords, 100],
  ["promotional text", promo, 170],
  ["description", description, 4000],
  ["what's new", whatsNew, 4000],
];

test("every field fits Apple's limit", () => {
  for (const [label, text, max] of limits) {
    assert.ok(text.length <= max, `${label}: ${text.length} > ${max}`);
    assert.ok(text.trim() === text && text.length > 0, `${label}: empty or padded`);
  }
});

test("name and keywords use their space", () => {
  assert.match(name, /^Last Word/);
  // Unused keyword characters are lost search terms.
  assert.ok(keywords.length >= 95, `keywords: only ${keywords.length} of 100`);
});

/** Lowercase words, plurals folded ("recipes" → "recipe"): the App Store matches both. */
const words = (text: string) =>
  text
    .toLowerCase()
    .split(/[^a-z0-9']+/)
    .filter(Boolean)
    .map((w) => (w.length > 3 && w.endsWith("s") && !w.endsWith("ss") ? w.slice(0, -1) : w));

test("keywords: commas only, no repeats of each other, the name or the subtitle", () => {
  assert.doesNotMatch(keywords, /, | ,/, "no spaces around commas");
  const terms = keywords.split(",");
  assert.ok(terms.every((t) => t.length > 0), "no empty keyword");
  const indexed = new Set(words(`${name} ${subtitle}`));
  const seen = new Set<string>();
  for (const word of words(keywords)) {
    assert.ok(!indexed.has(word), `"${word}" is already in the name or subtitle`);
    assert.ok(!seen.has(word), `"${word}" is repeated in the keywords`);
    seen.add(word);
  }
});

test("no IBA, brands or trademarked drink names anywhere in the listing or captions", () => {
  const captions = frames.frames.map((f) => `${f.headline}\n${f.subline}`).join("\n");
  const everything = [name, subtitle, keywords, promo, description, whatsNew, captions].join("\n");
  // Third parties' marks (2.3.7), and the two drinks named after one (#182) as featured drinks.
  for (const banned of [/\bIBA\b/i, /International Bartenders/i, /\bmartini\b/i, /Campari/i, /Aperol/i,
    /Angostura/i, /Painkiller/i, /Dark 'N' Stormy/i, /Painted/i]) {
    assert.doesNotMatch(everything, banned);
  }
});

test("no stock marketing phrases", () => {
  // The AI-isms two reviewers took out on #186: keep them out.
  const captions = frames.frames.map((f) => `${f.headline}\n${f.subline}`).join("\n");
  const copy = [subtitle, promo, description, whatsNew, captions].join("\n");
  for (const phrase of [/beautiful/i, /seamless/i, /effortless/i, /elevate/i, /unlock (the|more|new)/i,
    /\bnever\b/i, /\bin seconds\b/i, /\bby design\b/i, /\bone tap\b/i, /you'll love/i, /—/, /!/]) {
    assert.doesNotMatch(copy, phrase);
  }
});

test("the description's opening fits before the More link", () => {
  // The first ~3 lines (about 170 characters on an iPhone) show before "more": they must say
  // what the app is on their own.
  const opening = description.split("\n")[0];
  assert.ok(opening.length <= 180, `first paragraph is ${opening.length} characters`);
  assert.match(opening, /cocktail/i);
});

test("screenshot captions fit their frames", () => {
  assert.ok(frames.frames.length >= 3 && frames.frames.length <= 10);
  for (const f of frames.frames) {
    // Short enough to read at the size search results show the first three frames.
    assert.ok(f.headline.length <= 32, `${f.id} headline: ${f.headline.length}`);
    assert.ok(f.subline.length <= 60, `${f.id} subline: ${f.subline.length}`);
  }
});
