// The privacy policy, support and terms (#183), in English and French (/fr/privacy…). The App Store
// listing links to /privacy and /support, and so does the app's About screen. The look and the
// <head> are layout.ts's; the text is copy/en.ts's and copy/fr.ts's.
import { copy, localized, type Lang } from "./i18n.ts";
import { escape, render } from "./layout.ts";

/** The support address (Cloudflare Email Routing forwards it, README). Every page reads it from here. */
export const SUPPORT_EMAIL = "support@lastwordbar.app";

/** Who runs the app and the service: the policy's "we". */
export const DEVELOPER = "Hugo Delahousse";

/** When the policy and terms last changed. Bump it with any change to their text, in both languages. */
export const POLICY_DAY = "2026-12-20";

/** "December 20, 2026", "20 décembre 2026". */
const policyDate = (lang: Lang) =>
  new Date(`${POLICY_DAY}T12:00:00Z`).toLocaleDateString(copy[lang].locale, { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" });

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

const mail = (subject?: string) => {
  const href = `mailto:${SUPPORT_EMAIL}${subject ? `?subject=${encodeURIComponent(subject)}` : ""}`;
  return `<a href="${escape(href)}">${escape(SUPPORT_EMAIL)}</a>`;
};

/** One of these pages, by name, in a language. */
export function legalPage(page: LegalPage, live: boolean, lang: Lang = "en"): string {
  const words = copy[lang].legal;
  const path = `/${page}`;
  return render(
    {
      lang,
      alternates: { en: path, fr: localized(path, "fr") },
      title: `${words.titles[page]} · Last Word`,
      description: words.descriptions[page],
      path: localized(path, lang),
      // The banner offers the app where people come looking for it, not over the legal text.
      banner: page === "support" ? {} : undefined,
      styles,
      body: `<main class="wrap legal">${words.bodies[page]({ mail, date: policyDate(lang), developer: escape(DEVELOPER) })}\n</main>`,
    },
    live,
  );
}
