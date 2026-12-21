import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { test } from "node:test";
import worker, { type Env } from "../src/index.ts";
import { SUPPORT_EMAIL } from "../src/legal.ts";
import { clip, splitPour } from "../src/page.ts";
import { isShareID, newShareID, parseUpload } from "../src/shares.ts";

/** In-memory stand-in for a KV namespace (just what the Worker uses). */
function fakeKV() {
  const store = new Map<string, string | ArrayBuffer>();
  return {
    store,
    async get(key: string, type?: string) {
      const value = store.get(key);
      if (value === undefined) return null;
      if (type === "json") return JSON.parse(value as string);
      if (type === "arrayBuffer") return value;
      return value;
    },
    async put(key: string, value: string | Uint8Array) {
      store.set(key, typeof value === "string" ? value : value.slice().buffer);
    },
  };
}

function env(vars: Partial<Env> = {}): Env & { SHARES: ReturnType<typeof fakeKV> } {
  return { SHARES: fakeKV(), APP_ID: "TEAM.com.example.app", APP_SCHEME: "bartendersdeal", ...vars } as never;
}

const jpeg = btoa(String.fromCharCode(0xff, 0xd8, 0xff, 0xe0, 1, 2, 3));

function upload(overrides: Record<string, unknown> = {}) {
  return {
    payload: {
      format: "bartendersdeal.share",
      version: 1,
      kind: "recipe",
      recipes: [{ id: "user.abc", name: "Smoky Negroni" }],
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
    card: jpeg,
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

test("upload, then fetch the payload, the page and the card", async () => {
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
  assert.match(html, new RegExp(`og:image" content="https://lastwordbar.app/r/${id}/card.jpg"`));
  assert.match(html, /<ol class="method"><li>Stir\.<\/li><li>Strain\.<\/li><\/ol>/);
  assert.match(html, new RegExp(`href="bartendersdeal://r/${id}"`));
  assert.doesNotMatch(html, /<Negroni>/);

  const card = await worker.fetch(new Request(`${url}/card.jpg`), e);
  assert.equal(card.headers.get("content-type"), "image/jpeg");
  assert.equal(new Uint8Array(await card.arrayBuffer())[0], 0xff);
});

test("the page credits the sender's name, escaped", async () => {
  const e = env();
  const { url } = await createShare(e, upload({ payload: { ...upload().payload, sharedBy: "Sam <3" } }));
  const html = await (await worker.fetch(new Request(url), e)).text();
  assert.match(html, /Shared by Sam &lt;3<\/p>/);
  const tooLong = upload({ payload: { ...upload().payload, sharedBy: "x".repeat(41) } });
  assert.equal((await worker.fetch(post(tooLong), env())).status, 400);
});

test("a share without a card has no og:image", async () => {
  const e = env();
  const { url } = await createShare(e, upload({ card: undefined }));
  const html = await (await worker.fetch(new Request(url), e)).text();
  assert.doesNotMatch(html, /og:image/);
});

test("rejects bad uploads", async () => {
  const bad = [
    upload({ payload: { ...upload().payload, format: "something.else" } }),
    upload({ payload: { ...upload().payload, kind: "recipe", recipes: [{}, {}] } }),
    upload({ payload: { ...upload().payload, kind: "book" } }),
    upload({ preview: { ...upload().preview, title: " " } }),
    upload({ card: btoa("<svg/>") }),
    upload({ card: "%%%" }),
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
  assert.deepEqual(recipe.image, [`${canonical}/card.jpg`]);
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
  assert.deepEqual(locs, ["/", "/support", "/privacy", "/terms"].map((p) => `https://lastwordbar.app${p}`));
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
  for (const address of [url, `${url}/card.jpg`]) {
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
    for (const icon of ["/favicon.ico", "/favicon.svg", "/apple-touch-icon.png"]) assert.ok(page.includes(`href="${icon}"`), path);
    const loads = [...page.matchAll(/(?:src|srcset)="([^"]+)"|<link rel="(?:icon|preload|apple-touch-icon)" href="([^"]+)"|url\("([^"]+)"\)/g)]
      .map((m) => m[1] ?? m[2] ?? m[3]);
    assert.ok(loads.length > 4, path);
    for (const file of loads) {
      if (file === `${share}/card.jpg`) continue;
      assert.match(file, /^\//, `${path} loads ${file}`);
      assert.ok(existsSync(new URL(`../public${file}`, import.meta.url)), `${path} loads ${file}`);
    }
  }
  assert.ok(existsSync(new URL("../public/landing.jpg", import.meta.url)));
});
