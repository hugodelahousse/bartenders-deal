// Last Word share service: short links for shared recipes and recipe books.
//
//   POST /api/shares             upload { payload, preview, card? } → 201 { id, url }
//   GET  /api/shares/<id>        the stored SharePayload (what the app imports)
//   GET  /r/<id>                 web page with Open Graph tags (link previews) + readable recipe
//   GET  /r/<id>/card.jpg        the preview image the app rendered
//   GET  /.well-known/apple-app-site-association   universal links for /r/*
//   GET  /, /privacy, /support, /terms               the service's own pages (legal.ts)
//   GET  /robots.txt, /sitemap.xml                   for search engines (seo.ts)
//
// Served at https://lastwordbar.app (www.lastwordbar.app redirects there) and the old workers.dev
// host, which keeps answering for links sent before the move.
//
// Shares are immutable. No accounts: anyone with a link can read it, like a photo link.
import { legalPage, legalPaths } from "./legal.ts";
import { messagePage, sharePage } from "./page.ts";
import { robotsTxt, sitemapXml } from "./seo.ts";
import { isShareID, newShareID, parseUpload, UploadError, type StoredShare } from "./shares.ts";

export interface Env {
  SHARES: KVNamespace;
  SHARE_LIMITER?: RateLimit;
  /** `<team id>.<bundle id>`, for the AASA file. */
  APP_ID: string;
  /** Custom URL scheme, used by the page's "Open in Last Word" button. */
  APP_SCHEME: string;
}

const json = (body: unknown, status = 200, headers: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", ...headers },
  });

const immutable = { "cache-control": "public, max-age=31536000, immutable" };

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (url.hostname.startsWith("www.")) {
      url.hostname = url.hostname.slice(4);
      return Response.redirect(url.toString(), 301);
    }
    const path = url.pathname;
    const method = request.method;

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

    match = path.match(/^\/r\/([^/]+)\/card\.jpg$/);
    if (match && (method === "GET" || method === "HEAD")) {
      if (!isShareID(match[1])) return new Response("Not found", { status: 404 });
      const card = await env.SHARES.get(`card:${match[1]}`, "arrayBuffer");
      if (!card) return new Response("Not found", { status: 404 });
      return new Response(method === "HEAD" ? null : card, {
        headers: { "content-type": "image/jpeg", "content-length": String(card.byteLength), ...immutable },
      });
    }

    match = path.match(/^\/r\/([^/]+)\/?$/);
    if (match && (method === "GET" || method === "HEAD")) {
      const share = await load(env, match[1]);
      if (!share) {
        return messagePage("Link not found", "This share link doesn't exist or was removed.", 404);
      }
      return new Response(sharePage(share, match[1], env.APP_SCHEME), {
        headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=3600" },
      });
    }

    if ((path === "/robots.txt" || path === "/sitemap.xml") && (method === "GET" || method === "HEAD")) {
      const [body, type] = path === "/robots.txt" ? [robotsTxt, "text/plain"] : [sitemapXml(), "application/xml"];
      return new Response(method === "HEAD" ? null : body, {
        headers: { "content-type": `${type}; charset=utf-8`, "cache-control": "public, max-age=86400" },
      });
    }

    const page = legalPaths[path.length > 1 ? path.replace(/\/$/, "") : path];
    if (page && (method === "GET" || method === "HEAD")) {
      return new Response(method === "HEAD" ? null : legalPage(page), {
        headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=3600" },
      });
    }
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
  if (parsed.card) await env.SHARES.put(`card:${id}`, parsed.card);
  const stored: StoredShare = { ...parsed.share, hasCard: parsed.card !== undefined, createdAt: new Date().toISOString() };
  await env.SHARES.put(`share:${id}`, JSON.stringify(stored), {
    metadata: { kind: stored.payload.kind, title: stored.preview.title },
  });
  return json({ id, url: `${origin}/r/${id}` }, 201);
}
