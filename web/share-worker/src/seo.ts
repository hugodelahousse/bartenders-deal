// What search engines, link previews and Safari read in the pages' <head> (#186): canonical URLs
// on the app's domain, the Smart App Banner, schema.org JSON-LD, robots.txt and sitemap.xml.
//
// Canonical URLs always name SITE, whichever host served the page, so the old workers.dev host
// (kept for links sent before #195) never competes with lastwordbar.app in search results.
import { cocktailPaths, drinkPath, frenchCocktailPaths, picture, spiritPagesOf, type Cocktail } from "./catalog.ts";
import { copy, localized, type Lang } from "./i18n.ts";
import type { StoredShare } from "./shares.ts";

/** The site's one canonical origin (`ShareLinks.baseURL` in the app). */
export const SITE = "https://lastwordbar.app";

/** Last Word's App Store id. Its page doesn't exist until the app is released, so everything that
 * points there (the badge in layout.ts, the Smart App Banner, the JSON-LD's `installUrl`) waits for
 * `APP_STORE` in wrangler.jsonc to say "live". */
export const APP_STORE_ID = "6845817268";
export const APP_STORE_URL = `https://apps.apple.com/app/id${APP_STORE_ID}`;

/** Safari's Smart App Banner. `appArgument` is the URL the app gets if it's installed and opened
 * from the banner (a share link, which the app already handles). */
export function smartAppBanner(appArgument?: string): string {
  const argument = appArgument ? `, app-argument=${appArgument}` : "";
  return `<meta name="apple-itunes-app" content="app-id=${APP_STORE_ID}${argument}">`;
}

/** A `<script type="application/ld+json">` block. `<` is escaped so no text in it can close the
 * script element (a recipe named "</script>…" stays data). */
export function jsonLD(data: unknown): string {
  const json = JSON.stringify(data).replace(/</g, "\\u003c");
  return `<script type="application/ld+json">${json}</script>`;
}

/** schema.org/Recipe for a shared recipe, from the text the app formatted for the page. Books
 * (several recipes) get none: they're a list of names, not a recipe. */
export function recipeSchema(share: StoredShare, url: string, image: string): object | null {
  if (share.payload.kind !== "recipe") return null;
  const { preview } = share;
  // Ingredients and garnish are lists, the method is numbered, in whichever language the app wrote.
  const lines = (numbered: boolean) => preview.sections.filter((s) => (s.numbered === true) === numbered).flatMap((s) => s.lines);
  const sharedBy = typeof share.payload.sharedBy === "string" ? share.payload.sharedBy.trim() : "";
  const schema: Record<string, unknown> = {
    "@context": "https://schema.org",
    "@type": "Recipe",
    name: preview.title,
    url,
    recipeCategory: "Cocktail",
    keywords: "cocktail, drink recipe",
    recipeYield: "1 drink",
    recipeIngredient: lines(false),
    recipeInstructions: lines(true).map((text) => ({ "@type": "HowToStep", text })),
    datePublished: share.createdAt.slice(0, 10),
    publisher: { "@type": "Organization", name: "Last Word", url: SITE },
  };
  if (preview.description) schema.description = preview.description;
  schema.image = [image];
  if (sharedBy) schema.author = { "@type": "Person", name: sharedBy };
  return schema;
}

const publisher = { "@type": "Organization", name: "Last Word", url: SITE };

/** schema.org/Recipe for a built-in cocktail (#216), as its page in `lang` shows it (`shown`). */
export function cocktailSchema(cocktail: Cocktail, lang: Lang = "en"): object {
  const { name, aliases, summary, ingredients, garnish, steps, minutes, iba } = cocktail;
  const line = ({ amount, oz, name }: Cocktail["ingredients"][number]) =>
    [amount, oz && `(${oz})`, name].filter(Boolean).join(" ");
  return {
    "@context": "https://schema.org",
    "@type": "Recipe",
    name,
    ...(aliases ? { alternateName: aliases } : {}),
    url: `${SITE}${localized(`/cocktails/${cocktail.slug}`, lang)}`,
    ...(lang === "en" ? {} : { inLanguage: lang }),
    description: summary,
    image: [SITE + picture(cocktail.slug, "page"), SITE + picture(cocktail.slug, "preview")],
    author: publisher,
    publisher,
    recipeCategory: "Cocktail",
    keywords: [name, ...(aliases ?? []), ...spiritPagesOf(cocktail, lang).map((s) => s.title), ...cocktail.words].join(", "),
    recipeYield: copy[lang].cocktails.yield,
    prepTime: `PT${minutes}M`,
    totalTime: `PT${minutes}M`,
    recipeIngredient: [...ingredients, ...garnish].map(line),
    recipeInstructions: steps.map((text, i) => ({ "@type": "HowToStep", position: i + 1, text })),
    ...(iba ? { isBasedOn: iba } : {}),
  };
}

/** The trail above a page's title, for search results. */
export const breadcrumbSchema = (crumbs: { name: string; path: string }[]) => ({
  "@context": "https://schema.org",
  "@type": "BreadcrumbList",
  itemListElement: crumbs.map(({ name, path }, i) => ({
    "@type": "ListItem",
    position: i + 1,
    name,
    item: `${SITE}${path}`,
  })),
});

/** A page that lists drinks. */
export const collectionSchema = (name: string, description: string, path: string, drinks: Cocktail[], lang: Lang = "en") => ({
  "@context": "https://schema.org",
  "@type": "CollectionPage",
  name,
  description,
  url: `${SITE}${path}`,
  mainEntity: {
    "@type": "ItemList",
    numberOfItems: drinks.length,
    itemListElement: drinks.map(({ name }, i) => ({
      "@type": "ListItem",
      position: i + 1,
      name,
      url: `${SITE}${drinkPath(drinks[i], lang)}`,
    })),
  },
});

/** The landing page's schema.org/MobileApplication. No price: it isn't set yet (epic #188). */
export const appSchema = (live: boolean, lang: Lang = "en") => ({
  "@context": "https://schema.org",
  "@type": "MobileApplication",
  name: "Last Word",
  alternateName: "Last Word: Cocktail Recipes",
  description: copy[lang].landing.schemaDescription,
  ...(lang === "en" ? {} : { inLanguage: lang }),
  url: lang === "en" ? SITE : `${SITE}${localized("/", lang)}`,
  operatingSystem: "iOS",
  applicationCategory: "Food & Drink",
  image: `${SITE}/landing.jpg`,
  ...(live ? { installUrl: APP_STORE_URL } : {}),
});

/** Paths in the sitemap: the site's own pages, English first. Share links stay out (they're the
 * sender's). */
export const sitemapPaths = ["/", ...cocktailPaths, "/support", "/privacy", "/terms"];

/** The French pages, in the same order: each mirrors the English path after "/fr". */
export const frenchSitemapPaths = ["/fr/", ...frenchCocktailPaths, "/fr/support", "/fr/privacy", "/fr/terms"];

export const robotsTxt = `User-agent: *
Disallow: /api/
Allow: /

Sitemap: ${SITE}/sitemap.xml
`;

/** Every page, each with its other language's address when it has one (`hreflang`, both ways). */
export function sitemapXml(): string {
  const french = new Set(frenchSitemapPaths);
  const pair = (en: string) => (french.has(localized(en, "fr")) ? localized(en, "fr") : null);
  const alternates = (en: string, fr: string) =>
    [`<xhtml:link rel="alternate" hreflang="en" href="${SITE}${en}"/>`,
      `<xhtml:link rel="alternate" hreflang="fr" href="${SITE}${fr}"/>`,
      `<xhtml:link rel="alternate" hreflang="x-default" href="${SITE}${en}"/>`].join("");
  const url = (path: string, en: string, fr: string | null) =>
    `<url><loc>${SITE}${path}</loc>${fr ? alternates(en, fr) : ""}</url>`;
  const urls = [
    ...sitemapPaths.map((en) => url(en, en, pair(en))),
    ...frenchSitemapPaths.map((fr) => url(fr, fr === "/fr/" ? "/" : fr.slice(3), fr)),
  ].join("\n");
  return `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">
${urls}
</urlset>
`;
}
