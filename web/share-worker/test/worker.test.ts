import assert from "node:assert/strict";
import { test } from "node:test";
import worker, { type Env } from "../src/index.ts";
import { SUPPORT_EMAIL } from "../src/legal.ts";
import { clip } from "../src/page.ts";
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

function env(): Env & { SHARES: ReturnType<typeof fakeKV> } {
  return { SHARES: fakeKV(), APP_ID: "TEAM.com.example.app", APP_SCHEME: "bartendersdeal" } as never;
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
  assert.match(html, /<ol><li>Stir\.<\/li><li>Strain\.<\/li><\/ol>/);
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
  assert.match(html, /Shared by Sam &lt;3 from Last Word/);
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
    "/": /Cocktails you can make tonight/,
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

test("a recipe page has search tags, the Smart App Banner and schema.org/Recipe", async () => {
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
  assert.match(html, new RegExp(`<meta name="apple-itunes-app" content="app-id=6845817268, app-argument=${canonical}">`));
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
  assert.match(html, /apple-itunes-app/);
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

test("the landing page: canonical, Open Graph, banner and the app's JSON-LD", async () => {
  const html = await (await worker.fetch(new Request("https://example.org/"), env())).text();
  assert.match(html, /<title>Last Word: Cocktail Recipes for Your Home Bar<\/title>/);
  assert.match(html, /<link rel="canonical" href="https:\/\/lastwordbar\.app\/">/);
  assert.match(html, /<meta property="og:url" content="https:\/\/lastwordbar\.app\/">/);
  assert.match(html, /<meta name="apple-itunes-app" content="app-id=6845817268">/);
  const [app] = schemas(html);
  assert.equal(app["@type"], "MobileApplication");
  assert.equal(app.installUrl, "https://apps.apple.com/app/id6845817268");
  assert.equal(app.operatingSystem, "iOS");

  const support = await (await worker.fetch(new Request("https://example.org/support"), env())).text();
  assert.match(support, /apple-itunes-app/);
  assert.match(support, /rel="canonical" href="https:\/\/lastwordbar\.app\/support"/);
  const privacy = await (await worker.fetch(new Request("https://example.org/privacy"), env())).text();
  assert.doesNotMatch(privacy, /apple-itunes-app|<script/);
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
