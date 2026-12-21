// node --test web/plate/*.test.ts
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { inflateSync } from "node:zlib";
import { loadPictures, version } from "./pictures.ts";

const compile = (file: string) => new WebAssembly.Module(readFileSync(new URL(file, import.meta.url)));
const pictures = loadPictures(compile("plate.wasm"), compile("raster.wasm"));
const seeds = ["iba", "common"].flatMap((file) => {
  const url = new URL(`../../Packages/RecipeKit/Sources/RecipeKit/Resources/${file}-cocktails.json`, import.meta.url);
  return JSON.parse(readFileSync(url, "utf8")).recipes as Seed[];
});
interface Seed {
  id: string;
  name: string;
  ingredients: { name: string; amount?: { value: number; unit: string } }[];
}
const pours = (r: Seed) => r.ingredients.map((i) => ({ name: i.name, amount: i.amount?.value ? `${i.amount.value} ${i.amount.unit}` : undefined }));
const negroni = seeds.find((r) => r.id === "iba.negroni")!;

/** The picture's size, whether its ground is clear, and its pixels, as palette places; the ground is 0. */
function read(png: Uint8Array) {
  const b = Buffer.from(png);
  assert.equal(b.toString("latin1", 1, 4), "PNG");
  const width = b.readUInt32BE(16), height = b.readUInt32BE(20);
  let clear = false;
  for (let i = 8; ; ) {
    const n = b.readUInt32BE(i);
    const kind = b.toString("latin1", i + 4, i + 8);
    if (kind === "tRNS") clear = b[i + 8] === 0;
    if (kind === "IDAT") {
      const rows = inflateSync(b.subarray(i + 8, i + 8 + n));
      assert.equal(rows.length, (width + 1) * height);
      const inked = (x: number, y: number) => rows[y * (width + 1) + 1 + x] !== 0;
      return { width, height, inked, clear };
    }
    i += 12 + n;
  }
}
const inkIn = (p: ReturnType<typeof read>, x0: number, x1: number) => {
  let n = 0;
  for (let y = 0; y < p.height; y++) for (let x = x0; x < x1; x++) if (p.inked(x, y)) n++;
  return n;
};

test("every built-in drink, and the version says when they change", () => {
  const hash = createHash("sha256");
  for (const r of seeds) {
    hash.update(pictures.portrait(r, 240));
    hash.update(pictures.card(r, r.name, pours(r)));
  }
  const six = seeds.slice(0, 6).map((recipe) => ({ recipe, height: 0.8 }));
  const drawn = hash.update(pictures.row(six)).update(pictures.lineup("Gin\ncocktails", six)).digest("hex").slice(0, 10);
  assert.equal(version, drawn, `the pictures changed: set \`version\` in web/plate/pictures.ts to "${drawn}"`);
});

test("a portrait fills its square and stands on one line", () => {
  for (const r of seeds.filter((_, i) => i % 9 === 0)) {
    const p = read(pictures.portrait(r, 300));
    assert.deepEqual([p.width, p.height], [300, 300]);
    let top = 300, bottom = 0, left = 300, right = 0;
    for (let y = 0; y < 300; y++)
      for (let x = 0; x < 300; x++)
        if (p.inked(x, y)) [top, bottom, left, right] = [Math.min(top, y), Math.max(bottom, y), Math.min(left, x), Math.max(right, x)];
    assert.ok(Math.abs(bottom - 281) <= 3, `${r.id} stands at ${bottom}`);
    assert.ok(Math.abs(Math.max(bottom - top, right - left) - 264) <= 6, `${r.id} is ${right - left}×${bottom - top}`);
  }
});

test("drinks alone are on a clear ground, link previews on black", () => {
  const drinks = [{ recipe: negroni, height: 1 }];
  assert.ok(read(pictures.portrait(negroni, 240)).clear);
  assert.ok(read(pictures.row(drinks)).clear);
  assert.ok(!read(pictures.card(negroni, "Negroni", pours(negroni))).clear);
  assert.ok(!read(pictures.lineup("Mine", drinks)).clear);
});

test("a card holds any name and any measures", () => {
  const names = ["A", "Śliwowica à la crème № 5", "Drink 🍋🍸", "W".repeat(300), "a very ".repeat(40), "Corpse Reviver Number Two and a Half"];
  for (const name of names) {
    const p = read(pictures.card(negroni, name, [{ name: "x".repeat(200), amount: "9".repeat(80) }, ...pours(negroni), { name: "🍋" }]));
    assert.deepEqual([p.width, p.height], [1200, 630]);
    assert.ok(inkIn(p, 590, 1195) > 500, name);
    assert.equal(inkIn(p, 1196, 1200), 0, `${name} runs off the card`);
  }
  assert.ok(read(pictures.card(negroni, "Plain", [])));
  assert.ok(read(pictures.card(negroni, "Plain", Array(30).fill({ name: "Gin", amount: "1 ml" }))));
});

test("a name the typeface can't write leaves the drink alone, in the middle", () => {
  for (const name of ["ネグローニ", "Негрони", "", "🍸"]) {
    const p = read(pictures.card(negroni, name, pours(negroni)));
    assert.equal(inkIn(p, 0, 330), 0);
    assert.equal(inkIn(p, 870, 1200), 0);
    assert.ok(inkIn(p, 336, 864) > 50_000);
  }
});

test("a row of drinks fits the card", () => {
  for (const n of [1, 3, 9]) {
    const drinks = seeds.slice(20, 20 + n).map((recipe) => ({ recipe, height: 1 }));
    for (const title of ["My bar", "The whole of a very long book title for a party", "飲み物"]) {
      const p = read(pictures.lineup(title, drinks));
      assert.equal(inkIn(p, 0, 20) + inkIn(p, 1180, 1200), 0, `${n} drinks, ${title}`);
    }
  }
});

test("a row of drinks without a headline fits its picture", () => {
  for (const n of [1, 5, 12]) {
    const p = read(pictures.row(seeds.slice(20, 20 + n).map((recipe) => ({ recipe, height: 1 }))));
    assert.deepEqual([p.width, p.height], [1000, 400]);
    assert.equal(inkIn(p, 0, 6) + inkIn(p, 994, 1000), 0, `${n} drinks`);
    assert.ok(inkIn(p, 400, 600) > 1000);
  }
});

test("refuses what isn't a recipe, and goes on drawing", () => {
  for (const bad of [null, {}, "nonsense", { ...negroni, glass: "bucket" }]) {
    assert.throws(() => pictures.portrait(bad, 240), TypeError);
  }
  assert.ok(read(pictures.portrait(negroni, 240)));
});
