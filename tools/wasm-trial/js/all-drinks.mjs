// node js/all-drinks.mjs: warm time per drink over every seed recipe, for each output.
import fs from 'node:fs';
import { instantiate } from './plate.mjs';
import { rasterizer } from './raster.mjs';
const load = (f) => new WebAssembly.Module(fs.readFileSync(f));
const plate = instantiate(load('build/embedded.wasm')), raster = rasterizer(load('build/raster-plain.wasm'));
const ids = JSON.parse(fs.readFileSync('build/native/order.json', 'utf8'));
const recipes = ids.map((id) => fs.readFileSync('build/native/recipes/' + id + '.json', 'utf8'));
for (const style of ['riso', 'engraved']) for (const [what, width] of [['svg', 0], ['32', 32], ['180', 180], ['1200x630', 1200]]) {
  const run = (r) => {
    const t = performance.now(), svg = plate.svg(r, { style, layout: width === 1200 ? 'wide' : 'square' });
    let n = svg.length;
    if (width) { raster.draw(svg, width); n = raster.png().length; }
    return [performance.now() - t, n];
  };
  recipes.forEach(run);
  const t = recipes.map((r, i) => [Math.min(...[0, 0, 0].map(() => run(r)[0])), run(r)[1], ids[i]]).sort((a, b) => a[0] - b[0]);
  const sizes = t.map((x) => x[1]).sort((a, b) => a - b);
  const at = (q) => t[Math.floor(q * (t.length - 1))][0].toFixed(1);
  console.log(`${style.padEnd(9)} ${what.padEnd(9)} median ${at(0.5)}  p90 ${at(0.9)}  slowest ${at(1)} ms (${t.at(-1)[2]})  over 10 ms: ${t.filter((x) => x[0] > 10).length}/${t.length}  median ${(sizes[92] / 1024).toFixed(0)} KB, max ${(sizes.at(-1) / 1024).toFixed(0)} KB`);
}
console.log('memory', plate.memory.buffer.byteLength / 2 ** 20, '+', raster.memory.buffer.byteLength / 2 ** 20, 'MB');
