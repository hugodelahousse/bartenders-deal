// node js/bench.mjs <module.wasm>...: cold start and per-drawing times in Node's V8 (the engine
// Workers run). Cold numbers are medians over fresh processes, like deploy-progress's bench.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import { instantiate } from './plate.mjs';

const recipe = fs.readFileSync(new URL('../build/native/recipes/iba.cosmopolitan.json', import.meta.url), 'utf8');
const other = fs.readFileSync(new URL('../build/native/recipes/iba.mojito.json', import.meta.url), 'utf8');
const ms = (f) => { const t = performance.now(); const r = f(); return [performance.now() - t, r]; };
const median = (xs) => xs.sort((a, b) => a - b)[xs.length >> 1];

if (process.argv[2] === '--cold') {
  const bytes = fs.readFileSync(process.argv[3]);
  const [compile, module] = ms(() => new WebAssembly.Module(bytes));
  const [start, plate] = ms(() => instantiate(module));
  const [first] = ms(() => plate.svg(recipe, { style: process.argv[4] }));
  const [second] = ms(() => plate.svg(other, { style: process.argv[4] }));
  console.log(JSON.stringify({ compile, start, first, second, memory: plate.memory.buffer.byteLength / 2 ** 20 }));
} else {
  for (const file of process.argv.slice(2)) for (const style of ['engraved', 'riso']) {
    const runs = Array.from({ length: 9 }, () => {
      const r = spawnSync(process.execPath, [fileURLToPath(import.meta.url), '--cold', file, style], { encoding: 'utf8' });
      if (r.status !== 0) throw new Error(r.stderr);
      return JSON.parse(r.stdout);
    });
    const m = (k) => median(runs.map((r) => r[k])).toFixed(1);
    const plate = instantiate(new WebAssembly.Module(fs.readFileSync(file)));
    for (let i = 0; i < 300; i++) plate.svg(recipe, { style });
    const [t] = ms(() => { for (let i = 0; i < 300; i++) plate.svg(recipe, { style }); });
    console.log(`${file.padEnd(24)} ${style.padEnd(9)} compile ${m('compile')}  start ${m('start')}  first ${m('first')}  next drink ${m('second')}  warm ${(t / 300).toFixed(2)} ms  memory ${m('memory')} MB`);
  }
}
