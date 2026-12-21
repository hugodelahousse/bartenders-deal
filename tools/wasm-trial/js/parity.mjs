// node js/parity.mjs <module.wasm>: every seed drink, both styles, four layouts, against
// the SVG the native renderer writes (native/, into build/native).
import fs from 'node:fs';
import { instantiate } from './plate.mjs';
const plate = instantiate(new WebAssembly.Module(fs.readFileSync(process.argv[2])));
const dir = 'build/native/', order = JSON.parse(fs.readFileSync(dir + 'order.json', 'utf8'));
let same = 0, near = 0, worst = 0;
const bad = [];
const NUM = /-?\d+\.\d+|-?\d+/g;
order.forEach((id, i) => {
  const json = fs.readFileSync(`${dir}recipes/${id}.json`, 'utf8');
  for (const style of ['engraved', 'riso']) for (const layout of ['card', 'list', 'square', 'paper']) {
    const name = `${id}.${style}.${layout}`;
    const want = fs.readFileSync(`${dir}svg/${name}.svg`, 'utf8');
    const got = plate.svg(json, { style, layout, number: i + 1, raw: true });
    if (got === want) { same++; continue; }
    const shape = (s) => s.replace(NUM, '#');
    if (shape(got) !== shape(want)) { bad.push(name); continue; }
    const a = got.match(NUM), b = want.match(NUM);
    let d = 0;
    a.forEach((v, k) => { d = Math.max(d, Math.abs(v - b[k])); });
    if (d > 0.0101) bad.push(`${name} off by ${d.toFixed(3)}`); else { near++; worst = Math.max(worst, d); }
  }
});
console.log(`${order.length} drinks: ${same} identical, ${near} differ only in rounding (max ${worst.toFixed(3)} units), ${bad.length} differ`);
console.log(bad.slice(0, 20).join('\n'));
