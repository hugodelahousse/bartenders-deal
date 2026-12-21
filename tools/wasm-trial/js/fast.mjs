// Recipe to PNG without SVG: Swift's display list goes straight into the rasteriser's memory.
export function fastRasterizer(module) {
  const x = new WebAssembly.Instance(module, {}).exports;
  const bytes = (p, n) => new Uint8Array(x.memory.buffer, p, n);
  return {
    memory: x.memory,
    /** words: a Uint32Array from `plate.scene`. Returns premultiplied RGBA, until the next call. */
    draw(words, width, { grain = true, exact = false } = {}) {
      const at = x.raster_alloc(words.length); // may move the memory's buffer
      new Uint32Array(x.memory.buffer, at, words.length).set(words);
      const p = x.raster_draw(width, (grain ? 0 : 1) | (exact ? 2 : 0));
      if (!p) throw new Error('raster: ' + new TextDecoder().decode(bytes(x.raster_error(), x.raster_error_length())));
      return bytes(p, width * x.raster_height() * 4);
    },
    png() { const p = x.raster_png(); return bytes(p, x.raster_length()).slice(); },
  };
}
