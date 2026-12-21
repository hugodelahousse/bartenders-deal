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
