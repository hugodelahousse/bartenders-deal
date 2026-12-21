// node js/hot.mjs <dir>: self time per function of the .cpuprofile in <dir>.
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
const dir = process.argv[2], p = JSON.parse(fs.readFileSync(dir + '/' + fs.readdirSync(dir)[0], 'utf8'));
const byId = new Map(p.nodes.map((n) => [n.id, n.callFrame.functionName || '(anonymous)'])), self = new Map();
p.samples.forEach((id, i) => { const n = byId.get(id); self.set(n, (self.get(n) ?? 0) + p.timeDeltas[i]); });
self.delete('(idle)'); self.delete('(program)');
const total = [...self.values()].reduce((a, b) => a + b);
const top = [...self].sort((a, b) => b[1] - a[1]).slice(0, 14);
const swift = os.homedir() + '/.swift-wasm/toolchain/usr/bin/swift-demangle';
const names = execFileSync(swift, ['--simplified', ...top.map(([n]) => n)], { encoding: 'utf8' }).trim().split('\n').map((l) => l.replace(/^.* ---> /, ''));
top.forEach(([, t], i) => console.log((100 * t / total).toFixed(1).padStart(5) + '%  ' + names[i].slice(0, 130)));
