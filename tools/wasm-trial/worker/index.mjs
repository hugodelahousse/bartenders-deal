import plateModule from '../build/embedded.wasm';
import rasterModule from '../build/plate-raster.wasm';
import { instantiate } from '../js/plate.mjs';
import { fastRasterizer } from '../js/fast.mjs';
import cosmopolitan from '../build/native/recipes/iba.cosmopolitan.json';
import mojito from '../build/native/recipes/iba.mojito.json';
import julep from '../build/native/recipes/iba.mint-julep.json';
import manhattan from '../build/native/recipes/iba.manhattan.json';
import sour from '../build/native/recipes/iba.whiskey-sour.json';
import { warm } from './warm.mjs';

const recipes = [cosmopolitan, mojito, julep, manhattan, sour].map((r) => JSON.stringify(r));
const plate = instantiate(plateModule), raster = fastRasterizer(rasterModule);
function draw(json, style, width) {
  raster.draw(plate.scene(json, { style, layout: width === 1200 ? 'wide' : 'square' }), width);
  return raster.png();
}
warm(draw, recipes);

export default {
  async fetch(request) {
    const url = new URL(request.url);
    const style = url.searchParams.get('style') ?? 'riso';
    const width = Number(url.searchParams.get('w') ?? 0);
    const json = request.method === 'POST' ? await request.text() : recipes[0];
    if (!width) return new Response(plate.svg(json, { style, layout: 'square' }), { headers: { 'content-type': 'image/svg+xml' } });
    if (![32, 180, 1200].includes(width)) return new Response('w: 32, 180 or 1200', { status: 400 });
    return new Response(draw(json, style, width), { headers: { 'content-type': 'image/png' } });
  },
};
