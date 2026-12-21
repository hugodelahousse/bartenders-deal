// The website's pictures of drinks, drawn on request: the app's renderer (plate.ts) writes the
// drawing, `raster.wasm` turns it into pixels. Riso style, PNG: drinks alone have a clear ground, for
// dark pages. Link previews are black, since chat apps put them on any colour.
import { loadPlate } from "./plate.ts";

/** Which drawings these are. Part of the pictures' addresses, which are cached for good, so it has to
 * change when they do: `pictures.test.ts` checks it, and prints the new one. */
export const version = "a72277c722";

/** One line of a drink's measures. */
export interface Pour {
  name: string;
  amount?: string;
}

/** A drink in a row of them, and its height as a fraction of the tallest. */
export interface Standing {
  recipe: unknown;
  height: number;
}

export interface Pictures {
  /** The drink in a square, standing at the same height whatever its glass, so a row of them
   * stands on one line. */
  portrait(recipe: unknown, size: number): Uint8Array;
  /** A 1200×630 link preview: the drink, its name and its measures. */
  card(recipe: unknown, name: string, pours: Pour[]): Uint8Array;
  /** Several drinks on one line, 1000×400, without a headline. */
  row(drinks: Standing[]): Uint8Array;
  /** A 1200×630 link preview for several drinks. A line break in the headline is kept. */
  lineup(headline: string, drinks: Standing[]): Uint8Array;
}

const condensed = 0, mono = 1;
type Face = typeof condensed | typeof mono;
const paper = 0xefe7d9, muted = 0xa8a298, yellow = 0xffe800, pink = 0xff48b0;

/** Pixels per unit of the grain, as fine on a glass of any size as on the app's plates. */
const grain = (drinkHeight: number) => drinkHeight / 260;

interface Exports {
  memory: WebAssembly.Memory;
  raster_alloc(words: number): number;
  raster_start(width: number, height: number, grain: number, clear: boolean): number;
  raster_measure(): number;
  raster_draw(scale: number, x: number, y: number): number;
  raster_text_width(face: Face): number;
  raster_cap_height(face: Face): number;
  raster_text(face: Face, size: number, x: number, y: number, color: number): number;
  raster_png(): number;
  raster_length(): number;
  raster_error(): number;
  raster_error_length(): number;
}

/** A drawing and what it covers, in its own units. */
interface Drink {
  scene: Uint32Array;
  left: number;
  bottom: number;
  width: number;
  height: number;
}

/** A Worker imports both files as modules; Node and browsers compile them. */
export function loadPictures(plateModule: WebAssembly.Module, rasterModule: WebAssembly.Module): Pictures {
  const plate = loadPlate(plateModule);
  const x = new WebAssembly.Instance(rasterModule, {}).exports as unknown as Exports;
  const bytes = (at: number, n: number) => new Uint8Array(x.memory.buffer, at, n);

  function check(result: number) {
    if (!result) {
      throw new Error(`raster: ${new TextDecoder().decode(bytes(x.raster_error(), x.raster_error_length()))}`);
    }
    return result;
  }
  function give(words: ArrayLike<number>) {
    const at = x.raster_alloc(words.length); // may move the memory's buffer
    new Uint32Array(x.memory.buffer, at, words.length).set(words);
  }

  function drink(recipe: unknown): Drink {
    const scene = plate.scene(recipe, { layout: "square", ground: "clear" }).slice();
    give(scene);
    const [left, top, right, bottom] = new Float32Array(x.memory.buffer, check(x.raster_measure()), 4);
    return { scene, left, bottom, width: right - left, height: bottom - top };
  }
  /** Draws it `scale` times its size, its left edge at `left` and its feet on `feet`. */
  function stand(d: Drink, scale: number, left: number, feet: number) {
    give(d.scene);
    check(x.raster_draw(scale, left - d.left * scale, feet - d.bottom * scale));
  }
  /** Fits it in a square, its feet on the bottom edge. */
  function fit(d: Drink, side: number, left: number, bottom: number) {
    const scale = side / Math.max(d.width, d.height);
    stand(d, scale, left + (side - d.width * scale) / 2, bottom);
  }

  /** Drinks side by side on one line, the tallest `most` high unless that's wider than `limit`. */
  function lined(drinks: Standing[], most: number, limit: number) {
    const row = drinks.map((s) => ({ ...drink(s.recipe), scaleTo: s.height }));
    const gap = 0.1;
    // How wide they stand for each unit of the tallest's height.
    const spread = row.reduce((sum, d) => sum + (d.width / d.height) * d.scaleTo, gap * (row.length - 1));
    const tallest = Math.min(most, limit / spread);
    const line = (left: number, feet: number) => {
      for (const d of row) {
        const scale = (d.scaleTo * tallest) / d.height;
        stand(d, scale, left, feet);
        left += d.width * scale + gap * tallest;
      }
    };
    return { tallest, across: spread * tallest, line };
  }

  /** Negative when the face can't write it. */
  function width(text: string, face: Face, size: number) {
    give(codes(text));
    return x.raster_text_width(face) * size;
  }
  function write(text: string, face: Face, size: number, left: number, baseline: number, color: number) {
    give(codes(text));
    x.raster_text(face, size, left, baseline, color);
  }
  /** The text as the face can write it: without the accents or symbols it lacks. Undefined when
   * letters are missing, since half a name is worse than none. */
  function legible(text: string, face: Face) {
    let out = "";
    for (const c of text.normalize("NFC").replace(/\s+/g, " ").trim()) {
      // "ż" as "z", "⅓" as "1/3" ("1⅓" as "1 1/3").
      const simpler = c.normalize("NFKD").replace(/\p{M}/gu, "").replace(/^(\d)\u2044/, /\d$/.test(out) ? " $1/" : "$1/");
      const plain = [c, simpler].find((t) => t && width(t, face, 1) >= 0);
      if (plain) out += plain;
      else if (/[\p{L}\p{N}]/u.test(c)) return undefined;
    }
    return out.replace(/ +/g, " ").trim() || undefined;
  }
  /** On as few lines as fit, broken at spaces. */
  function wrap(text: string, size: number, limit: number): string[] {
    if (text.includes("\n")) return text.split("\n").flatMap((l) => wrap(l, size, limit));
    const lines: string[] = [];
    for (const word of text.split(" ")) {
      const longer = lines.length ? `${lines.at(-1)} ${word}` : word;
      if (lines.length && width(longer, condensed, size) <= limit) lines[lines.length - 1] = longer;
      else lines.push(word);
    }
    return lines;
  }
  /** Cut to `limit` with an ellipsis. */
  function truncated(text: string, face: Face, size: number, limit: number) {
    if (width(text, face, size) <= limit) return text;
    const letters = [...text];
    while (letters.length && width(`${letters.join("").trimEnd()}…`, face, size) > limit) letters.pop();
    return `${letters.join("").trimEnd()}…`;
  }
  /** A title on at most two lines, as large as `limit` lets it be. */
  function headed(text: string, largest: number, limit: number) {
    let size = largest;
    let lines = wrap(text, size, limit);
    const over = () => lines.length > 2 || lines.some((l) => width(l, condensed, size) > limit);
    while (size > 60 && over()) lines = wrap(text, (size -= 4), limit);
    if (lines.length > 2) lines = [lines[0], `${lines[1]}…`];
    return { size, lines: lines.map((l) => truncated(l, condensed, size, limit)) };
  }
  /** The app's riso title: condensed capitals over an offset second ink. */
  function title(line: string, size: number, left: number, baseline: number) {
    write(line, condensed, size, left + size * 0.035, baseline + size * 0.025, pink);
    write(line, condensed, size, left, baseline, paper);
  }

  function png() {
    const at = x.raster_png();
    return bytes(at, x.raster_length()).slice();
  }

  return {
    portrait(recipe, size) {
      const d = drink(recipe);
      const margin = size * 0.06;
      check(x.raster_start(size, size, grain(size - 2 * margin), true));
      fit(d, size - 2 * margin, margin, size - margin);
      return png();
    },

    card(recipe, name, pours) {
      const d = drink(recipe);
      check(x.raster_start(1200, 630, grain(528), false));
      const heading = legible(name, condensed)?.toUpperCase();
      if (!heading) {
        fit(d, 528, 336, 579);
        return png();
      }
      fit(d, 528, 26, 579);
      const left = 580;
      const { size, lines } = headed(heading, 108, 1200 - 56 - left);

      const readable = pours.map((p) => ({ name: legible(p.name, mono), amount: legible(p.amount ?? "", condensed) ?? "" }));
      const listed = readable.every((p) => p.name !== undefined) ? readable : [];
      const shown = listed.length > 6 ? listed.slice(0, 5) : listed;
      const more = listed.length - shown.length;
      const row = 46, rows = shown.length + (more ? 1 : 0), gap = rows ? 44 : 0;
      const cap = x.raster_cap_height(condensed) * size;
      const height = cap + (lines.length - 1) * size * 0.92 + gap + rows * row;
      let y = (630 - height) / 2 + cap;
      for (const line of lines) {
        title(line, size, left, y);
        y += size * 0.92;
      }
      y += gap + 28 - size * 0.92;
      const widths = shown.map((p) => width(p.amount, condensed, 36));
      const column = Math.min(190, Math.max(0, ...widths) + 22);
      shown.forEach((p, i) => {
        write(p.amount, condensed, 36, left, y, yellow);
        const start = left + (widths.some((w) => w > 0) ? Math.max(column, widths[i] + 16) : 0);
        write(truncated(p.name!, mono, 25, 1200 - 40 - start), mono, 25, start, y, paper);
        y += row;
      });
      if (more) write(`and ${more} more`, mono, 25, left, y, muted);
      return png();
    },

    row(drinks) {
      const { tallest, across, line } = lined(drinks, 380, 980);
      check(x.raster_start(1000, 400, grain(tallest), true));
      line((1000 - across) / 2, 392);
      return png();
    },

    lineup(headline, drinks) {
      // As tall as the rows of the lists' own previews, unless that's too wide.
      const { tallest, across, line } = lined(drinks, 270, 1120);
      check(x.raster_start(1200, 630, grain(tallest), false));
      const parts = headline.toUpperCase().split("\n").map((l) => legible(l, condensed));
      const written = parts.every((l) => l !== undefined) ? parts.join("\n") : undefined;
      const { size, lines } = written ? headed(written, 132, 1120) : { size: 132, lines: [] };
      let y = 60 + x.raster_cap_height(condensed) * size;
      for (const l of lines) {
        title(l, size, (1200 - width(l, condensed, size)) / 2, y);
        y += size * 0.92;
      }
      line((1200 - across) / 2, 586);
      return png();
    },
  };
}

const codes = (text: string) => Array.from(text, (c) => c.codePointAt(0)!);
