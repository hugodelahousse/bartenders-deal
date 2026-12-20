# Share service

Short links for shared recipes and recipe books (#54). A Cloudflare Worker with one KV namespace.
It has no accounts, and a share never changes once it's stored.

Live: https://lastwordbar.app (`www.` redirects to it). The old host,
https://bartenders-deal-share.delaho-h.workers.dev, keeps answering for links sent before the move (#195).

| Route | What |
|---|---|
| `POST /api/shares` | The app uploads `{ payload, preview, card? }` and gets back `201 { id, url }`. Each IP is limited to 20 uploads a minute. |
| `GET /api/shares/<id>` | The stored `SharePayload` (RecipeKit's share format). The app imports this. |
| `GET /r/<id>` | The link people tap. It opens the app through universal links. Otherwise it shows a web page with Open Graph tags (the link preview in WhatsApp, Slack, iMessage…) and the recipe as text. |
| `GET /r/<id>/card.jpg` | The 1200×630 preview image. The app renders it and uploads it with the share. |
| `GET /.well-known/apple-app-site-association` | Universal links for `/r/*` (`APP_ID` in `wrangler.jsonc`). |
| `GET /robots.txt`, `/sitemap.xml` | For search engines (`src/seo.ts`, #186): the sitemap lists the site's own pages, never share links; `/api/` is disallowed. |
| `GET /`, `/privacy`, `/support`, `/terms` | The landing page, privacy policy, support and terms (`src/legal.ts`, #183). Static, no scripts or trackers, relative links. The App Store listing and the app's About link here. The support address is `SUPPORT_EMAIL` there (`support@lastwordbar.app`). |

- Search and previews (`src/seo.ts`, #186): every page's canonical and Open Graph URLs name
  `https://lastwordbar.app` whichever host served it, so the old host never competes in search.
  Share pages carry `schema.org/Recipe` JSON-LD (recipes, not books), and the share, landing and
  support pages Safari's Smart App Banner (`apple-itunes-app`, `APP_STORE_ID`; on share pages the
  share link is the `app-argument`). A missing share's page is `noindex`.
- `payload` is checked only at the envelope level here. The app validates every field when it imports a share.
- `preview` holds the page's display text, formatted by the app (amounts, units), so the Worker never re-implements recipe formatting.

## Develop
Node 24+ (the tests run TypeScript directly).

```sh
npm install
npm test          # node --test, Worker logic against an in-memory KV
npm run dev       # local Worker on :8787
npm run deploy    # wrangler deploy (needs `wrangler login`)
```

## Moderation
To remove a share someone reported:
```sh
npx wrangler kv key delete --remote --binding SHARES share:<id>
npx wrangler kv key delete --remote --binding SHARES card:<id>
```

## Domain: lastwordbar.app
The Worker answers on three hosts (`wrangler.jsonc`):
- `lastwordbar.app`: everything (share links, API, AASA, pages). The app's `ShareLinks.baseURL`.
- `www.lastwordbar.app`: a 301 to the same path on the apex (`index.ts`).
- `bartenders-deal-share.delaho-h.workers.dev`: the old host, kept (`workers_dev: true`) so links
  already sent work. The app still accepts them (`ShareLinks.legacyHosts`) and keeps
  `applinks:` for both hosts in `project.yml`. Don't turn it off.

### Go-live checklist (once, after the domain is bought)
1. **Zone**: the domain is bought on Cloudflare Registrar, so the `lastwordbar.app` zone is
   already in the account. Check it's *Active* (Dashboard › Websites).
2. **Deploy**: `cd web/share-worker && npm run deploy`. Wrangler attaches both custom domains and
   Cloudflare creates their DNS records and certificates (a minute or two). If deploy says a DNS
   record already exists for the host, delete that record in the zone's DNS and deploy again.
3. **Email Routing** (Dashboard › lastwordbar.app › Email › Email Routing):
   - Enable it; accept the MX and SPF (TXT) records it offers to add.
   - Destination addresses › add the personal inbox the mail goes to, click the link Cloudflare
     emails there to verify it.
   - Routing rules › Custom address: `support@lastwordbar.app` → Send to that inbox.
4. **Verify**:
   ```sh
   curl -sI https://lastwordbar.app/privacy | head -1                        # 200
   curl -sI https://www.lastwordbar.app/terms | grep -i '^location'          # https://lastwordbar.app/terms
   curl -s https://lastwordbar.app/.well-known/apple-app-site-association    # JSON, no redirect
   curl -s https://bartenders-deal-share.delaho-h.workers.dev/support | head -3   # old host still up
   ```
   Send a mail to `support@lastwordbar.app` and check it arrives. Then share a recipe from a
   TestFlight build with this change: the link is `https://lastwordbar.app/r/<id>` and tapping it
   in Messages opens the app (Apple's CDN can take up to a day to pick up the new AASA host).
