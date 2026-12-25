# Share service

Short links for shared recipes and recipe books (#54). A Cloudflare Worker with one KV namespace.
It has no accounts, and a share never changes once it's stored.

Live: https://lastwordbar.app (`www.` redirects to it). The old host,
https://bartenders-deal-share.delaho-h.workers.dev, keeps answering for links sent before the move (#195).

| Route | What |
|---|---|
| `POST /api/shares` | The app uploads `{ payload, preview }` and gets back `201 { id, url }`. Each IP is limited to 20 uploads a minute. |
| `GET /api/shares/<id>` | The stored `SharePayload` (RecipeKit's share format). The app imports this. |
| `GET /r/<id>` | The link people tap. It opens the app through universal links. Otherwise it shows the recipe, or the favorites with each recipe, laid out like the app (`src/page.ts`), with Open Graph tags (the link preview in WhatsApp, Slack, iMessage…). |
| `GET /r/<id>/card-<version>.png`, `drink-…`, `drinks-…` | A share's pictures: its 1200×630 link preview, and the drink or a book's drinks for its page, on a clear ground. `card.jpg`, which the app used to upload, redirects. |
| `GET /drinks/<version>/<name>.png` | The built-in cocktails' pictures: `<slug>` (800 px), `<slug>-small` (240 px), `<slug>-card` (link preview), `_<list>-card`. |
| `GET /.well-known/apple-app-site-association` | Universal links for `/r/*` (`APP_ID` in `wrangler.jsonc`). |
| `GET /robots.txt`, `/sitemap.xml` | For search engines (`src/seo.ts`, #186): the sitemap lists the site's own pages, never share links; `/api/` is disallowed. |
| `GET /` | The landing page (`src/landing.ts`, #215): the app in the order of its user journeys, with the App Store screenshots. Its copy follows `docs/store/app-store.md`. |
| `GET /cocktails`, `/cocktails/<spirit>`, `/cocktails/<drink>` | The built-in cocktails (`src/cocktails.ts`, #216): a list of all with a search, a page per spirit, a page per drink. Other names redirect (`/cocktails/aperol-spritz` → `spritz`). |
| `GET /privacy`, `/support`, `/terms` | Privacy policy, support and terms (`src/legal.ts`, #183). The App Store listing and the app's About link here. The support address is `SUPPORT_EMAIL` there (`support@lastwordbar.app`). |
| `GET /fr/`, `/fr/cocktails…`, `/fr/privacy`, `/fr/support`, `/fr/terms` | The same pages in French (#247), at the English path after `/fr`. See "In French" below. |
| Anything in `public/` | Images, fonts and icons, served by Cloudflare before the Worker runs (`assets` in `wrangler.jsonc`, cache headers in `public/_headers`). |

- Every page is static HTML from `src/layout.ts`: the app's riso look, no trackers, and
  nothing loaded from anyone else (the privacy policy says so, and a test checks it).
- Search and previews (`src/seo.ts`, #186): every page's canonical and Open Graph URLs name
  `https://lastwordbar.app` whichever host served it, so the old host never competes in search.
  Share pages are `noindex` (a robots meta tag and an `X-Robots-Tag` header): they're the sender's
  link and can show their name. Don't block them in `robots.txt`, chat apps obey it and would lose
  the link preview. They keep `schema.org/Recipe` JSON-LD (recipes, not books) for recipe managers.
- `payload` is checked only at the envelope level here. The app validates every field when it imports a share.
- `preview` holds the page's display text, formatted by the app (amounts, units), so the Worker never re-implements recipe formatting.
  A book's `preview.recipes` has each drink in full; shares from apps before #215 don't, and their
  page lists the names. The page finds each ingredient's amount by its name in `payload`, and shows
  the line as written when it can't.

## The App Store link
One setting decides how every page offers the app: `APP_STORE` in `wrangler.jsonc`.
- `"pending"` (now): "Coming soon to the App Store", as plain text. Nothing points at the App Store,
  because `apps.apple.com/app/id6845817268` doesn't exist until the release.
- `"live"`: Apple's badge linking to the app (landing and share pages), Safari's Smart App Banner (landing,
  support and share pages; a share link is its `app-argument`), and `installUrl` in the landing page's JSON-LD.

**On release day**, once the App Store address opens: set `"APP_STORE": "live"`, `npm run deploy`,
commit. Pages are cached for up to an hour.

## Images and icons
`scripts/site-assets` (repo root) makes everything in `public/`; commit what it writes.
- Screenshots come from the App Store set: run `scripts/store-shots` first (it boots a simulator).
  `scripts/site-assets --no-screens` skips them.
- The drinks are the app's own riso plates (`Packages/CocktailPlates`, `plate-art`).
- The touch icon is the app icon (`App/AppIcon.icon`). The favicon is a Negroni: a rocks glass fills
  a tab's few pixels better than the icon's coupe (Hugo, #215). Rerun the script when the app icon changes.

## Cocktail pages
The Worker renders them per request from `src/cocktails.json`, the app's own export of its built-in
recipes: measures, taste and similar drinks are worded by the app, never here. Users' recipes and
shares are never in it.
- **After changing a built-in recipe** (or how the app formats one), run `scripts/site-cocktails` at the
  repo root and commit `cocktails.json`. `scripts/check` fails until you do (`SiteCocktailsTests`).
- **Search** on `/cocktails` runs in the browser (`public/search.js`, data from `/cocktails/search.json`).
  It's a port of the app's: names, other names, ingredients, and taste ("like a Negroni, but lighter").
  `test/search-cases.json` has the app's own answers and `npm test` compares them, so when the app's
  search changes, `scripts/site-cocktails` and then the test show what to port. The Worker answers
  `/cocktails?q=…` with the same code, for links and for browsers without scripts.
- **Transitions**: tapping a drink grows its drawing and name into the page's (cross-page View Transitions,
  `morph` in `src/cocktails.ts`). Off with reduced motion; browsers without them just open the page.
- Spirit pages have a hand-written intro (`spiritPages` in `src/catalog.ts`). Add one only when there
  are enough drinks and something to say.

## In French
- The copy is in `src/copy/en.ts` and `src/copy/fr.ts`, key for key in the same order (a test checks
  they match), so the two diff side by side. French follows `docs/l10n/fr-style.md` (a test checks
  the typography). Policy and terms dates come from `POLICY_DAY` in `src/legal.ts`.
- Every French page has a canonical URL, `hreflang` links to both languages (and `x-default`, the
  English one), and a language switch in the footer. The sitemap lists both, each with its pair.
- Cocktail pages: `scripts/site-cocktails` exports a `fr` block for each recipe translated at its
  current revision (`recipes.fr.json`): summary, steps with their measures, ingredient lines in cl,
  method, glass, ice and taste words, as the app shows them in French. Only those drinks have a
  French page; `/fr/cocktails/<other>` sends you to the English one (302) until its translation lands
  and the export is rerun. A French spirit page waits for `frenchSpiritMinimum` translated drinks.
  `/fr/cocktails` lists the translated drinks and links to the rest; the search stays English.
- Share links have one address, so a built-in drink (the payload names it by recipe ID) is shown in
  the reader's language (`Accept-Language`, with `Vary`), from `cocktails.json`: French when it's
  translated, English otherwise, whatever language the sender's app was in. A book is French only
  when every drink in it is. A user's own recipe stays as the sender's app wrote it.

## Pictures of drinks
The Worker draws them on request (`src/drawings.ts`) from the recipe, with the app's own renderer
compiled to WebAssembly ([`web/plate`](../plate/README.md)). Nothing is stored in KV or shipped as files.
- Each is drawn once per Cloudflare data center, then served from its cache. The address holds the
  drawings' version, so a changed drawing gets a new address and nothing has to be cleared. Older
  addresses redirect.
- `src/worker.ts` is what Cloudflare runs: it loads the two modules and draws a few drinks while it
  starts, so the first real one is quick. Measured on Cloudflare (December
  2026): about 8 ms of processor time for a small picture, 22 to 24 for a large one or a link preview
  (more just after a start), 0 to 1 from the cache. The free plan allows 10 per request and forgives
  going over now and then.
- Every picture is a request to the Worker, cached or not (the free plan has 100,000 a day). Browsers
  keep the cocktails' for a year, and a share's for a day, so a removed share's picture goes too.
- A share holding a recipe the renderer doesn't know gets the site's own preview (`landing.jpg`).
- Shares made before this still have an uploaded picture in KV (`card:<id>`) that nothing reads.

### Google Search Console (once, after the first deploy; needs Hugo's Google account)
1. https://search.google.com/search-console › Add property › **Domain** › `lastwordbar.app`.
2. Copy the `google-site-verification=…` TXT record it shows. Cloudflare › lastwordbar.app › DNS › Add
   record: type TXT, name `@`, that content. Back in Search Console, Verify.
3. Sitemaps › Add: `https://lastwordbar.app/sitemap.xml`. It should say *Success* within a day.
4. URL Inspection › `https://lastwordbar.app/cocktails/negroni` › Test live URL: it should find a valid
   *Recipe* and *Breadcrumbs*. Then Request indexing, also for `/cocktails`.

## Develop
Node 24+ (the tests run TypeScript directly).

```sh
npm install
npm test          # node --test, Worker logic against an in-memory KV
npm run dev       # local Worker on :8787, with its own empty KV
npm run seed      # real shares from the app on the local Worker, and their addresses
npm run deploy    # wrangler deploy (needs `wrangler login`)
```

## Moderation
To remove a share someone reported:
```sh
npx wrangler kv key delete --remote --binding SHARES share:<id>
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
