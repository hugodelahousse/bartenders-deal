// A recipe on a page: its measures, its method and the panel that offers the app. Share pages
// (page.ts) and the built-in cocktails' pages (cocktails.ts) lay a drink out the same way.
import { escape } from "./layout.ts";

export const recipeStyles = `
.pours, .method { list-style: none; padding: 0; margin: 0; }
.pours li { display: flex; flex-direction: row-reverse; justify-content: space-between;
  align-items: baseline; gap: 20px; padding: 12px 0; border-bottom: 1px solid var(--line); }
.pours li:last-child { border-bottom: 0; }
.pours .name { flex: 1; font-size: 18px; }
.pours .note { display: block; }
.amount { font: 800 30px/1 var(--title); color: var(--yellow); white-space: nowrap; }
.amount small { font: 14px/1 var(--mono); color: var(--muted); margin-left: 5px; }
.method { counter-reset: step; }
.method li { counter-increment: step; display: grid; grid-template-columns: 40px 1fr; padding: 10px 0;
  font-size: 19px; line-height: 1.45; }
.method li::before { content: counter(step); font: 800 30px/.95 var(--title); color: var(--yellow); }
.keep { margin-top: 56px; background: var(--stock); border-radius: 20px; padding: 28px 24px; }
.keep h2 { margin: 0 0 10px; }
.keep > p:not(.soon) { margin: 0 0 20px; }
.keep .have { margin: 20px 0 0 !important; font-size: 15px; color: var(--muted); }
`;

export interface Pour {
  name: string;
  /** "45 ml", "2 dashes", "Top up": as the app formatted it. */
  amount?: string;
  /** The same in ounces, for the page's ml/oz switch (`unitsHTML` in cocktails.ts). */
  oz?: string;
  note?: string;
}

/** "22.5 ml", "1½ oz": the number is what you read at the counter; the unit is small print. */
function measure(amount: string): string {
  const parts = amount.match(/^([\d.,/½¼¾⅓⅔⅛⅜⅝⅞–-]+(?: [½¼¾⅓⅔⅛⅜⅝⅞])?) (.+)$/);
  return parts ? `${escape(parts[1])} <small>${escape(parts[2])}</small>` : escape(amount);
}

export function pourHTML({ name, amount, oz, note }: Pour): string {
  const measured = amount
    ? oz
      ? `<span class="amount ml">${measure(amount)}</span> <span class="amount oz">${measure(oz)}</span> `
      : `<span class="amount">${measure(amount)}</span> `
    : "";
  const small = note ? ` <span class="note mono">${escape(note)}</span>` : "";
  return `<li>${measured}<span class="name">${escape(name)}${small}</span></li>`;
}

export const methodHTML = (steps: string[]) =>
  `<ol class="method">${steps.map((step) => `<li>${escape(step)}</li>`).join("")}</ol>`;

/** The names of a payload recipe's ingredients. The Worker doesn't validate payloads, so anything
 * unexpected just means no names. */
export function ingredientNames(recipe: unknown): string[] {
  const ingredients = (recipe as { ingredients?: unknown } | null)?.ingredients;
  if (!Array.isArray(ingredients)) return [];
  return ingredients.map((i) => i?.name).filter((n): n is string => typeof n === "string" && n !== "");
}

/** An ingredient line the app formatted ("45 ml White rum (Cuban)"), split where the ingredient's
 * name starts, so the page can set the amount apart. Without a match it's all name. */
export function splitPour(line: string, names: string[]): { amount: string; name: string; note: string } {
  const candidates = names
    .map((name) => ({ name, at: line === name || line.startsWith(`${name} (`) ? 0 : line.indexOf(` ${name}`) + 1 }))
    .filter(({ name, at }) => {
      const rest = line.slice(at + name.length);
      return line.startsWith(name, at) && (rest === "" || (rest.startsWith(" (") && rest.endsWith(")")));
    })
    // "Lime juice" also ends "20 ml Fresh lime juice": the longest name is the ingredient's own.
    .sort((a, b) => b.name.length - a.name.length);
  const match = candidates[0];
  if (!match) return { amount: "", name: line, note: "" };
  return {
    amount: line.slice(0, match.at).trim().replace(/^Top up with$/, "Top up"),
    name: match.name,
    note: line.slice(match.at + match.name.length).trim().slice(1, -1),
  };
}
