// Wraps raster/: SVG text to PNG bytes, from a compiled WebAssembly.Module. No imports needed.
export function rasterizer(module) {
  const x = new WebAssembly.Instance(module, {}).exports;
  const encoder = new TextEncoder();
  return {
    memory: x.memory, exports: x,
    draw(svg, width, ground = 0x000000) {
      const bytes = encoder.encode(svg), p = x.raster_alloc(bytes.length);
      new Uint8Array(x.memory.buffer, p, bytes.length).set(bytes);
      if (!x.raster_draw(p, bytes.length, width, ground)) throw new Error('raster: could not read the SVG');
    },
    png(opaque = true) {
      const p = x.raster_png(opaque ? 1 : 0);
      return new Uint8Array(x.memory.buffer, p, x.raster_length()).slice();
    },
  };
}
