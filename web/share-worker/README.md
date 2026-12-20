# Share service

Short links for shared recipes and recipe books (#54). A Cloudflare Worker with one KV namespace.
It has no accounts, and a share never changes once it's stored.

Live: https://bartenders-deal-share.delaho-h.workers.dev (a workers.dev subdomain until we pick a domain)

| Route | What |
|---|---|
| `POST /api/shares` | The app uploads `{ payload, preview, card? }` and gets back `201 { id, url }`. Each IP is limited to 20 uploads a minute. |
| `GET /api/shares/<id>` | The stored `SharePayload` (RecipeKit's share format). The app imports this. |
| `GET /r/<id>` | The link people tap. It opens the app through universal links. Otherwise it shows a web page with Open Graph tags (the link preview in WhatsApp, Slack, iMessage…) and the recipe as text. |
| `GET /r/<id>/card.jpg` | The 1200×630 preview image. The app renders it and uploads it with the share. |
| `GET /.well-known/apple-app-site-association` | Universal links for `/r/*` (`APP_ID` in `wrangler.jsonc`). |
| `GET /`, `/privacy`, `/support`, `/terms` | The landing page, privacy policy, support and terms (`src/legal.ts`, #183). Static, no scripts or trackers, relative links. The App Store listing and the app's About link here. The support address is `SUPPORT_EMAIL` there (a placeholder until it's decided). |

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

## Moving to a real domain
1. Add the domain as a custom domain on the Worker.
2. Change `ShareService.baseURL` and the associated-domains entitlement (`project.yml`) in the app.

Old workers.dev links keep working as long as `workers_dev` stays `true`.
