// The privacy policy, support and terms (#183). The App Store listing links to /privacy and
// /support, and so does the app's About screen. The look and the <head> are layout.ts's.
import { escape, render } from "./layout.ts";

/** The support address (Cloudflare Email Routing forwards it, README). Every page reads it from here. */
export const SUPPORT_EMAIL = "support@lastwordbar.app";

/** Who runs the app and the service: the policy's "we". */
export const DEVELOPER = "Hugo Delahousse";

/** When the policy and terms last changed. Bump it with any change to their text. */
export const POLICY_DATE = "December 20, 2026";

export type LegalPage = "privacy" | "support" | "terms";

export const legalPaths: Record<string, LegalPage> = {
  "/privacy": "privacy",
  "/support": "support",
  "/terms": "terms",
};

const styles = `
.legal { max-width: calc(680px + 2 * var(--gutter)); margin-left: auto; margin-right: auto; padding-top: 16px; }
.legal h1 { margin-bottom: 20px; }
.legal h2 { margin: 44px 0 10px; }
.legal h3 { font: 600 17px/1.4 var(--body); text-transform: none; letter-spacing: 0; margin: 24px 0 4px; }
.legal ul { padding-left: 20px; }
.legal li { margin: 4px 0; }
.lede { font-size: 20px; }
.panel { background: var(--stock); border-radius: 16px; padding: 20px 20px 8px; margin: 24px 0; }
`;

const titles: Record<LegalPage, string> = {
  privacy: "Privacy Policy",
  support: "Support",
  terms: "Terms of Use",
};

const descriptions: Record<LegalPage, string> = {
  privacy: "How Last Word handles your data: on your iPhone and in your iCloud, no tracking.",
  support: "Help with Last Word, the iPhone cocktail app, and how to reach us.",
  terms: "The terms for using Last Word and its share links.",
};

const mail = (subject?: string) => {
  const href = `mailto:${SUPPORT_EMAIL}${subject ? `?subject=${encodeURIComponent(subject)}` : ""}`;
  return `<a href="${escape(href)}">${escape(SUPPORT_EMAIL)}</a>`;
};

const bodies: Record<LegalPage, () => string> = {
  privacy: () => `
<h1>Privacy Policy</h1>
<p class="mono">Last updated ${POLICY_DATE}</p>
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
<p>Turning a description into a recipe, naming the bottles on a scanned shelf, and
plain-language search ("something bitter with gin") use Apple's on-device model. That text is processed on your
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
<li>the date you shared it. The pictures on the page are drawn from the recipe.</li>
</ul>
<p>It's stored under a random link on Cloudflare, which hosts the service. Anyone with the link
can see it, like a photo link; its page asks search engines not to list it. It isn't tied to an account or a device, and it stays until you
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
<p>Turning a description into a recipe works best with Apple Intelligence, on an iPhone that
supports it with Apple Intelligence turned on in Settings. Without it, Last Word fills in what it can and leaves the rest of your text in the description.</p>

<h2>Privacy</h2>
<p>See the <a href="/privacy">privacy policy</a>. In short: no accounts, no tracking, and your
data stays on your iPhone and in your iCloud.</p>`,

  terms: () => `
<h1>Terms of Use</h1>
<p class="mono">Last updated ${POLICY_DATE}</p>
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

<h2>Recipes</h2>
<p>Specs for the IBA official cocktails follow the
<a href="https://iba-world.com/cocktails/all-cocktails/">International Bartenders Association's list</a>.
Descriptions and methods are written for Last Word, which isn't affiliated with or endorsed by the IBA.</p>

<h2>Brands</h2>
<p>Brand names mentioned in the app belong to their owners. Last Word isn't affiliated with or
endorsed by them.</p>

<h2>Contact</h2>
<p>${mail("Terms")}</p>`,
};

/** One of these pages, by name. */
export function legalPage(page: LegalPage, live: boolean): string {
  return render(
    {
      title: `${titles[page]} · Last Word`,
      description: descriptions[page],
      path: `/${page}`,
      // The banner offers the app where people come looking for it, not over the legal text.
      banner: page === "support" ? {} : undefined,
      styles,
      body: `<main class="wrap legal">${bodies[page]()}\n</main>`,
    },
    live,
  );
}
