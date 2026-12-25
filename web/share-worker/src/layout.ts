// What every page shares: the document around it, the riso look, and how it offers the app (#215).
//
// The look is the app's: black ground, condensed caps in paper over a pink offset ink, measures in
// yellow, small print in mono. Everything a page loads is ours (public/: fonts, images, icons).
// Only the cocktail pages have scripts (search, ml or oz, and the drawing that grows from a list into its page),
// also ours, and every page works without them. Links and images are relative, so the
// pages work on any host that serves the Worker.
import { copy, langs, localized, type Lang } from "./i18n.ts";
import { APP_STORE_URL, SITE, smartAppBanner } from "./seo.ts";

const escapes: Record<string, string> = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };
export const escape = (text: string) => text.replace(/[&<>"']/g, (c) => escapes[c]);

/** A bundled typeface: the plates' own files, so the site and the drawings match. */
const face = (family: string, weight: number, file: string) =>
  [
    ["latin", "U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+2000-206F,U+20AC,U+2122,U+2212,U+2215"],
    ["latin-ext", "U+0100-0130,U+0132-0151,U+0154-02BA,U+02BD-02C5,U+02C7-02CC,U+1E00-1EFF,U+20A0-20AB,U+20AD-20C0"],
  ]
    .map(
      ([subset, range]) =>
        `@font-face { font-family: "${family}"; font-weight: ${weight}; font-display: swap;
  src: url("/fonts/${file}-${subset}.woff2") format("woff2"); unicode-range: ${range}; }`,
    )
    .join("\n");

const styles = `
${face("Big Shoulders", 800, "BigShouldersDisplay-800")}
${face("Plex Mono", 400, "IBMPlexMono-400")}
:root { color-scheme: dark; --black: #000; --stock: #17151c; --paper: #efe7d9; --muted: #a8a298;
  --line: #efe7d92e; --yellow: #ffe800; --pink: #ff48b0; --gutter: 20px;
  --title: "Big Shoulders", "Arial Narrow", "Helvetica Neue", sans-serif;
  --mono: "Plex Mono", ui-monospace, Menlo, Consolas, monospace;
  --body: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
* { box-sizing: border-box; }
/* Pages fade into each other; a drink's drawing moves (cocktails.ts). */
@media (prefers-reduced-motion: no-preference) { @view-transition { navigation: auto; } }
html { -webkit-text-size-adjust: 100%; }
body { margin: 0; background: var(--black); color: var(--paper); font: 17px/1.55 var(--body);
  -webkit-font-smoothing: antialiased; }
img { display: block; max-width: 100%; height: auto; }
a { color: var(--yellow); text-underline-offset: 3px; }
:focus-visible { outline: 3px solid var(--yellow); outline-offset: 3px; border-radius: 4px; }
p, ul, ol { margin: 0 0 12px; }
p { text-wrap: pretty; }
h1, h2, h3 { font-family: var(--title); font-weight: 800; text-transform: uppercase; margin: 0;
  overflow-wrap: break-word; text-wrap: balance; }
h1 { font-size: clamp(52px, 15vw, 88px); line-height: .92; text-shadow: .035em .025em 0 var(--pink); }
h2 { font-size: 30px; line-height: 1; letter-spacing: .005em; }
h3 { font-size: 22px; line-height: 1.1; letter-spacing: .01em; }
.muted { color: var(--muted); }
.mono { font: 14px/1.5 var(--mono); color: var(--muted); }
.wrap { max-width: 1160px; margin: 0 auto; padding: 0 max(var(--gutter), env(safe-area-inset-left)); }

.top { display: flex; align-items: center; justify-content: space-between; min-height: 68px; }
.mark { font: 800 26px/1 var(--title); text-transform: uppercase; letter-spacing: .01em; color: var(--paper);
  text-decoration: none; padding: 9px 0; text-shadow: .045em .035em 0 var(--pink); }
.top a:not(.mark) { font-size: 15px; color: var(--paper); text-decoration: none; padding: 10px 0; }
.top a.pill { border: 1px solid var(--line); border-radius: 999px; padding: 9px 16px; }
a:hover { text-decoration: underline; }
/* Links to the pages of drinks by spirit. */
.shelf { display: flex; flex-wrap: wrap; gap: 10px; margin: 20px 0 0; }
.shelf a { font: 800 21px/1 var(--title); text-transform: uppercase; letter-spacing: .01em; color: var(--paper);
  text-decoration: none; border: 1px solid var(--line); border-radius: 999px; padding: 12px 18px; }
.shelf a:hover { border-color: var(--yellow); }
.shelf [aria-current] { background: var(--paper); color: #000; }
.foot { margin-top: 72px; border-top: 1px solid var(--line); padding: 24px 0 40px; font-size: 15px;
  color: var(--muted); }
.foot nav { display: flex; flex-wrap: wrap; gap: 0 24px; }
.foot nav a { color: var(--paper); text-decoration: none; padding: 9px 0; }
.foot p { margin: 8px 0 0; }

.badge { display: inline-block; }
.badge img { width: 156px; height: 52px; }
.soon { font: 800 26px/1.1 var(--title); letter-spacing: .01em; color: var(--yellow); margin: 0; }
`;

/** The one way pages offer the app. Until it's released (`APP_STORE` in wrangler.jsonc) that's
 * plain text: the App Store address doesn't exist yet. */
export function getTheApp(live: boolean, lang: Lang = "en"): string {
  const { badgeAlt, soon } = copy[lang].layout;
  return live
    ? `<a class="badge" href="${APP_STORE_URL}"><img src="/app-store-badge.svg" width="156" height="52" alt="${escape(badgeAlt)}"></a>`
    : `<p class="soon">${escape(soon)}</p>`;
}

export interface Page {
  /** The page's language; English if not said. */
  lang?: Lang;
  /** The same page in each language it exists in, by path: `hreflang` links and the language
   * switch. A page in one language only has none, and its switch leads to the other's home. */
  alternates?: Partial<Record<Lang, string>>;
  /** No language switch: a share page has one address, and its language follows the reader. */
  noSwitch?: boolean;
  title: string;
  /** The search description. */
  description: string;
  /** The page's address on the canonical site. None for "not found". */
  path?: string;
  /** Link previews, where they differ from the title and description. */
  social?: { type?: string; title?: string; description?: string; image?: { url: string; alt: string } };
  noindex?: boolean;
  /** Offer the app in Safari's Smart App Banner, once it's released. */
  banner?: { appArgument?: string };
  /** JSON-LD blocks. */
  schema?: string;
  /** A script that must run before the first paint. Ours, never with anyone's text in it. */
  script?: string;
  /** Styles only this page needs. */
  styles?: string;
  /** Right side of the header. */
  action?: string;
  body: string;
}

/** A whole page: head (search, previews, icons), header, body and footer. */
export function render(page: Page, live: boolean): string {
  const { social = {} } = page;
  const url = page.path === undefined ? null : `${SITE}${page.path}`;
  const image = social.image;
  const title = escape(social.title ?? page.title);
  const description = escape(social.description ?? page.description);
  const lang = page.lang ?? "en";
  const words = copy[lang].layout;
  const alternates = page.alternates ?? {};
  const hreflang =
    alternates.en && alternates.fr
      ? [...langs.map((l) => `<link rel="alternate" hreflang="${l}" href="${SITE}${alternates[l]}">`),
          `<link rel="alternate" hreflang="x-default" href="${SITE}${alternates.en}">`].join("\n")
      : null;
  const other = langs.find((l) => l !== lang)!;
  const switchTo = page.noSwitch
    ? ""
    : `<a href="${alternates[other] ?? localized("/", other)}" hreflang="${other}" lang="${other}">${copy[other].name}</a>`;
  const nav = words.footer;
  const head = [
    `<title>${escape(page.title)}</title>`,
    `<meta name="description" content="${escape(page.description)}">`,
    page.noindex && `<meta name="robots" content="noindex">`,
    url && `<link rel="canonical" href="${url}">`,
    hreflang,
    page.banner && live && smartAppBanner(page.banner.appArgument),
    `<link rel="icon" href="/favicon.ico" sizes="16x16 32x32 48x48">`,
    `<link rel="icon" href="/favicon.png" type="image/png" sizes="192x192">`,
    `<link rel="apple-touch-icon" href="/apple-touch-icon.png">`,
    `<link rel="preload" href="/fonts/BigShouldersDisplay-800-latin.woff2" as="font" type="font/woff2" crossorigin>`,
    `<meta name="theme-color" content="#000000">`,
    url && `<meta property="og:site_name" content="Last Word">${lang === "en" ? "" : `\n<meta property="og:locale" content="${copy[lang].locale.replace("-", "_")}">`}
<meta property="og:type" content="${social.type ?? "website"}">
<meta property="og:url" content="${url}">
<meta property="og:title" content="${title}">
<meta property="og:description" content="${description}">
<meta name="twitter:card" content="${image ? "summary_large_image" : "summary"}">
<meta name="twitter:title" content="${title}">
<meta name="twitter:description" content="${description}">`,
    image && `<meta property="og:image" content="${image.url}">
<meta property="og:image:type" content="image/jpeg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="${escape(image.alt)}">
<meta name="twitter:image" content="${image.url}">`,
    page.schema,
    page.script && `<script>${page.script}</script>`,
    `<style>${styles}${page.styles ?? ""}</style>`,
  ].filter(Boolean);
  return `<!doctype html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
${head.join("\n")}
</head>
<body>
<header class="wrap top"><a class="mark" href="${localized("/", lang)}">Last Word</a>${page.action ?? ""}</header>
${page.body}
<footer class="wrap"><div class="foot">
<nav aria-label="${escape(words.footerLabel)}"><a href="${localized("/cocktails", lang)}">${nav.cocktails}</a><a href="${localized("/", lang)}">${nav.about}</a><a href="${localized("/support", lang)}">${nav.support}</a><a href="${localized("/privacy", lang)}">${nav.privacy}</a><a href="${localized("/terms", lang)}">${nav.terms}</a>${switchTo}</nav>
<p>${escape(words.responsibly)}</p>
</div></footer>
</body>
</html>`;
}
