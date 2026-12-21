// node js/profile.mjs: where the time goes, stage by stage (medians, warm).
// node --cpu-prof … js/profile.mjs hot <riso|engraved> <drink>: only the SVG drawing, for a sampled profile.
import fs from 'node:fs';
import { forWeb, instantiate } from './plate.mjs';
import { rasterizer } from './raster.mjs';
const load = (f) => new WebAssembly.Module(fs.readFileSync(f));
const plate = instantiate(load('build/profile.wasm')), raster = rasterizer(load('build/raster-profile.wasm'));
const x = plate.exports, r = raster.exports, enc = new TextEncoder();
const read = (d) => fs.readFileSync('build/native/recipes/' + d + '.json', 'utf8');
const median = (xs) => xs.sort((a, b) => a - b)[xs.length >> 1];
const time = (f, n = 40) => { const t = []; for (let i = 0; i < n * 2; i++) { const a = performance.now(); f(); if (i >= n) t.push(performance.now() - a); } return median(t); };
if (process.argv[2] === 'hot') {
  const [, , , style, drink, what] = process.argv, json = read(drink), svg = plate.svg(json, { style, layout: 'wide' });
  const end = performance.now() + 4000;
  while (performance.now() < end) what === 'png' ? (raster.draw(svg, 1200), raster.png()) : plate.svg(json, { style });
} else for (const drink of ['iba.cosmopolitan', 'iba.negroni', 'iba.mojito', 'iba.mint-julep', 'common.kentucky-mule']) for (const style of ['riso', 'engraved']) {
  const json = read(drink), bytes = enc.encode(json), p = x.plate_alloc(bytes.length);
  new Uint8Array(plate.memory.buffer, p, bytes.length).set(bytes);
  const upTo = [1, 2, 3, 4, 5].map((s) => time(() => x.plate_stage(p, bytes.length, style === 'riso' ? 1 : 0, 3, 1, s)));
  const step = upTo.map((t, i) => Math.max(0, t - (upTo[i - 1] ?? 0)));
  const whole = time(() => plate.svg(json, { style, layout: 'wide' })), svg = plate.svg(json, { style, layout: 'wide' });
  const parse = time(() => { const b = enc.encode(svg), q = r.raster_alloc(b.length); new Uint8Array(raster.memory.buffer, q, b.length).set(b); r.raster_parse(q, b.length); }, 15);
  const draw = time(() => raster.draw(svg, 1200), 15), png = time(() => raster.png(), 15);
  const f = (n) => n.toFixed(2).padStart(6);
  console.log(`${drink.slice(drink.indexOf('.') + 1).padEnd(14)} ${style.padEnd(8)} json ${f(step[0])} recipe→drink ${f(step[1])} model ${f(step[2])} scene ${f(step[3])} svg text ${f(step[4])} to JS ${f(Math.max(0, whole - upTo[4]))} | ${(svg.length / 1024).toFixed(0).padStart(3)} KB | 1200px: read svg ${f(parse)} draw ${f(draw - parse)} png ${f(png)} ms`);
}
