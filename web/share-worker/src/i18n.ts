// The site's languages (#247): English at the root, French under /fr with the same paths after it
// (/fr/cocktails/negroni). Each page's copy is in copy/en.ts and copy/fr.ts, side by side.
//
// Share links have one address for everyone, so a share of a built-in drink follows the reader's
// browser (Accept-Language) instead. A user's own recipe stays in the language it was written in.
import { en, type Copy } from "./copy/en.ts";
import { fr } from "./copy/fr.ts";

export type Lang = "en" | "fr";
export const langs: Lang[] = ["en", "fr"];

export const copy: Record<Lang, Copy> = { en, fr };

/** A page's address in a language: "/cocktails" → "/fr/cocktails", "/" → "/fr/". */
export const localized = (path: string, lang: Lang) => (lang === "en" ? path : path === "/" ? "/fr/" : `/fr${path}`);

/** The language of an address and the English path it mirrors. ("/fr" itself redirects to "/fr/",
 * index.ts.) */
export function unlocalized(path: string): { lang: Lang; path: string } {
  if (path === "/fr/") return { lang: "fr", path: "/" };
  if (path.startsWith("/fr/")) return { lang: "fr", path: path.slice(3) };
  return { lang: "en", path };
}

/** The reader's language among the site's, from an Accept-Language header: the highest weight
 * wins, the first listed on a tie; English when the header names neither. */
export function preferredLanguage(header: string | null | undefined): Lang {
  let best: Lang = "en";
  let weight = 0;
  for (const part of (header ?? "").split(",")) {
    const [tag, ...params] = part.trim().split(";");
    const primary = tag.trim().toLowerCase().split("-")[0] as Lang;
    if (!langs.includes(primary)) continue;
    const q = params.map((p) => p.trim()).find((p) => p.startsWith("q="));
    // A weight that isn't a number counts as none.
    const value = q === undefined ? 1 : /^q=[\d.]+$/.test(q) ? Number(q.slice(2)) : 0;
    if (Number.isFinite(value) && value > weight) [best, weight] = [primary, value];
  }
  return best;
}
