import { jsonLD, recipeSchema, SITE, smartAppBanner } from "./seo.ts";
import type { StoredShare } from "./shares.ts";

const escapes: Record<string, string> = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };
export const escape = (text: string) => text.replace(/[&<>"']/g, (c) => escapes[c]);

const styles = `
:root { color-scheme: dark; --ink: #0A0806; --text: #F5EFE6; --muted: #F5EFE699; --line: #F5EFE61F;
  --tungsten: #FFB46B; --ember: #FF7A1A; }
* { box-sizing: border-box; }
body { margin: 0; background: var(--ink); color: var(--text);
  font: 17px/1.5 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
main { max-width: 640px; margin: 0 auto; padding: 24px 16px 64px; }
.card { width: 100%; aspect-ratio: 1200 / 630; object-fit: cover; border-radius: 20px; display: block;
  background: #1A0B00; }
.eyebrow { color: var(--tungsten); font-size: 13px; letter-spacing: .08em; text-transform: uppercase;
  margin: 28px 0 4px; }
h1 { font: 600 40px/1.1 ui-serif, "New York", Georgia, serif; margin: 0 0 12px; }
.description { color: var(--muted); margin: 0 0 8px; }
h2 { font-size: 13px; letter-spacing: .08em; text-transform: uppercase; color: var(--muted);
  margin: 32px 0 8px; font-weight: 600; }
ul, ol { margin: 0; padding: 0; list-style: none; }
li { padding: 10px 0; border-bottom: 1px solid var(--line); }
li:last-child { border-bottom: 0; }
ol { counter-reset: step; }
ol li { counter-increment: step; display: grid; grid-template-columns: 36px 1fr; }
ol li::before { content: counter(step); color: var(--tungsten);
  font: 600 22px/1.2 ui-serif, "New York", Georgia, serif; }
.open { display: block; text-align: center; margin: 32px 0 8px; padding: 16px; border-radius: 999px;
  background: var(--tungsten); color: var(--ink); font-weight: 600; text-decoration: none; }
.fine { color: var(--muted); font-size: 13px; text-align: center; margin: 0; }
footer { margin-top: 48px; color: var(--muted); font-size: 13px; text-align: center; }
`;

/** A meta description: at most `max` characters, cut at a word. */
export function clip(text: string, max = 160): string {
  const clean = text.replace(/\s+/g, " ").trim();
  if (clean.length <= max) return clean;
  const cut = clean.slice(0, max - 1);
  const space = cut.lastIndexOf(" ");
  return `${(space > max / 2 ? cut.slice(0, space) : cut).replace(/[,;:.\s]+$/, "")}…`;
}

/** The page behind a share link: Open Graph tags for link previews, search tags (canonical URL,
 * schema.org/Recipe, #186), Safari's Smart App Banner, and the recipe (or book) as readable text
 * for anyone without the app. URLs name the canonical site, whichever host served the page. */
export function sharePage(share: StoredShare, id: string, appScheme: string): string {
  const { preview } = share;
  const url = `${SITE}/r/${id}`;
  const card = share.hasCard ? `${SITE}/r/${id}/card.jpg` : null;
  const ogDescription = preview.description || preview.subtitle;
  const isRecipe = share.payload.kind === "recipe";
  const ingredients = preview.sections.find((s) => s.heading === "Ingredients")?.lines ?? [];
  const metaDescription = clip(
    isRecipe && ingredients.length > 0
      ? `${preview.description ? `${preview.description} ` : ""}How to make it: ${ingredients.join(", ")}.`
      : ogDescription,
  );
  const pageTitle = isRecipe ? `${preview.title} · Cocktail recipe · Last Word` : `${preview.title} · Last Word`;
  const schema = recipeSchema(share, url, card);
  const sharedBy = typeof share.payload.sharedBy === "string" ? share.payload.sharedBy.trim() : "";
  const sections = preview.sections
    .filter((s) => s.lines.length > 0)
    .map((s) => {
      const tag = s.numbered ? "ol" : "ul";
      const items = s.lines.map((line) => `<li>${escape(line)}</li>`).join("");
      return `<h2>${escape(s.heading)}</h2><${tag}>${items}</${tag}>`;
    })
    .join("\n");
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>${escape(pageTitle)}</title>
<meta name="description" content="${escape(metaDescription)}">
<link rel="canonical" href="${url}">
${smartAppBanner(url)}
<meta name="theme-color" content="#0A0806">
<meta property="og:site_name" content="Last Word">
<meta property="og:type" content="article">
<meta property="og:url" content="${url}">
<meta property="og:title" content="${escape(preview.title)}">
<meta property="og:description" content="${escape(ogDescription)}">
${card ? `<meta property="og:image" content="${card}">
<meta property="og:image:type" content="image/jpeg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="${escape(preview.title)}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:image" content="${card}">` : `<meta name="twitter:card" content="summary">`}
<meta name="twitter:title" content="${escape(preview.title)}">
<meta name="twitter:description" content="${escape(ogDescription)}">
${schema ? jsonLD(schema) : ""}
<style>${styles}</style>
</head>
<body>
<main>
${card ? `<img class="card" src="${card}" alt="" width="1200" height="630">` : ""}
<p class="eyebrow">${escape(preview.subtitle)}</p>
<h1>${escape(preview.title)}</h1>
${preview.description ? `<p class="description">${escape(preview.description)}</p>` : ""}
${sections}
<a class="open" href="${escape(appScheme)}://r/${id}">Open in Last Word</a>
<p class="fine">Add it to your recipes in the app.</p>
<footer>${sharedBy ? `Shared by ${escape(sharedBy)} from Last Word` : "Shared from Last Word"}</footer>
</main>
</body>
</html>`;
}

export function messagePage(title: string, message: string, status: number): Response {
  const html = `<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>${escape(title)} · Last Word</title>
<meta name="robots" content="noindex">
<style>${styles}</style></head><body><main><p class="eyebrow">Last Word</p><h1>${escape(title)}</h1>
<p class="description">${escape(message)}</p></main></body></html>`;
  return new Response(html, { status, headers: { "content-type": "text/html; charset=utf-8" } });
}
