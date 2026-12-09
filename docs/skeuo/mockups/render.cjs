// Render mockup pages to PNG at iPhone 17 Pro size (402x874 pt, @3x) with the installed Chrome.
// Pages may set their own size with <meta name="size" content="WxH"> (sheets, comparisons).
const path = require("path"), fs = require("fs");
const { chromium } = require(process.env.PW_CORE);
(async () => {
  const browser = await chromium.launch({ channel: "chrome", args: ["--allow-file-access-from-files"] });
  for (const f of process.argv.slice(2)) {
    const file = path.resolve(f), html = fs.readFileSync(file, "utf8");
    const m = html.match(/name="size" content="(\d+)x(\d+)"/);
    const [w, h] = m ? [+m[1], +m[2]] : [402, 874];
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 3 });
    await page.goto("file://" + file);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(300);
    const out = path.join(path.dirname(file), "..", path.basename(file, ".html") + ".jpg");
    await page.screenshot({ path: out, type: "jpeg", quality: 86 });
    await page.close();
    console.log("rendered", path.relative(process.cwd(), out), `${w}x${h} @3x`);
  }
  await browser.close();
})();
