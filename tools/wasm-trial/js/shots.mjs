// node js/shots.mjs: the module's SVG for a few drinks in each browser, into build/shots.
import fs from 'node:fs';
import { open } from './browser.mjs';
import { instantiate } from './plate.mjs';

const plate = instantiate(new WebAssembly.Module(fs.readFileSync('build/embedded.wasm')));
const order = JSON.parse(fs.readFileSync('build/native/order.json', 'utf8'));
const drinks = ['cosmopolitan', 'old-fashioned', 'mojito', 'irish-coffee', 'mint-julep', 'negroni', 'french-75'];
fs.mkdirSync('build/shots', { recursive: true });
for (const name of ['chrome', 'webkit']) {
  const { browser, page, version } = await open(name);
  console.log(name, version);
  for (const drink of drinks) for (const style of ['engraved', 'riso'])
    for (const layout of ['card', 'list', 'square', 'paper']) {
      const id = 'iba.' + drink;
      const recipe = fs.readFileSync('build/native/recipes/' + id + '.json', 'utf8');
      const svg = plate.svg(recipe, { style, layout, number: order.indexOf(id) + 1 });
      await page.evaluate((s) => {
        document.body.innerHTML = '<div id=d style="width:450px">' + s + '</div>';
      }, svg);
      const path = ['build/shots/' + id, style, layout, name, 'png'].join('.');
      await page.locator('#d').screenshot({ path });
    }
  await browser.close();
}
