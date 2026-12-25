import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { test } from "node:test";
import {
  bySlug,
  byTaste,
  cocktailPaths,
  cocktails,
  frenchCocktailPaths,
  frenchCocktails,
  frenchSpiritMinimum,
  frenchSpiritPages,
  popular,
  searchItems,
  spiritPages,
} from "../src/catalog.ts";
import { en } from "../src/copy/en.ts";
import { fr } from "../src/copy/fr.ts";
import { localized, preferredLanguage, unlocalized } from "../src/i18n.ts";
import { frenchSitemapPaths, sitemapPaths } from "../src/seo.ts";
import { makeSearch } from "../public/search.js";
import { version } from "../../plate/pictures.ts";
import { lineups, useRenderer } from "../src/drawings.ts";
import worker, { type Env } from "../src/index.ts";
import { escape } from "../src/layout.ts";
import { SUPPORT_EMAIL } from "../src/legal.ts";
import { clip } from "../src/page.ts";
import { splitPour } from "../src/recipe.ts";
import { isShareID, newShareID, parseUpload } from "../src/shares.ts";

const compiled = (file: string) => new WebAssembly.Module(readFileSync(new URL(`../../plate/${file}`, import.meta.url)));
useRenderer(compiled("plate.wasm"), compiled("raster.wasm"));

/** In-memory stand-in for a KV namespace (just what the Worker uses). */
function fakeKV() {
  const store = new Map<string, string>();
  return {
    store,
    async get(key: string, type?: string) {
      const value = store.get(key);
      if (value === undefined) return null;
      return type === "json" ? JSON.parse(value) : value;
    },
    async put(key: string, value: string) {
      store.set(key, value);
    },
  };
}

function env(vars: Partial<Env> = {}): Env & { SHARES: ReturnType<typeof fakeKV> } {
  return { SHARES: fakeKV(), APP_ID: "TEAM.com.example.app", APP_SCHEME: "bartendersdeal", ...vars } as never;
}

/** A recipe as the app writes it. */
const smoky = {
  id: "user.abc", name: "Smoky Negroni", source: "user", revision: 1, summary: "", technique: "stir", glass: "rocks", ice: "cubes",
  ingredients: [
    { name: "Mezcal", amount: { value: 30, unit: "ml" } },
    { name: "Campari", amount: { value: 30, unit: "ml" } },
  ],
  steps: ["Stir.", "Strain."],
  tags: { baseSpirits: ["mezcal"], flavors: [], strength: "strong" },
};

function upload(overrides: Record<string, unknown> = {}) {
  return {
    payload: {
      format: "bartendersdeal.share",
      version: 1,
      kind: "recipe",
      recipes: [smoky],
      sharedAt: "2026-12-08T12:00:00Z",
    },
    preview: {
      title: "Smoky <Negroni>",
      subtitle: "Stirred · Rocks glass",
      description: "Mezcal for gin.",
      sections: [
        { heading: "Ingredients", lines: ["30 ml Mezcal", "30 ml Campari"] },
        { heading: "Method", lines: ["Stir.", "Strain."], numbered: true },
      ],
    },
    ...overrides,
  };
}

const post = (body: unknown) =>
  new Request("https://share.test/api/shares", { method: "POST", body: JSON.stringify(body) });

async function createShare(e: Env, body = upload()) {
  const response = await worker.fetch(post(body), e);
  assert.equal(response.status, 201);
  return (await response.json()) as { id: string; url: string };
}

test("ids are short and readable", () => {
  for (let i = 0; i < 100; i++) {
    const id = newShareID();
    assert.ok(isShareID(id), id);
    assert.doesNotMatch(id, /[0O1lI]/);
  }
  assert.equal(isShareID("../../x"), false);
});

test("upload, then fetch the payload, the page and its pictures", async () => {
  const e = env();
  const { id, url } = await createShare(e);
  assert.equal(url, `https://share.test/r/${id}`);

  const payload = await worker.fetch(new Request(`https://share.test/api/shares/${id}`), e);
  assert.equal(payload.status, 200);
  assert.deepEqual(await payload.json(), upload().payload);

  const page = await worker.fetch(new Request(url), e);
  assert.equal(page.status, 200);
  const html = await page.text();
  assert.match(html, /<meta property="og:title" content="Smoky &lt;Negroni&gt;">/);
  assert.match(html, new RegExp(`og:image" content="https://lastwordbar.app/r/${id}/card-${version}.png"`));
  assert.match(html, /<ol class="method"><li>Stir\.<\/li><li>Strain\.<\/li><\/ol>/);
  assert.match(html, new RegExp(`href="bartendersdeal://r/${id}"`));
  assert.doesNotMatch(html, /<Negroni>/);

  assert.deepEqual(await size(await worker.fetch(new Request(`${url}/card-${version}.png`), e)), [1200, 630]);
  assert.deepEqual(await size(await worker.fetch(new Request(`${url}/drink-${version}.png`), e)), [800, 800]);
  assert.deepEqual([...e.SHARES.store.keys()], [`share:${id}`]);
});

test("the page credits the sender's name, escaped", async () => {
  const e = env();
  const { url } = await createShare(e, upload({ payload: { ...upload().payload, sharedBy: "Sam <3" } }));
  const html = await (await worker.fetch(new Request(url), e)).text();
  assert.match(html, /Shared by Sam &lt;3<\/p>/);
  const tooLong = upload({ payload: { ...upload().payload, sharedBy: "x".repeat(41) } });
  assert.equal((await worker.fetch(post(tooLong), env())).status, 400);
});

/** A picture's width and height, checking it is one. */
async function size(response: Response) {
  assert.equal(response.status, 200);
  assert.equal(response.headers.get("content-type"), "image/png");
  // A share's go within a day, in case it's removed. A cocktail's never change.
  const shared = response.headers.has("x-robots-tag");
  assert.match(response.headers.get("cache-control") ?? "", shared ? /max-age=86400$/ : /immutable/);
  const bytes = Buffer.from(await response.arrayBuffer());
  assert.equal(bytes.toString("latin1", 1, 4), "PNG");
  assert.equal(response.headers.get("content-length"), String(bytes.length));
  return [bytes.readUInt32BE(16), bytes.readUInt32BE(20)];
}
const get = (path: string, e: Env = env(), init?: RequestInit) => worker.fetch(new Request(`https://share.test${path}`, init), e);

test("apps that still upload a card can share, and nothing keeps it", async () => {
  const e = env();
  const { id } = await createShare(e, upload({ card: btoa("a JPEG") }) as never);
  assert.deepEqual([...e.SHARES.store.keys()], [`share:${id}`]);
  assert.doesNotMatch(e.SHARES.store.get(`share:${id}`)!, /card/i);
});

test("the address of an uploaded card, in previews already sent, leads to the drawing", async () => {
  const e = env();
  const { id } = await createShare(e);
  for (const old of ["card.jpg", "card-0123456789.png"]) {
    const response = await get(`/r/${id}/${old}`, e);
    assert.equal(response.status, 302);
    assert.equal(response.headers.get("location"), `/r/${id}/card-${version}.png`);
  }
  for (const nothing of ["/r/AAAAAAAA/card.jpg", `/r/AAAAAAAA/card-${version}.png`, `/r/${id}/card.gif`, "/r/nope/card.jpg"]) {
    assert.equal((await get(nothing, e)).status, 404, nothing);
  }
});

test("a share the renderer can't draw still has a preview", async () => {
  const e = env();
  for (const recipe of [{ id: "user.abc", name: "Smoky Negroni" }, { ...smoky, glass: "from a newer app" }, null]) {
    const { id } = await createShare(e, upload({ payload: { ...upload().payload, recipes: [recipe] } }));
    const response = await get(`/r/${id}/card-${version}.png`, e);
    assert.equal(response.status, 302);
    assert.equal(response.headers.get("location"), "/landing.jpg");
    assert.doesNotMatch(response.headers.get("cache-control")!, /immutable/);
    assert.equal((await get(`/r/${id}`, e)).status, 200);
  }
  const book = { ...upload().payload, kind: "book", recipes: [smoky, { ...smoky, glass: "highball" }], book: { title: "Mine", entries: [] } };
  const { id } = await createShare(e, upload({ payload: book }));
  assert.deepEqual(await size(await get(`/r/${id}/card-${version}.png`, e)), [1200, 630]);
  assert.deepEqual(await size(await get(`/r/${id}/drinks-${version}.png`, e)), [1000, 400]);
});

test("a picture is drawn once, then comes from the cache", async () => {
  const kept = new Map<string, Response>();
  const waiting: Promise<unknown>[] = [];
  const ctx = { waitUntil: (p: Promise<unknown>) => waiting.push(p) } as unknown as ExecutionContext;
  const real = Object.getOwnPropertyDescriptor(globalThis, "caches");
  Object.defineProperty(globalThis, "caches", {
    configurable: true,
    value: { default: { match: async (key: string) => kept.get(key)?.clone(), put: async (key: string, r: Response) => void kept.set(key, r) } },
  });
  try {
    const e = env();
    const { id } = await createShare(e);
    for (const path of [`/drinks/${version}/negroni.png`, `/r/${id}/card-${version}.png`]) {
      const first = await worker.fetch(new Request(`https://share.test${path}`), e, ctx);
      await Promise.all(waiting);
      const key = `https://lastwordbar.app${path}`;
      assert.ok(kept.has(key), path);
      const bytes = await first.arrayBuffer();
      // Whichever host asks, and however.
      kept.set(key, new Response("cached", kept.get(key)));
      const again = await worker.fetch(new Request(`https://old.workers.dev${path}?utm=x`), env(), ctx);
      assert.equal(await again.text(), "cached");
      assert.ok(bytes.byteLength > 1000);
    }
    assert.equal(kept.size, 2);
  } finally {
    if (real) Object.defineProperty(globalThis, "caches", real);
    else delete (globalThis as { caches?: unknown }).caches;
  }
});

test("rejects bad uploads", async () => {
  const bad = [
    upload({ payload: { ...upload().payload, format: "something.else" } }),
    upload({ payload: { ...upload().payload, kind: "recipe", recipes: [{}, {}] } }),
    upload({ payload: { ...upload().payload, kind: "book" } }),
    upload({ preview: { ...upload().preview, title: " " } }),
  ];
  for (const body of bad) {
    const response = await worker.fetch(post(body), env());
    assert.equal(response.status, 400, JSON.stringify(await response.json()));
  }
  assert.throws(() => parseUpload("not json"));
});

test("unknown and malformed ids are 404s", async () => {
  const e = env();
  assert.equal((await worker.fetch(new Request("https://share.test/r/AAAAAAAA"), e)).status, 404);
  assert.equal((await worker.fetch(new Request("https://share.test/r/..%2F"), e)).status, 404);
  assert.equal((await worker.fetch(new Request("https://share.test/api/shares/nope"), e)).status, 404);
});

test("serves the apple-app-site-association file", async () => {
  const response = await worker.fetch(
    new Request("https://share.test/.well-known/apple-app-site-association"),
    env(),
  );
  const aasa = (await response.json()) as { applinks: { details: { appIDs: string[] }[] } };
  assert.deepEqual(aasa.applinks.details[0].appIDs, ["TEAM.com.example.app"]);
});

test("rate limited uploads get a 429", async () => {
  const e = { ...env(), SHARE_LIMITER: { limit: async () => ({ success: false }) } } as Env;
  assert.equal((await worker.fetch(post(upload()), e)).status, 429);
});

test("serves the landing, privacy, support and terms pages, domain-agnostic", async () => {
  const e = env();
  const pages = {
    "/": /lists the drinks\s+you can make tonight/,
    "/privacy": /no accounts, no ads, no analytics, no tracking/,
    "/support": /How do I remove a recipe I shared\?/,
    "/terms": /Drink responsibly/,
  };
  for (const [path, marker] of Object.entries(pages)) {
    for (const host of ["https://share.test", "https://example.org"]) {
      const response = await worker.fetch(new Request(`${host}${path}`), e);
      assert.equal(response.status, 200, path);
      assert.equal(response.headers.get("content-type"), "text/html; charset=utf-8");
      const html = await response.text();
      assert.match(html, marker, path);
      // Every link is relative or to a fixed third party, so the pages move with the domain.
      assert.doesNotMatch(html, /share\.test|example\.org|workers\.dev/, path);
      // No scripts (JSON-LD is data), trackers or web fonts.
      assert.doesNotMatch(html, /<script(?! type="application\/ld\+json")|<iframe|@import|fonts\.googleapis/, path);
      assert.match(html, /href="\/privacy"/);
    }
  }
  assert.equal((await worker.fetch(new Request("https://share.test/privacy/"), e)).status, 200);
  const head = await worker.fetch(new Request("https://share.test/support", { method: "HEAD" }), e);
  assert.equal(head.status, 200);
  assert.equal(await head.text(), "");
});

test("the privacy policy covers what leaves the phone", async () => {
  const html = await (await worker.fetch(new Request("https://share.test/privacy"), env())).text();
  for (const topic of [/Camera and photos/, /Apple Intelligence/, /iCloud/, /Share links/, /never your notes/,
    /stays until you\s+ask us to remove it/, /IP address/, /No analytics, advertising or tracking/]) {
    assert.match(html, topic);
  }
  assert.match(html, new RegExp(`mailto:${SUPPORT_EMAIL.replaceAll(".", "\\.")}`));
});

test("www redirects to the apex, keeping the path and query", async () => {
  const response = await worker.fetch(new Request("https://www.lastwordbar.app/r/Pb7Prx7H?x=1"), env());
  assert.equal(response.status, 301);
  assert.equal(response.headers.get("location"), "https://lastwordbar.app/r/Pb7Prx7H?x=1");
});

test("the support address is on the app's domain", () => {
  assert.equal(SUPPORT_EMAIL, "support@lastwordbar.app");
});

// Search and link previews (#186).

/** The JSON-LD blocks in a page, parsed. */
const schemas = (html: string) =>
  [...html.matchAll(/<script type="application\/ld\+json">(.*?)<\/script>/gs)].map((m) => JSON.parse(m[1]));

test("a recipe page has preview tags and schema.org/Recipe, and is noindex", async () => {
  const e = env();
  const body = upload({ payload: { ...upload().payload, sharedBy: "Sam" } });
  const { id, url } = await createShare(e, body);
  // Served from the old host, it still names the canonical site.
  const html = await (await worker.fetch(new Request(url.replace("share.test", "old.workers.dev")), e)).text();
  const canonical = `https://lastwordbar.app/r/${id}`;
  assert.match(html, /<title>Smoky &lt;Negroni&gt; · Cocktail recipe · Last Word<\/title>/);
  assert.match(html, /<meta name="description" content="Mezcal for gin\. How to make it: 30 ml Mezcal, 30 ml Campari\.">/);
  assert.match(html, new RegExp(`<link rel="canonical" href="${canonical}">`));
  assert.match(html, new RegExp(`<meta property="og:url" content="${canonical}">`));
  // The sender's link stays out of search; the Recipe data is for recipe managers.
  assert.match(html, /<meta name="robots" content="noindex">/);
  assert.match(html, /<meta name="twitter:card" content="summary_large_image">/);
  assert.doesNotMatch(html, /old\.workers\.dev/);

  const [recipe] = schemas(html);
  assert.equal(recipe["@type"], "Recipe");
  assert.equal(recipe.name, "Smoky <Negroni>");
  assert.equal(recipe.url, canonical);
  assert.deepEqual(recipe.image, [`${canonical}/card-${version}.png`]);
  assert.equal(recipe.description, "Mezcal for gin.");
  assert.deepEqual(recipe.recipeIngredient, ["30 ml Mezcal", "30 ml Campari"]);
  assert.deepEqual(recipe.recipeInstructions, [
    { "@type": "HowToStep", text: "Stir." },
    { "@type": "HowToStep", text: "Strain." },
  ]);
  assert.equal(recipe.recipeCategory, "Cocktail");
  assert.deepEqual(recipe.author, { "@type": "Person", name: "Sam" });
  assert.match(recipe.datePublished, /^\d{4}-\d{2}-\d{2}$/);
});

test("JSON-LD can't be broken out of", async () => {
  const e = env();
  const title = "</script><script>alert(1)</script>";
  const { url } = await createShare(e, upload({ preview: { ...upload().preview, title } }));
  const html = await (await worker.fetch(new Request(url), e)).text();
  assert.doesNotMatch(html, /<script>alert/);
  assert.equal(schemas(html)[0].name, title);
});

test("a book page has search tags but no Recipe schema", async () => {
  const e = env();
  const book = upload({
    payload: { ...upload().payload, kind: "book", recipes: [{}, {}], book: { title: "Favorites", entries: [] } },
    preview: { title: "Sam's favorites", subtitle: "2 drinks", description: "Negroni and Daiquiri",
      sections: [{ heading: "Recipes", lines: ["Negroni", "Daiquiri"] }] },
  });
  const { id, url } = await createShare(e, book);
  const html = await (await worker.fetch(new Request(url), e)).text();
  assert.match(html, /<title>Sam&#39;s favorites · Last Word<\/title>/);
  assert.match(html, /<meta name="description" content="Negroni and Daiquiri">/);
  assert.match(html, new RegExp(`rel="canonical" href="https://lastwordbar.app/r/${id}"`));
  assert.match(html, /<meta name="robots" content="noindex">/);
  assert.deepEqual(schemas(html), []);
});

test("a missing share isn't indexed", async () => {
  const html = await (await worker.fetch(new Request("https://share.test/r/AAAAAAAA"), env())).text();
  assert.match(html, /<meta name="robots" content="noindex">/);
});

test("meta descriptions are clipped at a word", () => {
  assert.equal(clip("short"), "short");
  const long = clip("word ".repeat(60));
  assert.ok(long.length <= 160, String(long.length));
  assert.match(long, /word…$/);
});

test("the landing page: canonical, Open Graph and the app's JSON-LD", async () => {
  const html = await (await worker.fetch(new Request("https://example.org/"), env())).text();
  assert.match(html, /<title>Last Word: Cocktail Recipes for Your Home Bar<\/title>/);
  assert.match(html, /<link rel="canonical" href="https:\/\/lastwordbar\.app\/">/);
  assert.match(html, /<meta property="og:url" content="https:\/\/lastwordbar\.app\/">/);
  assert.match(html, /<meta property="og:image" content="https:\/\/lastwordbar\.app\/landing\.jpg">/);
  assert.match(html, /<meta name="twitter:card" content="summary_large_image">/);
  assert.doesNotMatch(html, /name="robots"/);
  const [app] = schemas(html);
  assert.equal(app["@type"], "MobileApplication");
  assert.equal(app.operatingSystem, "iOS");

  const support = await (await worker.fetch(new Request("https://example.org/support"), env())).text();
  assert.match(support, /rel="canonical" href="https:\/\/lastwordbar\.app\/support"/);
  const privacy = await (await worker.fetch(new Request("https://example.org/privacy"), env())).text();
  assert.doesNotMatch(privacy, /<script/);
  assert.match(privacy, /rel="canonical" href="https:\/\/lastwordbar\.app\/privacy"/);
});

test("robots.txt and sitemap.xml", async () => {
  const robots = await worker.fetch(new Request("https://share.test/robots.txt"), env());
  assert.equal(robots.status, 200);
  assert.equal(robots.headers.get("content-type"), "text/plain; charset=utf-8");
  const rules = await robots.text();
  assert.match(rules, /^Disallow: \/api\/$/m);
  assert.match(rules, /^Sitemap: https:\/\/lastwordbar\.app\/sitemap\.xml$/m);

  const sitemap = await worker.fetch(new Request("https://share.test/sitemap.xml"), env());
  assert.equal(sitemap.headers.get("content-type"), "application/xml; charset=utf-8");
  const locs = [...(await sitemap.text()).matchAll(/<loc>(.*?)<\/loc>/g)].map((m) => m[1]);
  assert.deepEqual(locs, ["/", ...cocktailPaths, "/support", "/privacy", "/terms", ...frenchSitemapPaths].map((p) => `https://lastwordbar.app${p}`));
  // Every listed page answers.
  for (const loc of locs) {
    const path = new URL(loc).pathname;
    assert.equal((await worker.fetch(new Request(`https://share.test${path}`), env())).status, 200, path);
  }
});

// The website (#215).

const html = async (path: string, e: Env) => (await worker.fetch(new Request(`https://share.test${path}`), e)).text();

test("until the app is released, no page points at the App Store", async () => {
  for (const vars of [{}, { APP_STORE: "pending" }, { APP_STORE: "Live?" }]) {
    const e = env(vars);
    const share = new URL((await createShare(e)).url).pathname;
    for (const path of ["/", "/support", "/privacy", "/terms", share, "/r/AAAAAAAA"]) {
      assert.doesNotMatch(await html(path, e), /apps\.apple\.com|apple-itunes-app|installUrl|app-store-badge/, path);
    }
    for (const path of ["/", share]) assert.match(await html(path, e), /Coming soon to the App Store/, path);
  }
});

test("once it's live, the badge, the banner and the JSON-LD do", async () => {
  const e = env({ APP_STORE: "live" });
  const { id } = await createShare(e);
  for (const path of ["/", `/r/${id}`]) {
    const page = await html(path, e);
    assert.match(page, /<a class="badge" href="https:\/\/apps\.apple\.com\/app\/id6845817268">/, path);
    assert.match(page, /alt="Download on the App Store"/, path);
    assert.doesNotMatch(page, /Coming soon/, path);
  }
  const banner = (argument = "") => new RegExp(`<meta name="apple-itunes-app" content="app-id=6845817268${argument}">`);
  assert.match(await html("/", e), banner());
  assert.match(await html("/support", e), banner());
  assert.match(await html(`/r/${id}`, e), banner(`, app-argument=https://lastwordbar.app/r/${id}`));
  assert.doesNotMatch(await html("/privacy", e), /apple-itunes-app/);
  assert.equal(schemas(await html("/", e))[0].installUrl, "https://apps.apple.com/app/id6845817268");
});

test("the deployed setting is pending or live", () => {
  const config = readFileSync(new URL("../wrangler.jsonc", import.meta.url), "utf8");
  assert.match(config, /"APP_STORE": "(pending|live)"/);
});

test("share pages and their cards ask search engines to stay out, by header too", async () => {
  const e = env();
  const { url } = await createShare(e);
  for (const address of [url, `${url}/card-${version}.png`, `${url}/card.jpg`]) {
    const response = await worker.fetch(new Request(address), e);
    assert.equal(response.headers.get("x-robots-tag"), "noindex", address);
  }
  assert.equal((await worker.fetch(new Request("https://share.test/"), e)).headers.get("x-robots-tag"), null);
});

test("ingredient lines split at the ingredient's name", () => {
  const names = ["Lime juice", "Fresh lime juice", "Sugar", "Soda water", "Mint sprig", "Lime"];
  assert.deepEqual(splitPour("20 ml Fresh lime juice", names), { amount: "20 ml", name: "Fresh lime juice", note: "" });
  assert.deepEqual(splitPour("2 tsp Sugar (white cane)", names), { amount: "2 tsp", name: "Sugar", note: "white cane" });
  assert.deepEqual(splitPour("Top up with Soda water (About 60 ml)", names), { amount: "Top up", name: "Soda water", note: "About 60 ml" });
  assert.deepEqual(splitPour("Mint sprig", names), { amount: "", name: "Mint sprig", note: "" });
  // Not in the payload: the line as the app wrote it.
  assert.deepEqual(splitPour("30 ml Mezcal", names), { amount: "", name: "30 ml Mezcal", note: "" });
});

test("a recipe page sets the amounts apart", async () => {
  const e = env();
  const recipe = { name: "Smoky Negroni", ingredients: [{ name: "Mezcal" }, { name: "<b>Bitter" }, null, { name: 3 }] };
  const sections = [{ heading: "Ingredients", lines: ["22.5 ml Mezcal", "1½ oz <b>Bitter"] }];
  const { url } = await createShare(e, upload({
    payload: { ...upload().payload, recipes: [recipe] }, preview: { ...upload().preview, sections },
  }));
  const page = await (await worker.fetch(new Request(url), e)).text();
  assert.match(page, /<span class="amount">22\.5 <small>ml<\/small><\/span> <span class="name">Mezcal<\/span>/);
  assert.match(page, /<span class="amount">1½ <small>oz<\/small><\/span> <span class="name">&lt;b&gt;Bitter<\/span>/);
});

const favorites = (recipes?: unknown) => upload({
  payload: { ...upload().payload, kind: "book", recipes: [{ name: "Negroni" }, {}], book: { title: "Favorites", entries: [] } },
  preview: { title: "Sam's favorites", subtitle: "2 cocktails", description: "Negroni and Daiquiri",
    sections: [{ heading: "Recipes", lines: ["Negroni · Built", "Daiquiri · Shaken"] }], recipes },
});

test("a book page has its recipes in full, or their names from an older app", async () => {
  const e = env();
  const full = await createShare(e, favorites([upload().preview, { ...upload().preview, title: "Daiquiri" }]));
  const page = await html(new URL(full.url).pathname, e);
  assert.equal(page.match(/<details>/g)?.length, 2);
  assert.match(page, /<summary><h2>Smoky &lt;Negroni&gt;<\/h2>/);
  assert.equal(page.match(/<h3>Method<\/h3>/g)?.length, 2);

  for (const recipes of [undefined, null, []]) {
    const older = await createShare(e, favorites(recipes));
    const names = await html(new URL(older.url).pathname, e);
    assert.match(names, /<h2>Negroni<\/h2>/);
    assert.doesNotMatch(names, /<details/);
  }
});

test("a book's recipe texts are checked like the rest of the preview", async () => {
  const text = upload().preview;
  const bad = [[{ ...text, title: "" }], [null], "x", [text, text, text], [{ ...text, sections: [{ heading: "x", lines: [3] }] }]];
  for (const recipes of bad) assert.equal((await worker.fetch(post(favorites(recipes)), env())).status, 400);
  // Only books have them.
  const single = upload({ preview: { ...text, recipes: [text] } });
  assert.equal((await worker.fetch(post(single), env())).status, 400);
});

test("an address with nothing behind it says so", async () => {
  const e = env();
  const share = await worker.fetch(new Request("https://share.test/r/AAAAAAAA"), e);
  assert.equal(share.status, 404);
  assert.match(await share.text(), /Ask whoever sent it for a new link/);
  const page = await worker.fetch(new Request("https://share.test/nope"), e);
  assert.equal(page.status, 404);
  assert.match(page.headers.get("content-type") ?? "", /html/);
  const api = await worker.fetch(new Request("https://share.test/api/nope"), e);
  assert.equal(api.status, 404);
  assert.match(api.headers.get("content-type") ?? "", /json/);
});

test("every page has the icons, and everything pages load is a file of ours", async () => {
  const e = env({ APP_STORE: "live" });
  const share = new URL((await createShare(e)).url).pathname;
  for (const path of ["/", "/privacy", "/support", "/terms", share, "/r/AAAAAAAA"]) {
    const page = await html(path, e);
    for (const icon of ["/favicon.ico", "/favicon.png", "/apple-touch-icon.png"]) assert.ok(page.includes(`href="${icon}"`), path);
    const loads = [...page.matchAll(/(?:src|srcset)="([^"]+)"|<link rel="(?:icon|preload|apple-touch-icon)" href="([^"]+)"|url\("([^"]+)"\)/g)]
      .map((m) => m[1] ?? m[2] ?? m[3]);
    assert.ok(loads.length > 4, path);
    for (const file of loads) {
      if (file === `${share}/drink-${version}.png`) continue;
      assert.match(file, /^\//, `${path} loads ${file}`);
      assert.ok(existsSync(new URL(`../public${file}`, import.meta.url)), `${path} loads ${file}`);
    }
  }
  assert.ok(existsSync(new URL("../public/landing.jpg", import.meta.url)));
});

test("every drink and list has its pictures", async () => {
  for (const { slug } of cocktails.filter((_, i) => i % 7 === 0)) {
    assert.deepEqual(await size(await get(`/drinks/${version}/${slug}.png`)), [800, 800], slug);
    assert.deepEqual(await size(await get(`/drinks/${version}/${slug}-small.png`)), [240, 240], slug);
    assert.deepEqual(await size(await get(`/drinks/${version}/${slug}-card.png`)), [1200, 630], slug);
  }
  assert.deepEqual(Object.keys(lineups).sort(), ["_cocktails", ...spiritPages.map((s) => `_${s.slug}`)].sort());
  for (const [name, { drinks }] of Object.entries(lineups)) {
    for (const slug of drinks) assert.ok(bySlug.has(slug), slug);
    assert.deepEqual(await size(await get(`/drinks/${version}/${name}-card.png`)), [1200, 630], name);
  }
  const head = await get(`/drinks/${version}/negroni.png`, env(), { method: "HEAD" });
  assert.equal(head.headers.get("content-type"), "image/png");
  assert.equal((await head.arrayBuffer()).byteLength, 0);
});

test("old addresses of the drinks' pictures lead to today's", async () => {
  const moves = {
    "/drinks/negroni.webp": "negroni.png",
    "/drinks/negroni-small.webp": "negroni-small.png",
    "/drinks/negroni.jpg": "negroni-card.png",
    "/drinks/_gin.jpg": "_gin-card.png",
    "/drinks/0123456789/negroni-small.png": "negroni-small.png",
  };
  for (const [old, now] of Object.entries(moves)) {
    const response = await get(old);
    assert.equal(response.status, 302, old);
    assert.equal(response.headers.get("location"), `/drinks/${version}/${now}`);
  }
  for (const nothing of ["/drinks/", "/drinks/nope.webp", `/drinks/${version}/nope.png`, `/drinks/${version}/constructor-card.png`]) {
    assert.equal((await get(nothing)).status, 404, nothing);
  }
});

// The built-in cocktails (#216)

const visit = async (path: string, e = env()) => worker.fetch(new Request(`https://share.test${path}`), e);
const between = (html: string, tag: string) => html.match(new RegExp(`<${tag}[^>]*>(.*?)</${tag}>`, "s"))?.[1] ?? "";

test("every built-in recipe has a page with its measures, method and names", async () => {
  assert.ok(cocktails.length > 100);
  for (const drink of cocktails) {
    const response = await visit(`/cocktails/${drink.slug}`);
    assert.equal(response.status, 200, drink.slug);
    assert.equal(response.headers.get("x-robots-tag"), null);
    const html = await response.text();
    assert.equal(between(html, "h1"), escape(drink.name));
    for (const text of [drink.summary, drink.glass, ...drink.steps, ...(drink.aliases ?? []), ...drink.ingredients.map((i) => i.name)]) {
      assert.ok(html.includes(escape(text)), `${drink.slug}: ${text}`);
    }
    assert.ok(drink.related.length >= 4, drink.slug);
    for (const { slug } of drink.related) assert.ok(html.includes(`href="/cocktails/${slug}"`) && bySlug.has(slug), slug);
    assert.doesNotMatch(html, /undefined|\bnull\b|NaN|noindex/);
    assert.doesNotMatch(html, /isn.t affiliated/, "the IBA credit is in the terms");
  }
});

test("a drink's page has both units, and its schema.org/Recipe is complete", async () => {
  const html = await (await visit("/cocktails/negroni")).text();
  assert.match(html, /<span class="amount ml">30 <small>ml<\/small><\/span> <span class="amount oz">1 <small>oz<\/small><\/span>/);
  assert.match(html, /<input type="radio" name="units" value="ml" autocomplete="off" checked>/);
  assert.match(html, /<link rel="canonical" href="https:\/\/lastwordbar.app\/cocktails\/negroni">/);
  for (const drink of cocktails) {
    const [recipe, crumbs] = schemas(await (await visit(`/cocktails/${drink.slug}`)).text());
    // What Google requires (name, image) and recommends, where we have it.
    assert.equal(recipe["@type"], "Recipe");
    assert.equal(recipe.name, drink.name);
    assert.equal(recipe.url, `https://lastwordbar.app/cocktails/${drink.slug}`);
    assert.equal(recipe.image.length, 2);
    for (const key of ["description", "recipeCategory", "keywords", "recipeYield"]) assert.ok(recipe[key], `${drink.slug} ${key}`);
    assert.equal(recipe.author.name, "Last Word");
    assert.match(recipe.totalTime, /^PT\d+M$/);
    assert.equal(recipe.recipeIngredient.length, drink.ingredients.length + drink.garnish.length);
    assert.deepEqual(recipe.recipeInstructions.map((s: { text: string }) => s.text), drink.steps);
    assert.equal(crumbs["@type"], "BreadcrumbList");
    assert.deepEqual(crumbs.itemListElement.map((c: { position: number }) => c.position), [1, 2, 3].slice(0, crumbs.itemListElement.length));
    assert.equal(crumbs.itemListElement.at(-1).item, recipe.url);
  }
  const [negroni] = schemas(html);
  assert.deepEqual(negroni.recipeIngredient.slice(0, 2), ["30 ml (1 oz) Gin", "30 ml (1 oz) Campari"]);
});

test("the index and the spirit pages list their drinks", async () => {
  const index = await (await visit("/cocktails")).text();
  for (const { slug } of [...cocktails, ...spiritPages]) assert.ok(index.includes(`href="/cocktails/${slug}"`), slug);
  assert.equal(popular.length, 12);
  for (const spirit of spiritPages) {
    assert.ok(spirit.drinks.length >= 10, `${spirit.slug} is too thin for a page`);
    assert.ok(!bySlug.has(spirit.slug), "a spirit and a drink can't share an address");
    const listed = byTaste(spirit.drinks).flatMap((g) => g.drinks);
    assert.deepEqual(new Set(listed), new Set(spirit.drinks));
    assert.equal(listed.length, spirit.drinks.length);
    const html = await (await visit(`/cocktails/${spirit.slug}`)).text();
    for (const drink of spirit.drinks) assert.ok(html.includes(`href="/cocktails/${drink.slug}"`));
    assert.equal(schemas(html)[0].mainEntity.numberOfItems, spirit.drinks.length);
  }
});

test("titles and descriptions are the pages' own, and fit a search result", async () => {
  const seen = new Map<string, string>();
  for (const path of ["/", ...cocktailPaths]) {
    const html = await (await visit(path)).text();
    const description = html.match(/<meta name="description" content="([^"]*)"/)![1];
    for (const text of [between(html, "title"), description]) {
      assert.equal(seen.get(text), undefined, `${path} repeats ${seen.get(text)}: ${text}`);
      seen.set(text, path);
    }
    assert.ok(description.length > 60, path);
  }
});

test("other names, capitals and trailing slashes lead to the one address", async () => {
  for (const [from, to] of [
    ["aperol-spritz", "spritz"],
    ["Negroni", "negroni"],
    ["negroni/", "negroni"],
    ["martini", "dry-martini"],
    ["pi%C3%B1a%20colada", "pina-colada"],
    ["whisky", "whiskey"],
  ]) {
    const response = await visit(`/cocktails/${from}`);
    assert.equal(response.status, 301, from);
    assert.equal(response.headers.get("location"), `https://share.test/cocktails/${to}`);
  }
  assert.equal((await visit("/cocktails/")).status, 301);
  for (const missing of ["nope", "%", "negroni/x", "../secret"]) {
    assert.equal((await visit(`/cocktails/${missing}`)).status, 404, missing);
  }
  assert.equal((await visit("/cocktailsx")).status, 404);
});

test("the sitemap has every cocktail page, and each of them answers", async () => {
  const xml = await (await visit("/sitemap.xml")).text();
  const paths = [...xml.matchAll(/<loc>https:\/\/lastwordbar.app(.*?)<\/loc>/g)].map((m) => m[1]);
  assert.equal(new Set(paths).size, paths.length);
  for (const path of cocktailPaths) assert.ok(paths.includes(path), path);
  for (const path of paths) assert.equal((await visit(path)).status, 200, path);
});

test("cocktail pages follow the App Store setting and load nothing from elsewhere", async () => {
  for (const path of ["/cocktails", "/cocktails/gin", "/cocktails/negroni"]) {
    const pending = await (await visit(path)).text();
    assert.doesNotMatch(pending, /apps\.apple\.com|apple-itunes-app/);
    assert.match(await (await visit(path, env({ APP_STORE: "live" }))).text(), /apple-itunes-app/);
    assert.doesNotMatch(pending, /(src|srcset)="(?!\/)/);
    // Scripts: the drawing's transition, inline, and the search on /cocktails.
    const files = [...pending.matchAll(/<script[^>]*src="([^"]+)"/g)].map((m) => m[1]);
    assert.deepEqual(files, path === "/cocktails" ? ["/search.js"] : []);
  }
  for (const path of ["/", "/privacy", "/support", "/terms"]) {
    assert.doesNotMatch(await (await visit(path)).text(), /<script(?! type="application\/ld\+json")/);
  }
});

test("the IBA is credited in the terms", async () => {
  assert.match(await (await visit("/terms")).text(), /iba-world\.com[^]*isn't affiliated with or endorsed by the IBA/);
});

test("the search answers as the app's does", () => {
  // The app's own answers (`SiteCocktailsTests`), over its recipes in the order of their slugs.
  const cases: { text: string; taste: boolean; hits: { slug: string; name: string; note?: string }[] }[] = JSON.parse(
    readFileSync(new URL("./search-cases.json", import.meta.url), "utf8"),
  );
  const search = makeSearch(searchItems.toSorted((a, b) => (a.slug < b.slug ? -1 : 1)));
  assert.ok(cases.length > 50);
  for (const { text, taste, hits } of cases) {
    const site = search(text);
    assert.equal(site.taste, taste, text);
    assert.deepEqual(
      site.hits.map((h) => [h.slug, h.name, h.note.toLowerCase()]),
      hits.map((h) => [h.slug, h.name, (h.note ?? "").replaceAll(" · ", ", ").toLowerCase()]),
      text,
    );
  }
});

test("a search can be loaded as a link, without scripts, and isn't indexed", async () => {
  const html = await (await visit("/cocktails?q=aperol%20spritz")).text();
  const shown = [...html.matchAll(/<li data-slug="([^"]+)">/g)].map((m) => m[1]);
  assert.ok(shown.includes("spritz"));
  assert.match(html, /<span class="called">Aperol Spritz<\/span>/);
  assert.match(html, /name="robots" content="noindex"/);
  assert.match(html, /rel="canonical" href="https:\/\/lastwordbar.app\/cocktails"/);
  const hostile = await (await visit(`/cocktails?q=${encodeURIComponent('"><script>alert(1)</script>')}`)).text();
  assert.doesNotMatch(hostile, /<script>alert/);
  assert.match(hostile, /No drinks match/);
  assert.doesNotMatch(await (await visit("/cocktails")).text(), /noindex/);
  const items = (await (await visit("/cocktails/search.json")).json()) as { slug: string }[];
  assert.deepEqual(items.map((i) => i.slug), cocktails.map((c) => c.slug));
});

// French (#247)

const lang = (html: string) => html.match(/<html lang="([^"]+)">/)?.[1];
const hreflangs = (html: string) =>
  Object.fromEntries([...html.matchAll(/<link rel="alternate" hreflang="([^"]+)" href="([^"]+)">/g)].map((m) => [m[1], m[2]]));

test("the reader's language comes from Accept-Language", () => {
  const cases: [string | null, string][] = [
    [null, "en"],
    ["", "en"],
    ["fr", "fr"],
    ["fr-FR,fr;q=0.9,en-US;q=0.8,en;q=0.7", "fr"],
    ["fr-CA", "fr"],
    ["en-GB,en;q=0.9,fr;q=0.8", "en"],
    ["de-DE,de;q=0.9,fr;q=0.7,en;q=0.5", "fr"],
    ["de-DE,de;q=0.9", "en"],
    ["en;q=0.5, fr;q=0.6", "fr"],
    ["fr;q=0, en;q=0.1", "en"],
    ["*", "en"],
    ["FR-be;q=1.0", "fr"],
    ["fr;q=abc", "en"],
  ];
  for (const [header, expected] of cases) assert.equal(preferredLanguage(header), expected, String(header));
});

test("French addresses mirror the English ones under /fr", () => {
  assert.equal(localized("/", "fr"), "/fr/");
  assert.equal(localized("/cocktails/negroni", "fr"), "/fr/cocktails/negroni");
  assert.equal(localized("/privacy", "en"), "/privacy");
  assert.deepEqual(unlocalized("/fr/"), { lang: "fr", path: "/" });
  assert.deepEqual(unlocalized("/fr/terms"), { lang: "fr", path: "/terms" });
  assert.deepEqual(unlocalized("/france"), { lang: "en", path: "/france" });
});

test("the copy has the same keys in English and French", () => {
  const shape = (value: unknown): unknown =>
    Array.isArray(value)
      ? value.map(shape)
      : value && typeof value === "object"
        ? Object.fromEntries(Object.entries(value).map(([k, v]) => [k, shape(v)]))
        : typeof value;
  assert.deepEqual(shape(fr), shape(en));
});

test("French follows the style: no space before a colon, a no-break one before ? ! ; and inside « »", () => {
  const texts: string[] = [];
  const walk = (value: unknown): void => {
    if (typeof value === "string") texts.push(value);
    // A function is checked by what it writes: a legal page with its helpers, the rest with names.
    else if (typeof value === "function") texts.push(value.length === 1 && value.toString().startsWith("(h") ? value({ mail: () => "<a>", date: "20 décembre 2026", developer: "Nom" }) : value("Nom", "Alias"));
    else if (value && typeof value === "object") Object.values(value).forEach(walk);
  };
  walk(fr);
  for (const text of texts) {
    assert.doesNotMatch(text, / :/, text);
    assert.doesNotMatch(text, / [?!;]/, text);
    assert.doesNotMatch(text, /« | »/, text);
    assert.doesNotMatch(text, /’/, `ASCII apostrophes: ${text}`);
  }
});

test("the French pages answer in French, with canonical and hreflang both ways", async () => {
  const pages = {
    "/": /Des cocktails avec votre bar/,
    "/privacy": /ni compte, ni publicité, ni mesure d&#39;audience, ni pistage|ni compte, ni publicité, ni mesure d'audience, ni pistage/,
    "/support": /Comment retirer une recette que j'ai partagée \?/,
    "/terms": /20 décembre 2026/,
    "/cocktails": /Recettes de cocktails/,
    "/cocktails/negroni": /Gin, Campari et vermouth rouge/,
  };
  for (const [english, marker] of Object.entries(pages)) {
    const french = localized(english, "fr");
    const response = await visit(french);
    assert.equal(response.status, 200, french);
    const page = await response.text();
    assert.equal(lang(page), "fr", french);
    assert.match(page, marker, french);
    assert.match(page, new RegExp(`<link rel="canonical" href="https://lastwordbar.app${french}">`), french);
    const alternates = { en: `https://lastwordbar.app${english}`, fr: `https://lastwordbar.app${french}`, "x-default": `https://lastwordbar.app${english}` };
    assert.deepEqual(hreflangs(page), alternates, french);
    // The English page points back, and each offers the other in the footer.
    const englishPage = await (await visit(english)).text();
    assert.equal(lang(englishPage), "en", english);
    assert.deepEqual(hreflangs(englishPage), alternates, english);
    assert.ok(englishPage.includes(`<a href="${french}" hreflang="fr" lang="fr">Français</a>`), english);
    assert.ok(page.includes(`<a href="${english}" hreflang="en" lang="en">English</a>`), french);
    // Links stay in French, and nothing English is left in the frame.
    assert.match(page, /<a class="mark" href="\/fr\/">/);
    assert.match(page, /href="\/fr\/privacy"/);
    assert.doesNotMatch(page, /Please drink responsibly|Coming soon|>Privacy<|>Terms</, french);
    assert.doesNotMatch(page, /undefined|\bnull\b|NaN/, french);
  }
  assert.equal((await visit("/fr/privacy/")).status, 200);
  const bare = await visit("/fr");
  assert.equal(bare.status, 301);
  assert.equal(bare.headers.get("location"), "https://share.test/fr/");
});

test("a translated drink's French page is the app's French", async () => {
  assert.ok(frenchCocktails.length >= 10);
  for (const drink of frenchCocktails) {
    const french = drink.fr!;
    const page = await (await visit(`/fr/cocktails/${drink.slug}`)).text();
    for (const text of [french.summary, french.method, french.glass, ...french.steps, ...french.ingredients.map((i) => i.name)]) {
      assert.ok(page.includes(escape(text)), `${drink.slug}: ${text}`);
    }
    // The unit switch shows only when some amount has an oz version.
    if (french.ingredients.some((i) => i.oz)) assert.ok(page.includes(">cl</label>"), drink.slug);
    for (const { slug } of french.related) {
      const other = bySlug.get(slug)!;
      // Similar drinks lead to their French page, or to the English one, said so.
      assert.ok(page.includes(other.fr ? `href="/fr/cocktails/${slug}"` : `href="/cocktails/${slug}" hreflang="en"`), slug);
    }
    const [recipe] = schemas(page);
    assert.equal(recipe.inLanguage, "fr");
    assert.equal(recipe.url, `https://lastwordbar.app/fr/cocktails/${drink.slug}`);
    assert.deepEqual(recipe.recipeInstructions.map((s: { text: string }) => s.text), french.steps);
  }
  const negroni = await (await visit("/fr/cocktails/negroni")).text();
  assert.match(negroni, /<span class="amount ml">3 <small>cl<\/small><\/span> <span class="amount oz">1 <small>oz<\/small><\/span>/);
  // A drink French calls something else goes by that name there, and by its own in English.
  assert.ok((await (await visit("/fr/cocktails/white-negroni")).text()).includes("<h1>Negroni blanc</h1>"));
  assert.ok((await (await visit("/cocktails/white-negroni")).text()).includes("<h1>White Negroni</h1>"));
});


/** Every built-in drink is translated now: these tests take a drink's French away while they run,
 * as a drink whose English moved past its translation would be. */
async function untranslatedDrink(run: (drink: (typeof cocktails)[number]) => Promise<void>) {
  const drink = cocktails.find((c) => c.slug === "air-mail") ?? cocktails[0];
  const french = drink.fr;
  delete drink.fr;
  try {
    await run(drink);
  } finally {
    drink.fr = french;
  }
}

test("an untranslated drink has no French page yet, and its English page claims none", () =>
  untranslatedDrink(async (drink) => {
  const response = await visit(`/fr/cocktails/${drink.slug}`);
  assert.equal(response.status, 302);
  assert.equal(response.headers.get("location"), `https://share.test/cocktails/${drink.slug}`);
  const page = await (await visit(`/cocktails/${drink.slug}`)).text();
  assert.deepEqual(hreflangs(page), {});
  // Its switch leads to the French home instead.
  assert.ok(page.includes(`<a href="/fr/" hreflang="fr" lang="fr">Français</a>`));
  // Other names lead to the French address, which then decides.
  const alias = await visit("/fr/cocktails/aperol-spritz");
  assert.equal(alias.headers.get("location"), "https://share.test/fr/cocktails/spritz");
  const missing = await visit("/fr/cocktails/nope");
  assert.equal(missing.status, 404);
  assert.match(await missing.text(), /Rien dans ce verre/);
  }));

test("French spirit pages wait for enough translated drinks, and list only those", async () => {
  for (const spirit of spiritPages) {
    const french = frenchSpiritPages.find((p) => p.slug === spirit.slug);
    const response = await visit(`/fr/cocktails/${spirit.slug}`);
    if (!french) {
      assert.equal(response.status, 302, spirit.slug);
      assert.deepEqual(hreflangs(await (await visit(`/cocktails/${spirit.slug}`)).text()), {}, spirit.slug);
      continue;
    }
    assert.ok(french.drinks.length >= frenchSpiritMinimum);
    assert.ok(french.drinks.every((d) => d.fr));
    const page = await response.text();
    for (const drink of french.drinks) assert.ok(page.includes(`href="/fr/cocktails/${drink.slug}"`), drink.slug);
    assert.equal(schemas(page)[0].mainEntity.numberOfItems, french.drinks.length);
  }
  const index = await (await visit("/fr/cocktails")).text();
  for (const drink of frenchCocktails) assert.ok(index.includes(`href="/fr/cocktails/${drink.slug}"`), drink.slug);
  assert.match(index, /<a href="\/cocktails" hreflang="en">toutes les recettes<\/a>/);
  // The search is the app's English one: it stays on /cocktails.
  assert.doesNotMatch(index, /search\.js/);
});

test("the sitemap pairs each page with its other language", async () => {
  const xml = await (await visit("/sitemap.xml")).text();
  assert.match(xml, /xmlns:xhtml="http:\/\/www\.w3\.org\/1999\/xhtml"/);
  const entries = [...xml.matchAll(/<url><loc>https:\/\/lastwordbar\.app(.*?)<\/loc>(.*?)<\/url>/g)].map((m) => ({
    path: m[1],
    alternates: Object.fromEntries([...m[2].matchAll(/hreflang="([^"]+)" href="https:\/\/lastwordbar\.app([^"]+)"/g)].map((a) => [a[1], a[2]])),
  }));
  assert.equal(entries.length, sitemapPaths.length + frenchSitemapPaths.length);
  const byPath = new Map(entries.map((e) => [e.path, e]));
  for (const french of [...frenchSitemapPaths, ...frenchCocktailPaths]) {
    const english = unlocalized(french).path;
    const expected = { en: english, fr: french, "x-default": english };
    assert.deepEqual(byPath.get(french)?.alternates, expected, french);
    assert.deepEqual(byPath.get(english)?.alternates, expected, english);
  }
  for (const { path, alternates } of entries) {
    if (!Object.keys(alternates).length) assert.ok(!frenchSitemapPaths.includes(localized(path, "fr")), path);
    assert.equal((await visit(path)).status, 200, path);
  }
});

test("French titles and descriptions are their own too, and pages load nothing from elsewhere", async () => {
  const seen = new Map<string, string>();
  for (const path of [...sitemapPaths, ...frenchSitemapPaths]) {
    const html = await (await visit(path)).text();
    const description = html.match(/<meta name="description" content="([^"]*)"/)![1];
    for (const text of [between(html, "title"), description]) {
      assert.equal(seen.get(text), undefined, `${path} repeats ${seen.get(text)}: ${text}`);
      seen.set(text, path);
    }
  }
  for (const path of frenchSitemapPaths) {
    const page = await (await visit(path, env({ APP_STORE: "live" }))).text();
    assert.doesNotMatch(page, /(src|srcset)="(?!\/)/, path);
    assert.deepEqual([...page.matchAll(/<script[^>]*src="([^"]+)"/g)], [], path);
  }
  assert.match(await (await visit("/fr/", env({ APP_STORE: "live" }))).text(), /alt="Télécharger dans l&#39;App Store"/);
  assert.match(await (await visit("/fr/")).text(), /Bientôt sur l&#39;App Store/);
});

/** A share of a built-in recipe, as an app in `language` would upload it. */
function builtInShare(id: string, language: "en" | "fr", kind: "recipe" | "book" = "recipe") {
  const drink = cocktails.find((c) => c.id === id)!;
  const recipe = { ...smoky, id, name: drink.name, source: id.split(".")[0] };
  const text = {
    title: drink.name,
    subtitle: language === "fr" ? "Au verre · Verre old fashioned" : "Built · Rocks glass",
    description: language === "fr" ? "Texte de l'expéditeur." : "The sender's text.",
    sections: [
      { heading: language === "fr" ? "Ingrédients" : "Ingredients", lines: ["30 ml Mezcal"] },
      { heading: language === "fr" ? "Méthode" : "Method", lines: ["Stir."], numbered: true },
    ],
  };
  const book = kind === "book" ? { book: { title: "Mes favoris", entries: [id] } } : {};
  const payload = { ...upload().payload, kind, recipes: [recipe], ...book };
  return upload({ payload, preview: kind === "book" ? { ...text, title: "Mes favoris", recipes: [text] } : text });
}

const read = async (e: Env, url: string, language?: string) =>
  worker.fetch(new Request(url, { headers: language ? { "accept-language": language } : {} }), e);

test("a shared built-in drink follows the reader's language", async () => {
  const e = env();
  const negroni = bySlug.get("negroni")!;
  const { url } = await createShare(e, builtInShare("iba.negroni", "en"));

  const french = await read(e, url, "fr-FR,fr;q=0.9,en;q=0.8");
  assert.equal(french.headers.get("vary"), "Accept-Language");
  const page = await french.text();
  assert.equal(lang(page), "fr");
  assert.ok(page.includes(escape(negroni.fr!.summary)));
  assert.ok(page.includes(escape(negroni.fr!.steps[1])));
  assert.match(page, /<span class="amount">3 <small>cl<\/small><\/span> <span class="name">Gin<\/span>/);
  assert.match(page, /Partagé avec vous/);
  assert.match(page, /Gardez-la dans Last Word/);
  assert.doesNotMatch(page, /The sender&#39;s text|Mezcal/);
  assert.deepEqual(hreflangs(page), {}, "one address for every reader");
  assert.equal(schemas(page)[0].recipeIngredient[0], "3 cl Gin");

  // An English reader gets the English recipe, even from a French sender's app.
  const { url: fromFrench } = await createShare(e, builtInShare("iba.negroni", "fr"));
  for (const language of [undefined, "en-US", "de-DE,de;q=0.9"]) {
    const response = await read(e, fromFrench, language);
    assert.equal(response.headers.get("vary"), "Accept-Language");
    const english = await response.text();
    assert.equal(lang(english), "en", language);
    assert.ok(english.includes(escape(negroni.summary)), language);
    assert.match(english, /<span class="amount">30 <small>ml<\/small><\/span> <span class="name">Gin<\/span>/);
    assert.doesNotMatch(english, /Texte de l&#39;expéditeur|Ingrédients/);
  }
});

test("a shared drink that isn't translated, or a user's own recipe, stays as it is", async () => {
  const e = env();
  await untranslatedDrink(async (untranslated) => {
    const { url } = await createShare(e, builtInShare(untranslated.id, "en"));
    const response = await read(e, url, "fr");
    assert.equal(response.headers.get("vary"), null);
    const page = await response.text();
    assert.equal(lang(page), "en");
    assert.ok(page.includes(escape(untranslated.summary)));
  });

  // A user's recipe is shown as the sender's app wrote it, whatever the reader reads.
  const own = await createShare(e);
  const mine = await read(e, own.url, "fr");
  assert.equal(mine.headers.get("vary"), null);
  const html = await mine.text();
  assert.equal(lang(html), "en");
  assert.match(html, /Mezcal for gin\./);
  assert.match(html, /Smoky &lt;Negroni&gt;/);
});

test("a shared book is in French only when every drink in it is", async () => {
  const e = env();
  const { url } = await createShare(e, builtInShare("iba.mojito", "en", "book"));
  const page = await (await read(e, url, "fr")).text();
  assert.equal(lang(page), "fr");
  assert.match(page, /<h1>Mes favoris<\/h1>/);
  assert.ok(page.includes(escape(bySlug.get("mojito")!.fr!.summary)));
  assert.match(page, /Gardez-les dans Last Word/);
  const english = await (await read(e, url, "en")).text();
  assert.equal(lang(english), "en");
  assert.ok(english.includes(escape(bySlug.get("mojito")!.summary)));
});
