// Puts real shares on a local Worker, to look at the share pages (`npm run seed`): the app writes
// the uploads (`SharingTests.writeShareSeeds`), this sends them and prints their pages.
//   node dev/seed.ts [http://localhost:8787]
import { execFileSync } from "node:child_process";
import { mkdirSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const base = process.argv[2] ?? "http://localhost:8787";
if (new URL(base).hostname.endsWith("lastwordbar.app") || base.includes("workers.dev")) {
  throw new Error("shares are permanent: seed a local Worker, not the live one");
}
const repo = join(import.meta.dirname, "../../..");
const folder = join(repo, "artifacts/share-seeds");
mkdirSync(folder, { recursive: true });
if (readdirSync(folder).length === 0) {
  console.log("writing the uploads (scripts/test --fast)…");
  execFileSync(join(repo, "scripts/test"), ["--fast", "--only", "AppFeaturesTests/SharingTests"], { stdio: "ignore" });
}
for (const file of readdirSync(folder).filter((f) => f.endsWith(".json"))) {
  const upload = JSON.parse(readFileSync(join(folder, file), "utf8"));
  const variants: [string, unknown][] = [[file.replace(".json", ""), upload]];
  if (upload.preview.recipes) {
    // What apps before #215 send: a book without its recipes' text.
    const { recipes: _, ...preview } = upload.preview;
    variants.push(["book-names-only", { ...upload, preview }]);
  }
  for (const [name, body] of variants) {
    const response = await fetch(`${base}/api/shares`, { method: "POST", body: JSON.stringify(body) });
    if (!response.ok) throw new Error(`${name}: ${response.status} ${await response.text()}`);
    const { id } = (await response.json()) as { id: string };
    console.log(`${name.padEnd(16)} ${base}/r/${id}`);
  }
}
