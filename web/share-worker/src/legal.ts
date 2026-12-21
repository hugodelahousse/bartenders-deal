// The service's own pages (#183): a landing page, the privacy policy, support and terms. The App
// Store listing links to /privacy and /support, and so does the app's About screen.
//
// Static HTML in the Riso look of the app (paper on black, Riso Yellow, a Fluorescent Pink offset
// under titles), no scripts, no web fonts, no trackers. Links are relative, so the pages work on
// whichever domain serves the Worker; only the <head>'s canonical and Open Graph URLs name the
// canonical site (seo.ts, #186). The landing page's one <script> is JSON-LD: data, not code.
import { escape } from "./page.ts";
import { appSchema, jsonLD, SITE, smartAppBanner } from "./seo.ts";

/** The support address (Cloudflare Email Routing forwards it, README). Every page reads it from here. */
export const SUPPORT_EMAIL = "support@lastwordbar.app";

/** Who runs the app and the service: the policy's "we". */
export const DEVELOPER = "Hugo Delahousse";

/** When the policy and terms last changed. Bump it with any change to their text. */
export const POLICY_DATE = "December 20, 2026";

export type LegalPage = "home" | "privacy" | "support" | "terms";

export const legalPaths: Record<string, LegalPage> = {
  "/": "home",
  "/privacy": "privacy",
  "/support": "support",
  "/terms": "terms",
};

const riso = `
:root { color-scheme: dark; --black: #000; --stock: #0E0D12; --paper: #EFE7D9; --muted: #EFE7D99E;
  --line: #EFE7D924; --yellow: #FFE800; --pink: #FF48B0; }
* { box-sizing: border-box; }
html { -webkit-text-size-adjust: 100%; }
body { margin: 0; background: var(--black); color: var(--paper);
  font: 17px/1.55 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
main { max-width: 680px; margin: 0 auto; padding: 32px 16px 64px; }
a { color: var(--yellow); text-underline-offset: 3px; }
.eyebrow, nav, footer, .date { font: 13px/1.4 ui-monospace, "SF Mono", Menlo, Consolas, monospace;
  letter-spacing: .06em; text-transform: uppercase; }
.eyebrow { color: var(--yellow); margin: 0 0 8px; }
nav { display: flex; flex-wrap: wrap; gap: 8px 20px; margin: 0 0 40px; }
nav a { color: var(--muted); text-decoration: none; }
nav a[aria-current] { color: var(--paper); }
h1 { font: 800 clamp(40px, 11vw, 64px)/0.95 -apple-system, BlinkMacSystemFont, "Helvetica Neue",
  "Arial Narrow", sans-serif; font-stretch: condensed; text-transform: uppercase;
  letter-spacing: -.01em; margin: 0 0 16px; text-shadow: 3px 2px 0 color-mix(in srgb, var(--pink) 85%, transparent); }
h2 { font: 700 22px/1.2 -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif;
  font-stretch: condensed; text-transform: uppercase; letter-spacing: .01em; margin: 40px 0 8px; }
h3 { font-size: 17px; margin: 24px 0 4px; }
p, ul { margin: 0 0 12px; }
ul { padding-left: 20px; }
li { margin: 4px 0; }
.lede { font-size: 20px; color: var(--paper); }
.muted, .date { color: var(--muted); }
.panel { background: var(--stock); border: 1px solid var(--line); border-radius: 16px;
  padding: 16px 20px; margin: 24px 0; }
footer a { text-transform: none; }
footer { margin-top: 56px; padding-top: 16px; border-top: 1px solid var(--line); color: var(--muted); }
`;

const titles: Record<LegalPage, string> = {
  home: "Last Word",
  privacy: "Privacy Policy",
  support: "Support",
  terms: "Terms of Use",
};

const descriptions: Record<LegalPage, string> = {
  home: "Last Word is a cocktail recipe app for your home bar. Tick the bottles you own, see which drinks you can make tonight, then make one a step at a time. For iPhone.",
  privacy: "How Last Word handles your data: on your iPhone and in your iCloud, no tracking.",
  support: "Help with Last Word, the iPhone cocktail app, and how to reach us.",
  terms: "The terms for using Last Word and its share links.",
};

const mail = (subject?: string) => {
  const href = `mailto:${SUPPORT_EMAIL}${subject ? `?subject=${encodeURIComponent(subject)}` : ""}`;
  return `<a href="${escape(href)}">${escape(SUPPORT_EMAIL)}</a>`;
};

const bodies: Record<LegalPage, () => string> = {
  home: () => `
<p class="eyebrow">An iPhone app</p>
<h1>Last Word</h1>
<p class="lede">Cocktails you can make tonight, with the bottles you already have.</p>
<p>Tell it what's on your shelf and it shows what you can make now, what a substitute would do,
and which bottle to buy next. Then it walks you through the drink one step at a time.</p>
<p>Links people send you from the app open here, or straight in Last Word if you have it.</p>
<p class="muted">Please drink responsibly.</p>`,

  privacy: () => `
<p class="eyebrow">Last Word</p>
<h1>Privacy Policy</h1>
<p class="date">Last updated ${POLICY_DATE}</p>
<div class="panel">
<p><strong>In short:</strong> no accounts, no ads, no analytics, no tracking. What you put in Last
Word stays on your iPhone and in your own iCloud. The one thing that leaves is a recipe you choose
to share as a link. If you import a recipe from a web page, your iPhone opens that page directly.</p>
</div>

<h2>Who we are</h2>
<p>Last Word is made by ${escape(DEVELOPER)} ("we"). Questions about this policy: ${mail("Privacy")}.</p>

<h2>On your iPhone</h2>
<p>Your bars, recipes, notes, favorites, shopping list, the drinks you've made and your taste
are stored on your iPhone. We don't receive them.</p>

<h3>Camera and photos</h3>
<p>When you scan a menu or a shelf, the photo is read on your iPhone. It isn't uploaded, and it
isn't kept with the recipe or the bar.</p>

<h3>Apple Intelligence</h3>
<p>Reading a scanned menu, turning a description into a recipe, and plain-language search
("like a Negroni, but lighter") use Apple's on-device model. That text is processed on your
iPhone and isn't sent to us or to Apple by Last Word.</p>

<h3>Siri and Shortcuts</h3>
<p>If you ask Siri, Apple handles the request under
<a href="https://www.apple.com/legal/privacy/">Apple's privacy policy</a>. Last Word answers on
your iPhone.</p>

<h2>iCloud</h2>
<p>If you're signed in to iCloud, your recipes, bars, favorites and preferences sync between your
devices through your own private iCloud storage. We can't read it. Apple's terms cover iCloud;
you can turn it off for Last Word in Settings › your name › iCloud.</p>

<h2>Share links</h2>
<p>When you tap Share, the app uploads what you're sharing to our share service, so anyone you
send the link to can open it:</p>
<ul>
<li>the recipe, or your favorites with their recipes (name, ingredients, method, description,
taste; never your notes),</li>
<li>your sharing name, if you set one,</li>
<li>a preview picture the app drew of the drink, and the date.</li>
</ul>
<p>It's stored under a random link on Cloudflare, which hosts the service. Anyone with the link
can see it, like a photo link. It isn't tied to an account or a device, and it stays until you
ask us to remove it: email ${mail("Remove a share link")} with the link.</p>
<p>The service uses your IP address to limit how often a device can upload, and doesn't store it.
Cloudflare keeps routine request logs (IP address, time, page) for a few days to run and secure
the service.</p>
<p>When you open a share link, the app downloads it from the same service.</p>

<h2>Importing a recipe from a link</h2>
<p>When you give the app a link to a recipe, your iPhone opens that page directly from its site
and reads the recipe on the device. Nothing goes through us, and we don't learn which pages you
import. The site sees an ordinary visit (your IP address and the page), under its own privacy
policy. When you share a page to Last Word from Safari, the app reads the page Safari already
loaded; that copy stays on your iPhone and is deleted once the recipe opens. The recipe you save
keeps the page's address as its source.</p>

<h2>What we don't do</h2>
<ul>
<li>No analytics, advertising or tracking, and no third-party SDKs that do them.</li>
<li>We don't sell or rent data, and we don't combine it with data from elsewhere.</li>
<li>No accounts, so there's nothing to sign up for or delete.</li>
</ul>

<h2>Age</h2>
<p>Last Word is about alcoholic drinks. It's for adults of legal drinking age where they live and
isn't directed at children.</p>

<h2>Your choices and rights</h2>
<p>Deleting the app deletes what's on your iPhone; iCloud data can be deleted in Settings ›
your name › iCloud › Manage Storage. To have a share link removed, or for any request about your
data (access, correction, deletion, under the GDPR, CCPA or similar laws), email
${mail("Privacy")}. We answer within 30 days.</p>

<h2>Changes</h2>
<p>If this policy changes, we'll update it here and change the date above. If a change affects
what leaves your iPhone, the app will say so first.</p>`,

  support: () => `
<p class="eyebrow">Last Word</p>
<h1>Support</h1>
<p class="lede">Something not working, a recipe that looks wrong, or an idea? Email
${mail("Last Word support")}.</p>
<p class="muted">It helps to include your iPhone model, iOS version and Last Word's version (in
the app: Ingredients › About Last Word, at the bottom).</p>

<h2>Questions</h2>
<h3>How does it know what I can make?</h3>
<p>From the bottles you mark in Ingredients (or add with a starter kit or a shelf scan). A drink
you can make with something close shows the swap, like "⇆ Bourbon for rye whiskey".</p>

<h3>Does it sync between my devices?</h3>
<p>Yes, through iCloud, if you're signed in on each device. Your recipes, bars, favorites and
preferences follow you; nothing goes through our servers.</p>

<h3>Does it work offline?</h3>
<p>Everything except sending and opening share links, and importing a recipe from a link.</p>

<h3>How do I remove a recipe I shared?</h3>
<p>Email ${mail("Remove a share link")} with the link and we'll take it down. Share links aren't
tied to an account, so we can't tell who made one; whoever has the link can ask.</p>

<h3>Where do the recipes come from?</h3>
<p>The International Bartenders Association's official cocktails, plus well-known classics. The
specs follow the IBA list; descriptions and methods are written for Last Word. You can add your
own, remix any drink, or scan a menu.</p>

<h3>"Describe it" put my text in the description</h3>
<p>Turning a description or a menu into a recipe works best with Apple Intelligence, on an iPhone
that supports it with Apple Intelligence turned on in Settings. Without it, Last Word fills in
what it can and leaves the rest of your text in the description.</p>

<h2>Privacy</h2>
<p>See the <a href="/privacy">privacy policy</a>. In short: no accounts, no tracking, and your
data stays on your iPhone and in your iCloud.</p>
<p class="muted">Please drink responsibly.</p>`,

  terms: () => `
<p class="eyebrow">Last Word</p>
<h1>Terms of Use</h1>
<p class="date">Last updated ${POLICY_DATE}</p>
<p>Last Word is licensed to you under Apple's
<a href="https://www.apple.com/legal/internet-services/itunes/dev/stdeula/">standard end user
license agreement</a>. These terms add a few things about drinks and share links.</p>

<h2>Drink responsibly</h2>
<p>Last Word is for adults of legal drinking age where they live. Recipes and strengths are
guides; know your limits, never drink and drive, and check ingredients for allergies.</p>

<h2>Share links</h2>
<ul>
<li>A shared recipe is visible to anyone with its link. Only share what you're happy to make
public and have the right to share.</li>
<li>Don't use share links for anything unlawful, hateful or unrelated to drinks. We may remove any
share link, for example when it's reported to ${mail("Report a share link")}.</li>
<li>The service is provided as is, and links may stop working if it changes.</li>
</ul>

<h2>Brands</h2>
<p>Brand names mentioned in the app belong to their owners. Last Word isn't affiliated with or
endorsed by them.</p>

<h2>Contact</h2>
<p>${mail("Terms")}</p>`,
};

/** One of the service's own pages, by name. */
export function legalPage(page: LegalPage): string {
  const nav = (["home", "privacy", "support", "terms"] as const)
    .map((p) => {
      const href = p === "home" ? "/" : `/${p}`;
      const label = p === "home" ? "Last Word" : titles[p];
      return `<a href="${href}"${p === page ? ' aria-current="page"' : ""}>${label}</a>`;
    })
    .join("");
  const title = page === "home" ? "Last Word: Cocktail Recipes for Your Home Bar" : `${titles[page]} · Last Word`;
  const url = `${SITE}${page === "home" ? "/" : `/${page}`}`;
  // The banner offers the app where people come looking for it, not over the legal text.
  const banner = page === "home" || page === "support" ? `\n${smartAppBanner()}` : "";
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>${escape(title)}</title>
<meta name="description" content="${escape(descriptions[page])}">
<link rel="canonical" href="${url}">${banner}
<meta property="og:site_name" content="Last Word">
<meta property="og:type" content="website">
<meta property="og:url" content="${url}">
<meta property="og:title" content="${escape(title)}">
<meta property="og:description" content="${escape(descriptions[page])}">
<meta name="twitter:card" content="summary">
<meta name="theme-color" content="#000000">${page === "home" ? `\n${jsonLD(appSchema)}` : ""}
<style>${riso}</style>
</head>
<body>
<main>
<nav aria-label="Last Word">${nav}</nav>
${bodies[page]()}
<footer>Last Word · ${mail()}</footer>
</main>
</body>
</html>`;
}
