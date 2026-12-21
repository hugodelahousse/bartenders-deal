// Loads the module and draws. Works in the browser, Node and a Worker: give it a compiled
// WebAssembly.Module. The renderer needs almost nothing from the system, so the WASI calls the
// Swift runtime links against are stubs (time, randomness for hashing, stderr).
const ENOSYS = 52, EBADF = 8;

/** What SVGWriter should do for browsers, and phase 2 would do in Swift:
 * - the grain's box is the shape's outline without its stroke, which cuts half the rim off;
 * - the grain only uses alpha, so converting to linear colour and back just tints dark greys;
 * - on a clear ground the stem has to fade out, not have the ground painted over it;
 * - the fade's id is the same in every drawing. */
export function forWeb(svg, id = 'cp') {
  svg = svg.replace(/(<filter id="[^"]*g") x="0" y="0" width="100%" height="100%"/,
    '$1 x="-3%" y="-3%" width="106%" height="106%" color-interpolation-filters="sRGB"');
  const fade = svg.match(/<linearGradient id="fade".*?<\/linearGradient>/)?.[0];
  if (!fade) return svg;
  const [, , top, , height] = svg.match(/viewBox="(\S+) (\S+) (\S+) (\S+)"/).map(Number);
  const x = svg.match(/viewBox="(\S+) \S+ (\S+)/);
  const clear = !/^<svg[^>]*><defs>.*?<\/defs><rect/.test(svg);
  if (!clear) return svg.replace('id="fade"', `id="${id}f"`).replace('url(#fade)', `url(#${id}f)`);
  const box = (y, h, fill) => `<rect x="${x[1]}" y="${y}" width="${x[2]}" height="${h}" fill="${fill}"/>`;
  const mask = fade.replace('id="fade"', `id="${id}f"`)
    .replace(/<stop.*<\/linearGradient>/, '<stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#000"/></linearGradient>') +
    `<mask id="${id}m" maskUnits="userSpaceOnUse" x="${x[1]}" y="${top}" width="${x[2]}" height="${height}">` +
    box(top, height, `url(#${id}f)`) + '</mask>';
  return svg.replace(fade, mask).replace('</defs>', `</defs><g mask="url(#${id}m)">`)
    .replace(/<rect [^>]*fill="url\(#fade\)"\/><\/svg>$/, '</g></svg>');
}

export function instantiate(module) {
  let memory;
  const view = () => new DataView(memory.buffer);
  const own = {
    proc_exit(code) { throw new Error('exit ' + code); },
    random_get(p, n) {
      // Not from crypto: a Worker can't draw randomness while it starts, and hashing seeds don't
      // need it here.
      const b = new Uint8Array(memory.buffer, p, n);
      for (let i = 0; i < n; i++) b[i] = (i * 197 + 41) & 255;
      return 0;
    },
    clock_time_get(id, precision, p) {
      view().setBigUint64(p, BigInt(Date.now()) * 1000000n, true);
      return 0;
    },
    environ_sizes_get(a, b) { view().setUint32(a, 0, true); view().setUint32(b, 0, true); return 0; },
    environ_get: () => 0,
    args_sizes_get(a, b) { view().setUint32(a, 0, true); view().setUint32(b, 0, true); return 0; },
    args_get: () => 0,
    fd_prestat_get: () => EBADF,
    fd_write(fd, iovs, n, written) {
      let total = 0, text = '';
      for (let i = 0; i < n; i++) {
        const p = view().getUint32(iovs + 8 * i, true), len = view().getUint32(iovs + 8 * i + 4, true);
        text += new TextDecoder().decode(new Uint8Array(memory.buffer, p, len));
        total += len;
      }
      view().setUint32(written, total, true);
      if (text.trim()) console.error(text);
      return 0;
    },
  };
  const imports = {};
  for (const { module: m, name } of WebAssembly.Module.imports(module)) {
    (imports[m] ??= {})[name] = own[name] ?? (() => ENOSYS);
  }
  const { exports: x } = new WebAssembly.Instance(module, imports);
  memory = x.memory;
  x._initialize?.();
  const encoder = new TextEncoder(), decoder = new TextDecoder();
  const styles = { engraved: 0, riso: 1 };
  const layouts = { card: [0, 1], list: [1, 2], square: [2, 1], paper: [0, 0], wide: [3, 1], web: [4, 1] };
  return {
    memory, exports: x,
    /** The drawing as a display list for `fastRasterizer`, until the next call. */
    scene(json, { style = 'riso', layout = 'card', number = 0 } = {}) {
      const bytes = encoder.encode(json), p = x.plate_alloc(bytes.length);
      new Uint8Array(memory.buffer, p, bytes.length).set(bytes);
      const r = x.plate_scene(p, bytes.length, number, styles[style], ...layouts[layout]);
      x.plate_free(p);
      if (!r) throw new Error('plate_scene: could not read the drink');
      return new Uint32Array(memory.buffer, r, x.plate_scene_length());
    },
    /** json: a RecipeKit recipe. Returns the SVG text, `raw` as
     * SVGWriter writes it. */
    svg(json, { style = 'riso', layout = 'card', number = 0, id = 0, raw = false } = {}) {
      const bytes = encoder.encode(json), p = x.plate_alloc(bytes.length);
      new Uint8Array(memory.buffer, p, bytes.length).set(bytes);
      const r = x.plate_svg(p, bytes.length, number, styles[style], ...layouts[layout], id);
      x.plate_free(p);
      const out = r && decoder.decode(new Uint8Array(memory.buffer, r, x.plate_length()));
      if (!r) throw new Error('plate_svg: could not read the drink');
      return raw ? out : forWeb(out, id ? 'cp' + id : 'cp');
    },
  };
}
