// Last Word share service: short links for shared recipes and recipe books.
//
//   POST /api/shares             upload { payload, preview } → 201 { id, url }
//   GET  /api/shares/<id>        the stored SharePayload (what the app imports)
//   GET  /r/<id>                 web page with Open Graph tags (link previews) + readable recipe
//   GET  /r/<id>/card-<version>.png, drink(s)-<version>.png   its pictures (drawings.ts)
//   GET  /.well-known/apple-app-site-association   universal links for /r/*
//   GET  /                                           the landing page (landing.ts)
//   GET  /cocktails, /cocktails/<drink or spirit>    the built-in cocktails (cocktails.ts)
//   GET  /cocktails/search.json                      what public/search.js searches
//   GET  /drinks/<version>/<name>.png                their pictures (drawings.ts)
//   GET  /privacy, /support, /terms                  the service's own pages (legal.ts)
//   GET  /robots.txt, /sitemap.xml                   for search engines (seo.ts)
//   GET  /fr/, /fr/cocktails…, /fr/privacy…          the same pages in French (i18n.ts)
//
// Images, fonts and icons are static files in public/, which Cloudflare serves before this runs.
//
// Served at https://lastwordbar.app (www.lastwordbar.app redirects there) and the old workers.dev
// host, which keeps answering for links sent before the move.
//
// Shares are immutable. No accounts: anyone with a link can read it, like a photo link.
import { searchItems } from "./catalog.ts";
import { cocktailRoute } from "./cocktails.ts";
import { drinkPicture, shareDrawing, unlisted } from "./drawings.ts";
import { preferredLanguage, unlocalized } from "./i18n.ts";
import { landingPage } from "./landing.ts";
import { legalPage, legalPaths } from "./legal.ts";
import { notFoundPage, sharePage } from "./page.ts";
import { robotsTxt, sitemapXml } from "./seo.ts";
import { isShareID, newShareID, parseUpload, UploadError, type StoredShare } from "./shares.ts";

export interface Env {
  SHARES: KVNamespace;
  SHARE_LIMITER?: RateLimit;
  /** `<team id>.<bundle id>`, for the AASA file. */
  APP_ID: string;
  /** Custom URL scheme, used by the page's "Open in Last Word" button. */
  APP_SCHEME: string;
  /** "live" once the app is on the App Store: every page then links to it. Anything else is
   * "pending", and pages say it's coming. */
  APP_STORE?: string;
}

const json = (body: unknown, status = 200, headers: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", ...headers },
  });

const immutable = { "cache-control": "public, max-age=31536000, immutable" };

export default {
  async fetch(request: Request, env: Env, ctx?: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);
    if (url.hostname.startsWith("www.")) {
      url.hostname = url.hostname.slice(4);
      return Response.redirect(url.toString(), 301);
    }
    const path = url.pathname;
    const method = request.method;
    const live = env.APP_STORE === "live";

    if (path === "/.well-known/apple-app-site-association" || path === "/apple-app-site-association") {
      return json(
        {
          applinks: {
            details: [{ appIDs: [env.APP_ID], components: [{ "/": "/r/*", comment: "Shared recipes and books" }] }],
          },
        },
        200,
        { "cache-control": "public, max-age=3600" },
      );
    }

    if (path === "/api/shares" && method === "POST") return create(request, env, url.origin);

    let match = path.match(/^\/api\/shares\/([^/]+)$/);
    if (match && method === "GET") {
      const share = await load(env, match[1]);
      return share ? json(share.payload, 200, immutable) : json({ error: "not found" }, 404);
    }

    match = path.match(/^\/r\/([^/]+)\/([^/]+)$/);
    if ((match || path.startsWith("/drinks/")) && (method === "GET" || method === "HEAD")) {
      const id = match?.[1];
      const drawing = id ? await shareDrawing(id, match![2], ctx, () => load(env, id)) : await drinkPicture(path, ctx);
      if (!drawing) return new Response("Not found", { status: 404 });
      return method === "HEAD" ? new Response(null, drawing) : drawing;
    }

    match = path.match(/^\/r\/([^/]+)\/?$/);
    if (match && (method === "GET" || method === "HEAD")) {
      const share = await load(env, match[1]);
      if (!share) return notFoundPage("share", live, preferredLanguage(request.headers.get("accept-language")));
      const page = sharePage(share, match[1], env.APP_SCHEME, live, preferredLanguage(request.headers.get("accept-language")));
      return new Response(page.html, {
        headers: {
          "content-type": "text/html; charset=utf-8",
          "cache-control": "public, max-age=3600",
          ...unlisted,
          // A built-in drink is shown in the reader's language.
          ...(page.followsReader ? { vary: "Accept-Language" } : {}),
        },
      });
    }

    if ((path === "/robots.txt" || path === "/sitemap.xml") && (method === "GET" || method === "HEAD")) {
      const [body, type] = path === "/robots.txt" ? [robotsTxt, "text/plain"] : [sitemapXml(), "application/xml"];
      return new Response(method === "HEAD" ? null : body, {
        headers: { "content-type": `${type}; charset=utf-8`, "cache-control": "public, max-age=86400" },
      });
    }

    if (path === "/cocktails/search.json" && method === "GET") {
      return json(searchItems, 200, { "cache-control": "public, max-age=300" });
    }

    if (path === "/fr") return Response.redirect(`${url.origin}/fr/${url.search}`, 301);
    const { lang, path: english } = unlocalized(path);

    if (/^\/cocktails(\/|$)/.test(english) && (method === "GET" || method === "HEAD")) {
      const route = cocktailRoute(english, live, url.searchParams.get("q") ?? "", lang);
      if (!route) return notFoundPage("page", live, lang);
      if ("redirect" in route) return Response.redirect(`${url.origin}${route.redirect}`, route.status ?? 301);
      return new Response(method === "HEAD" ? null : route.html, {
        headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=300" },
      });
    }

    const page = legalPaths[english.replace(/\/$/, "")];
    if ((page || english === "/") && (method === "GET" || method === "HEAD")) {
      const html = page ? legalPage(page, live, lang) : landingPage(live, lang);
      return new Response(method === "HEAD" ? null : html, {
        headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=3600" },
      });
    }
    if (method === "GET" && !path.startsWith("/api/")) return notFoundPage("page", live, lang);
    return json({ error: "not found" }, 404);
  },
} satisfies ExportedHandler<Env>;

async function load(env: Env, id: string): Promise<StoredShare | null> {
  if (!isShareID(id)) return null;
  return env.SHARES.get<StoredShare>(`share:${id}`, "json");
}

async function create(request: Request, env: Env, origin: string): Promise<Response> {
  if (env.SHARE_LIMITER) {
    const key = request.headers.get("cf-connecting-ip") ?? "unknown";
    const { success } = await env.SHARE_LIMITER.limit({ key });
    if (!success) return json({ error: "slow down" }, 429, { "retry-after": "60" });
  }
  const declared = Number(request.headers.get("content-length") ?? 0);
  if (declared > 1_500_000) return json({ error: "too large" }, 413);

  let parsed;
  try {
    parsed = parseUpload(await request.text());
  } catch (error) {
    if (error instanceof UploadError) return json({ error: error.message }, 400);
    throw error;
  }

  let id = newShareID();
  for (let attempt = 0; (await env.SHARES.get(`share:${id}`)) !== null; attempt++) {
    if (attempt > 3) return json({ error: "try again" }, 503);
    id = newShareID();
  }
  const stored: StoredShare = { ...parsed, createdAt: new Date().toISOString() };
  await env.SHARES.put(`share:${id}`, JSON.stringify(stored), {
    metadata: { kind: stored.payload.kind, title: stored.preview.title },
  });
  return json({ id, url: `${origin}/r/${id}` }, 201);
}
