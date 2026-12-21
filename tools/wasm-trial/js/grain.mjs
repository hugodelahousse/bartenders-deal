// node js/grain.mjs [chrome|webkit]: what the riso grain costs a page. One drink and twenty (the
// app's list framing, 180x240 pt at 2x). Frame timers miss raster work, which runs off the main
// thread, so each number is a forced repaint followed by a screenshot (which waits for finished
// pixels), minus the same on a page of plain boxes.
import fs from 'node:fs';
import { open } from './browser.mjs';

const ids = JSON.parse(fs.readFileSync('build/native/order.json', 'utf8'))
  .filter((d) => d.startsWith('iba.')).slice(0, 20);
const recipes = ids.map((id) => fs.readFileSync('build/native/recipes/' + id + '.json', 'utf8'));
const median = (xs) => xs.sort((a, b) => a - b)[xs.length >> 1];
const CASES = [
  ['riso', 'inline, grain'], ['riso', 'inline, no grain'], ['riso', 'svg images, grain'],
  ['engraved', 'inline'],
];

for (const name of process.argv[2] ? [process.argv[2]] : ['chrome', 'webkit']) {
  const { browser, page, version } = await open(name, { width: 780, height: 1260 });
  const load = await page.evaluate(async () => {
    const { instantiate } = await import('/js/plate.mjs');
    const bytes = await (await fetch('/build/embedded.wasm')).arrayBuffer();
    const t0 = performance.now();
    const module = await WebAssembly.compile(bytes);
    const t1 = performance.now();
    window.plate = instantiate(module);
    return [t1 - t0, performance.now() - t1];
  });
  const draw = await page.evaluate((r) => r.map((json, i) => {
    const t = performance.now();
    plate.svg(json, { layout: 'list', id: i + 1 });
    return performance.now() - t;
  }), recipes);
  console.log(`${name} ${version}: compile ${load[0].toFixed(1)} ms, start ${load[1].toFixed(1)} ms, ` +
    `first drink ${draw[0].toFixed(1)} ms, 20 different drinks ${draw.reduce((a, b) => a + b).toFixed(0)} ms`);

  const cost = async (count, style, mode) => {
    await page.evaluate(async ({ recipes, count, style, mode }) => {
      const cells = recipes.slice(0, count).map((r, i) => {
        if (!mode) return '<div style="background:#234;height:240px"></div>';
        let s = plate.svg(r, { style, layout: 'list', id: i + 1 });
        if (mode.includes('no grain')) s = s.replace(/ filter="[^"]*"/g, '');
        if (!mode.startsWith('svg')) return '<div>' + s + '</div>';
        return '<img width=180 height=240 src="data:image/svg+xml,' + encodeURIComponent(s) + '">';
      });
      document.body.innerHTML = '<div id=g style="display:grid;grid-template-columns:repeat(4,180px);gap:12px">' + cells.join('') + '</div>';
      await Promise.all([...document.images].map((i) => i.complete || new Promise((r) => { i.onload = i.onerror = r; })));
    }, { recipes, count, style, mode });
    const t = [];
    for (let i = 0; i < 11; i++) {
      // A new size each time, so nothing rastered before can be reused.
      await page.evaluate((w) => { document.getElementById('g').style.gridTemplateColumns = `repeat(4,${w}px)`; for (const i of document.images) i.width = w; }, 170 + i);
      const a = performance.now();
      await page.screenshot();
      t.push(performance.now() - a);
    }
    return median(t);
  };
  for (const count of [1, 20]) {
    const base = await cost(count, '', '');
    for (const [style, mode] of CASES) {
      const ms = await cost(count, style, mode);
      console.log(`  ${String(count).padStart(2)} ${style.padEnd(8)} ${mode.padEnd(18)} ${(ms - base).toFixed(0).padStart(5)} ms to paint`);
    }
  }
  await browser.close();
}
