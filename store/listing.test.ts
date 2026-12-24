// Checks the App Store listing (docs/store/app-store.md) and the screenshot captions
// (store/frames.json) against Apple's limits and the listing's own rules (#186).
// Run: node --test store/*.test.ts (scripts/test does).
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const root = new URL("../", import.meta.url);
const doc = readFileSync(new URL("docs/store/app-store.md", root), "utf8");
type Caption = { headline?: string; subline?: string; skip?: boolean };
const frames = JSON.parse(readFileSync(new URL("store/frames.json", root), "utf8")) as {
  devices: Record<string, unknown>;
  frames: ({ id: string; headline: string; subline: string } & Record<string, unknown>)[];
};
/** Every set's captions: the iPhone's, then each device's own (a variant keeps what it leaves out). */
const devices = Object.keys(frames.devices);
const sets = devices.map((device) =>
  frames.frames
    .map((f) => ({ ...f, ...((f[device] as Caption | undefined) ?? {}) }))
    .filter((f) => !f.skip)
    .map((f) => ({ id: `${device}/${f.id}`, headline: f.headline, subline: f.subline })),
);
const allCaptions = sets.flat();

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
const changelog = readFileSync(new URL("CHANGELOG.md", root), "utf8");

/** CHANGELOG.md's sections: `## Unreleased` or `## <version> (<date>)`, each a What's New. */
const releases = changelog
  .split(/^## /m)
  .slice(1)
  .map((chunk) => {
    const [heading, ...body] = chunk.split("\n");
    return { heading, text: body.join("\n").trim() };
  });
const whatsNew = releases.map((r) => r.text).join("\n");

// App Store Connect counts characters (UTF-16 code units are fine for this text).
const limits: [string, string, number][] = [
  ["name", name, 30],
  ["subtitle", subtitle, 30],
  ["keywords", keywords, 100],
  ["promotional text", promo, 170],
  ["description", description, 4000],
];

test("every field fits Apple's limit", () => {
  for (const [label, text, max] of limits) {
    assert.ok(text.length <= max, `${label}: ${text.length} > ${max}`);
    assert.ok(text.trim() === text && text.length > 0, `${label}: empty or padded`);
  }
});

test("the review notes fit App Store Connect's limit", () => {
  const notes = readFileSync(new URL("docs/store/review-notes.md", root), "utf8");
  const text = notes.match(/```text\n([\s\S]*?)\n```/)?.[1] ?? "";
  assert.ok(text.length > 0 && text.length <= 4000, `review notes: ${text.length} of 4000`);
  assert.doesNotMatch(text, /#\d/, "an internal issue number");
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
  const captions = allCaptions.map((f) => `${f.headline}\n${f.subline}`).join("\n");
  // The changelog may name what it removed (Painted); its own test bans IBA.
  const everything = [name, subtitle, keywords, promo, description, captions].join("\n");
  // Third parties' marks (2.3.7), and the two drinks named after one (#182) as featured drinks.
  for (const banned of [/\bIBA\b/i, /International Bartenders/i, /\bmartini\b/i, /Campari/i, /Aperol/i,
    /Angostura/i, /Painkiller/i, /Dark 'N' Stormy/i, /Painted/i]) {
    assert.doesNotMatch(everything, banned);
  }
});

test("no stock marketing phrases", () => {
  // The AI-isms two reviewers took out on #186: keep them out.
  const captions = allCaptions.map((f) => `${f.headline}\n${f.subline}`).join("\n");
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
  assert.deepEqual(devices.slice(0, 1), ["iphone"], "the iPhone set comes first");
  for (const set of sets) assert.ok(set.length >= 3 && set.length <= 10, `${set.length} frames`);
  for (const f of allCaptions) {
    // Short enough to read at the size search results show the first three frames.
    assert.ok(f.headline.length <= 32, `${f.id} headline: ${f.headline.length}`);
    assert.ok(f.subline.length <= 60, `${f.id} subline: ${f.subline.length}`);
  }
});

test("CHANGELOG.md: Unreleased first, then versions newest first, each fit for What's New", () => {
  assert.equal(releases[0]?.heading, "Unreleased", "the first section is ## Unreleased");
  const versions = releases.slice(1);
  assert.ok(versions.length > 0);
  for (const { heading, text } of versions) {
    assert.match(heading, /^\d+\.\d+\.\d+ \(\d{4}-\d{2}-\d{2}\)$/, `"## ${heading}" isn't "<version> (<date>)"`);
    assert.ok(text.length > 0, `${heading} is empty`);
  }
  for (const { heading, text } of releases) {
    // What's New takes at most 4000 characters (bullets joined, as scripts/whats-new prints them).
    assert.ok(text.replace(/\n +/g, " ").length <= 4000, `${heading} is too long for What's New`);
    assert.doesNotMatch(text, /\bIBA\b|#\d+|`/, `${heading}: no IBA, issue numbers or code in user-facing notes`);
  }
  const order = versions.map((v) => v.heading.split(" ")[0].split(".").map(Number));
  for (let i = 1; i < order.length; i++) {
    const [a, b] = [order[i - 1], order[i]];
    const newer = a[0] - b[0] || a[1] - b[1] || a[2] - b[2];
    assert.ok(newer > 0, `${versions[i - 1].heading} should be newer than ${versions[i].heading}`);
  }
});
