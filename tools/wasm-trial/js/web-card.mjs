// node js/web-card.mjs: the trimmed web card for a few drinks, both styles, into build/web-card.png.
import fs from 'node:fs';
import { open } from './browser.mjs';
import { instantiate } from './plate.mjs';
const plate = instantiate(new WebAssembly.Module(fs.readFileSync('build/embedded.wasm')));
const order = JSON.parse(fs.readFileSync('build/native/order.json', 'utf8'));
let html = '', n = 0;
for (const style of ['riso', 'engraved']) for (const d of ['cosmopolitan', 'mojito', 'old-fashioned', 'french-75']) {
  const id = 'iba.' + d;
  html += '<div>' + plate.svg(fs.readFileSync(`build/native/recipes/${id}.json`, 'utf8'), { style, layout: 'web', number: order.indexOf(id) + 1, id: ++n }) + '</div>';
}
const { browser, page } = await open('chrome', { width: 1300, height: 900 });
await page.evaluate((h) => { document.body.innerHTML = '<div id=d style="display:grid;grid-template-columns:repeat(4,300px);gap:16px;padding:16px;background:#444;align-items:end;width:1248px">' + h + '</div>'; }, html);
await page.locator('#d').screenshot({ path: 'build/web-card.png' });
await browser.close();
