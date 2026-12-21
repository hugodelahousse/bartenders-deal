// Opens headless Chrome or WebKit (Safari's engine) on a page with no server: every request is
// answered from disk.
import fs from 'node:fs';
import { chromium, webkit } from 'playwright';

const root = new URL('../', import.meta.url);
const fonts = new URL('../../../Packages/CocktailPlates/Sources/CocktailPlates/Resources/Fonts/', import.meta.url);
const FACES = [
  ['IBM Plex Mono', 400, 'normal', 'IBMPlexMono-400'],
  ['Cormorant Garamond', 500, 'italic', 'CormorantGaramond-500italic'],
  ['Big Shoulders Display', 800, 'normal', 'BigShouldersDisplay-800'],
];
const RANGE = {
  latin: '',
  'latin-ext': 'unicode-range:U+0100-02BA,U+1E00-1E9F,U+20A0-20C0,U+2113,U+2116;',
};
export const fontCSS = FACES.flatMap(([family, weight, style, file]) =>
  ['latin', 'latin-ext'].map((set) =>
    '@font-face{font-family:"' + family + '";font-weight:' + weight + ';font-style:' + style + ';' +
    RANGE[set] + 'src:url(/fonts/' + file + '-' + set + '.woff2) format("woff2")}')).join('');
const TYPES = {
  html: 'text/html', mjs: 'text/javascript', wasm: 'application/wasm', woff2: 'font/woff2',
  json: 'application/json', png: 'image/png', svg: 'image/svg+xml',
};
const PAGE = '<!doctype html><meta charset=utf-8><style>' + fontCSS +
  'body{margin:0;background:#000}svg,img{display:block}</style>';

export async function open(name, { scale = 2, width = 1000, height = 1400 } = {}) {
  const browser = name === 'chrome'
    ? await chromium.launch({ channel: 'chrome', args: ['--enable-gpu', '--use-angle=metal'] })
    : await webkit.launch();
  const context = await browser.newContext({ deviceScaleFactor: scale, viewport: { width, height } });
  const page = await context.newPage();
  page.on('pageerror', (e) => console.error(name, e.message));
  await page.route('**/*', (route) => {
    const path = new URL(route.request().url()).pathname;
    if (path === '/') return route.fulfill({ contentType: 'text/html', body: PAGE });
    const file = path.startsWith('/fonts/') ? new URL(path.slice(7), fonts) : new URL('.' + path, root);
    if (!fs.existsSync(file)) return route.fulfill({ status: 404, body: '' });
    const type = TYPES[path.split('.').pop()] ?? 'text/plain';
    return route.fulfill({ contentType: type, body: fs.readFileSync(file) });
  });
  await page.goto('http://trial.test/');
  await page.evaluate(() => Promise.all([...document.fonts].map((f) => f.load())));
  return { browser, page, version: browser.version() };
}
