// node worker/bench.mjs: CPU per request of what the Worker does, in Node's V8 (wrangler dev
// reports no CPU time): medians over fresh processes, with and without drawing once at startup.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import { instantiate } from '../js/plate.mjs';
import { rasterizer } from '../js/raster.mjs';
import { warm } from './warm.mjs';
const read = (id) => fs.readFileSync(`build/native/recipes/iba.${id}.json`, 'utf8');
const JOBS = { 'svg riso': ['riso', 0], 'svg engraved': ['engraved', 0], 'favicon 32 riso': ['riso', 32], 'touch icon 180 riso': ['riso', 180], 'preview 1200x630 riso': ['riso', 1200], 'preview 1200x630 engraved': ['engraved', 1200] };
const median = (xs) => xs.sort((a, b) => a - b)[xs.length >> 1];
const cpu = (f) => { const c = process.cpuUsage(), t = performance.now(); f(); const d = process.cpuUsage(c); return [performance.now() - t, (d.user + d.system) / 1000]; };
if (process.argv[2] === '--one') {
  const [, , , job, warmUp] = process.argv, [style, width] = JOBS[job];
  const a = fs.readFileSync('build/embedded.wasm'), b = fs.readFileSync('build/raster-plain.wasm');
  let plate, raster;
  const [startup] = cpu(() => {
    plate = instantiate(new WebAssembly.Module(a)); raster = rasterizer(new WebAssembly.Module(b));
    if (warmUp === 'warm') warm(plate, raster, read('cosmopolitan'));
  });
  const request = (id) => cpu(() => {
    const svg = plate.svg(read(id), { style, layout: width === 1200 ? 'wide' : 'square' });
    if (width) { raster.draw(svg, width); raster.png(); }
  })[0];
  const first = request('old-fashioned'), second = request('mojito');
  for (let i = 0; i < 40; i++) request('negroni');
  console.log(JSON.stringify({ startup, first, second, later: median(Array.from({ length: 20 }, () => request('mojito'))) }));
} else {
  for (const w of ['cold', 'warm']) for (const job of Object.keys(JOBS)) {
    const runs = Array.from({ length: 9 }, () => {
      const r = spawnSync(process.execPath, [fileURLToPath(import.meta.url), '--one', job, w], { encoding: 'utf8' });
      if (r.status) throw new Error(r.stderr);
      return JSON.parse(r.stdout);
    });
    const m = (k) => median(runs.map((r) => r[k])).toFixed(1).padStart(6);
    console.log(`${w === 'warm' ? 'drawn at startup' : 'no warm-up      '} ${job.padEnd(26)} startup ${m('startup')}  first ${m('first')}  second ${m('second')}  later ${m('later')} ms`);
  }
}
