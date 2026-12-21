import plateModule from '../build/embedded.wasm';
import rasterModule from '../build/raster-plain.wasm';
import { instantiate } from '../js/plate.mjs';
import { rasterizer } from '../js/raster.mjs';
import recipe from '../build/native/recipes/iba.cosmopolitan.json';
import { warm } from './warm.mjs';

const json = JSON.stringify(recipe);
const plate = instantiate(plateModule), raster = rasterizer(rasterModule);
// Startup has its own allowance, so V8's first compile of the drawing code lands here and not on
// a visitor's request.
warm(plate, raster, json);

export default {
  async fetch(request) {
    const url = new URL(request.url);
    const style = url.searchParams.get('style') ?? 'riso';
    const width = Number(url.searchParams.get('w') ?? 0);
    const body = request.method === 'POST' ? await request.text() : json;
    const svg = plate.svg(body, { style, layout: width === 1200 ? 'wide' : 'square' });
    if (!width) return new Response(svg, { headers: { 'content-type': 'image/svg+xml' } });
    raster.draw(svg, width);
    return new Response(raster.png(), { headers: { 'content-type': 'image/png' } });
  },
};
