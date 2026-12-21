// node worker/bench.mjs: the Worker in Cloudflare's own runtime (workerd, on this machine:
// nothing is deployed), requests timed from outside. workerd gives no CPU times; js/fast-bench.mjs
// has those.
import fs from 'node:fs';
import { unstable_startWorker } from 'wrangler';
const worker = await unstable_startWorker({ config: 'worker/wrangler.jsonc', dev: { logLevel: 'error', watch: false } });
await worker.ready;
const read = (id) => fs.readFileSync(`build/native/recipes/${id}.json`, 'utf8');
const ids = ['iba.negroni', 'iba.last-word', 'common.kentucky-mule', 'iba.french-75', 'iba.zombie'];
for (const [name, query] of [['1200x630 riso', 'w=1200'], ['1200x630 engraved', 'w=1200&style=engraved'], ['180', 'w=180'], ['32', 'w=32'], ['svg', '']]) {
  const times = [];
  for (let k = 0; k < 4; k++) for (const id of ids) {
    const t = performance.now(), r = await worker.fetch('http://x/?' + query, { method: 'POST', body: read(id) });
    const body = Buffer.from(await r.arrayBuffer());
    times.push(performance.now() - t);
    if (r.status !== 200) throw new Error(body.toString());
    if (k === 0 && id === ids[0]) fs.writeFileSync(`build/worker-${name.replace(/\W+/g, '-')}`, body);
  }
  times.sort((a, b) => a - b);
  console.log(name.padEnd(18), 'median', times[10].toFixed(1), 'ms, slowest', times.at(-1).toFixed(1), 'ms (with the local round trip)');
}
await worker.dispose();
