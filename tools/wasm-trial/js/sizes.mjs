import fs from 'node:fs';
import zlib from 'node:zlib';
const kb = (n) => (n / 1024).toFixed(0).padStart(7) + ' KB';
for (const f of process.argv.slice(2)) {
  const b = fs.readFileSync(f);
  console.log(f.padEnd(30), 'raw', kb(b.length), ' gzip', kb(zlib.gzipSync(b, { level: 9 }).length), ' brotli', kb(zlib.brotliCompressSync(b).length));
}
