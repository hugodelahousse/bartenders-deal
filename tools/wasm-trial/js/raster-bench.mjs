// node js/raster-bench.mjs: SVG to PNG with resvg, per size and style: drawing and encoding time
// after warm-up, and bytes. Writes the images to build/raster.
import fs from 'node:fs';
import { instantiate } from './plate.mjs';
import { rasterizer } from './raster.mjs';
const load = (f) => new WebAssembly.Module(fs.readFileSync(f));
const plate = instantiate(load('build/embedded.wasm')), raster = rasterizer(load('build/raster-text.wasm'));
const recipe = fs.readFileSync('build/native/recipes/iba.cosmopolitan.json', 'utf8');
const order = JSON.parse(fs.readFileSync('build/native/order.json', 'utf8'));
const number = order.indexOf('iba.cosmopolitan') + 1;
fs.mkdirSync('build/raster', { recursive: true });
const median = (xs) => xs.sort((a, b) => a - b)[xs.length >> 1];
const noGrain = (s) => s.replace(/ filter="[^"]*"/g, '');
for (const [layout, width, n] of [['wide', 1200, 15], ['card', 900, 15], ['square', 180, 60], ['square', 32, 200]])
  for (const [style, f] of [['riso', (s) => s], ['riso no-grain', noGrain], ['engraved', (s) => s]]) {
    const svg = f(plate.svg(recipe, { style: style.split(' ')[0], layout, number }));
    const d = [], e = [];
    let png;
    for (let i = 0; i < n; i++) {
      const a = performance.now(); raster.draw(svg, width);
      const b = performance.now(); png = raster.png();
      if (i >= n / 3) { d.push(b - a); e.push(performance.now() - b); }
    }
    fs.writeFileSync(`build/raster/${layout}-${width}.${style.replace(' ', '-')}.png`, png);
    console.log(`${(layout + ' ' + width).padEnd(12)} ${style.padEnd(14)} draw ${median(d).toFixed(1).padStart(6)} ms  png ${median(e).toFixed(1).padStart(5)} ms  ${(png.length / 1024).toFixed(0).padStart(4)} KB`);
  }
console.log('memory', raster.memory.buffer.byteLength / 2 ** 20, 'MB');
