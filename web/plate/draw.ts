// node web/plate/draw.ts <in.json> <out.json>: [[recipe JSON, options], …] to [SVG | null, …].
// `WebAssemblyTests.swift` compares them with what the app draws.
import { readFileSync, writeFileSync } from "node:fs";
import { loadPlate, type PlateOptions } from "./plate.ts";

const plate = loadPlate(new WebAssembly.Module(readFileSync(new URL("plate.wasm", import.meta.url))));
const [, , from, to] = process.argv;
const jobs: [string, PlateOptions][] = JSON.parse(readFileSync(from, "utf8"));
const drawn = jobs.map(([recipe, options]) => {
  try {
    return plate.svg(recipe, options);
  } catch (e) {
    if (e instanceof TypeError) return null;
    throw e;
  }
});
writeFileSync(to, JSON.stringify(drawn));
