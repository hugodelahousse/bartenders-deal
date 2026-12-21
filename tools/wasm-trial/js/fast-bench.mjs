// node js/fast-bench.mjs: recipe to 1200x630 PNG with the direct rasteriser. Warm times per part
// over every built-in drink, then a Worker's view: CPU of the first requests in a fresh process
// after `n` drawings at startup.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import { instantiate } from './plate.mjs';
import { fastRasterizer } from './fast.mjs';
const load = (f) => new WebAssembly.Module(fs.readFileSync(f));
const order = JSON.parse(fs.readFileSync('build/native/order.json', 'utf8'));
const all = order.map((id) => fs.readFileSync(`build/native/recipes/${id}.json`, 'utf8'));
const q = (xs, p) => xs.toSorted((a, b) => a - b)[Math.min(xs.length - 1, Math.floor(p * xs.length))];
const cpu = (f) => { const c = process.cpuUsage(); f(); const d = process.cpuUsage(c); return (d.user + d.system) / 1000; };
const make = () => [instantiate(load('build/embedded.wasm')), fastRasterizer(load('build/plate-raster.wasm'))];
const size = Number(process.env.W ?? 1200), layout = size === 1200 ? 'wide' : 'square';
if (process.argv[2] === '--one') {
  const n = Number(process.argv[3]), style = process.argv[4];
  let p, r;
  const draw = (j, s) => { r.draw(p.scene(j, { style: s, layout }), size); r.png(); };
  const startup = cpu(() => { [p, r] = make(); for (let i = 0; i < n; i++) draw(all[(i * 37) % all.length], i % 2 ? 'riso' : 'engraved'); });
  console.log(JSON.stringify([startup, ...[5, 58, 64, 100, 130, 20].map((i) => cpu(() => draw(all[i], style)))]));
} else {
  const [p, r] = make();
  for (const style of ['riso', 'engraved']) for (const grain of style === 'riso' ? [true, false] : [true]) {
    const t = { scene: [], draw: [], png: [], all: [] }, bytes = [];
    for (let round = 0; round < 4; round++) all.forEach((json, i) => {
      const a = performance.now(), words = p.scene(json, { style, layout });
      const b = performance.now(); r.draw(words, size, { grain });
      const c = performance.now(), png = r.png(), d = performance.now();
      if (round === 0) return;
      const put = (k, v) => { t[k][i] = Math.min(t[k][i] ?? 1e9, v); };
      put('scene', b - a); put('draw', c - b); put('png', d - c); put('all', d - a); bytes[i] = png.length;
    });
    const show = (k) => `${k} ${q(t[k], 0.5).toFixed(1)}/${q(t[k], 0.9).toFixed(1)}/${q(t[k], 1).toFixed(1)}`;
    console.log(style.padEnd(9), grain ? '        ' : 'no grain', 'median/p90/worst ms:', ['scene', 'draw', 'png', 'all'].map(show).join('  '), ` over 10 ms: ${t.all.filter((v) => v > 10).length}  ${(q(bytes, 0.5) / 1024).toFixed(0)} KB, max ${(q(bytes, 1) / 1024).toFixed(0)}  slowest ${order[t.all.indexOf(Math.max(...t.all))]}`);
  }
  console.log('memory', p.memory.buffer.byteLength / 2 ** 20, '+', r.memory.buffer.byteLength / 2 ** 20, 'MB');
  for (const style of ['riso', 'engraved']) for (const n of [0, 2, 10, 20, 40]) {
    const runs = Array.from({ length: 9 }, () => JSON.parse(spawnSync(process.execPath, [fileURLToPath(import.meta.url), '--one', n, style], { encoding: 'utf8' }).stdout));
    const m = runs[0].map((_, i) => q(runs.map((x) => x[i]), 0.5).toFixed(1).padStart(5));
    console.log(style.padEnd(9), `${n} drawn at startup`.padEnd(20), 'startup', m[0], ' requests', m.slice(1).join(' '));
  }
}
