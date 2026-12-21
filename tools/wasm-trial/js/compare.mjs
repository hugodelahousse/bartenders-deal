// node js/compare.mjs [w]: the direct rasteriser against resvg drawing the same drink's SVG: every
// built-in drink, both styles. Mean and worst error, and pixels more than 10% off.
import fs from 'node:fs';
import { instantiate } from './plate.mjs';
import { rasterizer } from './raster.mjs';
import { fastRasterizer } from './fast.mjs';
import zlib from 'node:zlib';
const load = (f) => new WebAssembly.Module(fs.readFileSync(f));
const plate = instantiate(load('build/embedded.wasm')), old = rasterizer(load('build/raster-plain.wasm'));
const fast = fastRasterizer(load('build/plate-raster.wasm'));
const w = Number(process.argv[2] ?? 1200), layout = w === 1200 ? 'wide' : 'square';
const order = JSON.parse(fs.readFileSync('build/native/order.json', 'utf8'));
// resvg's PNG, decoded: RGB rows with the Sub filter.
function decode(png, w) {
  const parts = [];
  for (let i = 8; i < png.length;) {
    const n = png.readUInt32BE(i);
    if (png.toString('latin1', i + 4, i + 8) === 'IDAT') parts.push(png.subarray(i + 8, i + 8 + n));
    i += 12 + n;
  }
  const raw = zlib.inflateSync(Buffer.concat(parts)), row = w * 3 + 1, h = raw.length / row, out = Buffer.alloc(w * h * 3);
  for (let y = 0; y < h; y++) for (let x = 0; x < w * 3; x++) {
    const v = raw[y * row + 1 + x];
    out[y * w * 3 + x] = v + (raw[y * row] === 1 && x >= 3 ? out[y * w * 3 + x - 3] : 0);
  }
  return out;
}
/** The PNG's own pixels, by its palette. */
function unpack(png, w) {
  let colors, data;
  for (let i = 8; i < png.length;) {
    const n = png.readUInt32BE(i), kind = png.toString('latin1', i + 4, i + 8), body = png.subarray(i + 8, i + 8 + n);
    if (zlib.crc32(png.subarray(i + 4, i + 8 + n)) !== png.readUInt32BE(i + 8 + n)) throw new Error('bad CRC');
    if (kind === 'PLTE') colors = body;
    if (kind === 'IDAT') data = zlib.inflateSync(body); // checks the Adler sum
    i += 12 + n;
  }
  const h = data.length / (w + 1), out = Buffer.alloc(w * h * 4, 255);
  for (let y = 0, o = 0; y < h; y++) for (let x = 1; x <= w; x++, o += 4) colors.copy(out, o, data[y * (w + 1) + x] * 3, data[y * (w + 1) + x] * 3 + 3);
  return out;
}
const failed = {};
for (const style of ['riso', 'engraved']) for (const opt of style === 'riso' ? [{ grain: false }, { exact: true }, { exact: true, png: true }] : [{}, { png: true }]) {
  const rows = [];
  for (const id of order) {
    const json = fs.readFileSync(`build/native/recipes/${id}.json`, 'utf8');
    let svg = plate.svg(json, { style, layout });
    if (opt.grain === false) svg = svg.replace(/ filter="[^"]*"/g, '');
    old.draw(svg, w);
    const a = decode(Buffer.from(old.png()), w);
    let b;
    try { b = fast.draw(plate.scene(json, { style, layout }), w, opt); if (opt.png) b = unpack(Buffer.from(fast.png()), w); } catch (e) { (failed[e.message] ??= []).push(id); continue; }
    let sum = 0, off = 0, lit = 0, ground = 0;
    for (let i = 0, j = 0; i < a.length; i += 3, j += 4) {
      const d = Math.max(Math.abs(a[i] - b[j]), Math.abs(a[i + 1] - b[j + 1]), Math.abs(a[i + 2] - b[j + 2]));
      if (a[i] | b[j] | a[i + 1] | b[j + 1]) lit++;
      else if (b[j + 2] !== a[i + 2]) ground++;
      sum += d; if (d > 25) off++;
    }
    if (ground) (failed['ground off'] ??= []).push(id);
    rows.push([sum / lit / 2.55, off / lit * 100, id]);
  }
  rows.sort((x, y) => x[0] - y[0]);
  const m = rows[rows.length >> 1], z = rows.at(-1);
  if (m) console.log(style, JSON.stringify(opt), `${rows.length} drinks: median error ${m[0].toFixed(2)}%, over 10% off ${m[1].toFixed(2)}% of drawn pixels; worst ${z[2]} ${z[0].toFixed(2)}% / ${z[1].toFixed(2)}%`);
}
for (const k in failed) console.log(k, failed[k].length, failed[k].slice(0, 4).join(' '));
