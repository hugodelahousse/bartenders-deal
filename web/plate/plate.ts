// The app's drink drawings on the web. `plate.wasm` is the app's own renderer, built by
// scripts/plate-wasm; this loads it. No browser-, Worker- or Node-only APIs: hand it a compiled
// module, however the place it runs gets one.
//
//   const plate = loadPlate(await WebAssembly.compileStreaming(fetch("plate.wasm")));
//   element.innerHTML = plate.svg(recipe, { layout: "square", ground: "clear", id: 1 });

export interface PlateOptions {
  /** The app's two print styles. */
  style?: "riso" | "engraved";
  /** `card`: the whole plate, with its title. The others are the drink alone: as the app's lists
   * frame it, in a square, or in a link preview's 1.91:1. */
  layout?: "card" | "list" | "square" | "wide";
  /** What it's printed on: the style's paper, black, or nothing (for a dark page). */
  ground?: "paper" | "black" | "clear";
  /** The number on the card. */
  number?: number;
}

export interface Plate {
  /** The drawing as SVG text, exactly as the app writes it. Its fonts are named, not embedded.
   * Give each drawing on a page its own `id`: they refer to their parts by id. */
  svg(recipe: unknown, options?: PlateOptions & { id?: number }): string;
  /** The drawing as numbers for a rasteriser (`SceneBytes.swift`). Valid until the next call. */
  scene(recipe: unknown, options?: PlateOptions): Uint32Array;
}

const styles = { engraved: 0, riso: 1 };
const layouts = { card: 0, list: 1, square: 2, wide: 3 };
const grounds = { paper: 0, black: 1, clear: 2 };

interface Exports {
  memory: WebAssembly.Memory;
  _initialize(): void;
  plate_alloc(bytes: number): number;
  plate_free(at: number): void;
  plate_svg(at: number, bytes: number, ...options: number[]): number;
  plate_length(): number;
  plate_scene(at: number, bytes: number, ...options: number[]): number;
  plate_scene_length(): number;
}

/** `recipe` in both calls is a recipe as the app writes it (RecipeKit's JSON): an object, or its
 * JSON text. Throws when it isn't one. */
export function loadPlate(module: WebAssembly.Module): Plate {
  const x = new WebAssembly.Instance(module, system(module, () => x.memory)).exports as
    unknown as Exports;
  x._initialize();
  const encoder = new TextEncoder(), decoder = new TextDecoder();

  /** Writes the recipe where the module can read it, and calls `draw` on it. */
  function on(recipe: unknown, draw: (at: number, bytes: number) => number): number {
    const text = encoder.encode(typeof recipe === "string" ? recipe : JSON.stringify(recipe));
    const at = x.plate_alloc(text.length);
    new Uint8Array(x.memory.buffer, at, text.length).set(text);
    const result = draw(at, text.length);
    x.plate_free(at);
    if (!result) throw new TypeError("not a recipe");
    return result;
  }
  function codes({ style = "riso", layout = "card", ground = "paper", number = 0 }: PlateOptions) {
    return [number, styles[style], layouts[layout], grounds[ground]];
  }

  return {
    svg(recipe, options = {}) {
      const at = on(recipe, (p, n) => x.plate_svg(p, n, ...codes(options), options.id ?? 0));
      return decoder.decode(new Uint8Array(x.memory.buffer, at, x.plate_length()));
    },
    scene(recipe, options = {}) {
      const at = on(recipe, (p, n) => x.plate_scene(p, n, ...codes(options)));
      return new Uint32Array(x.memory.buffer, at, x.plate_scene_length());
    },
  };
}

/** The system calls Swift's runtime links against. A drawing needs none of them to do anything:
 * only a crash message is worth passing on. */
function system(module: WebAssembly.Module, memory: () => WebAssembly.Memory) {
  const calls: Record<string, (...args: number[]) => number> = {
    proc_exit(code) {
      throw new Error(`the renderer stopped (${code})`);
    },
    // Only seeds hashing. Not `crypto`: a Worker may not ask it while it starts.
    random_get(at, bytes) {
      new Uint8Array(memory().buffer, at, bytes).fill(197);
      return 0;
    },
    fd_write(_file, parts, count, written) {
      const view = new DataView(memory().buffer);
      let total = 0, text = "";
      for (let i = 0; i < count; i++) {
        const at = view.getUint32(parts + 8 * i, true);
        const bytes = view.getUint32(parts + 8 * i + 4, true);
        text += new TextDecoder().decode(new Uint8Array(memory().buffer, at, bytes));
        total += bytes;
      }
      view.setUint32(written, total, true);
      if (text.trim()) console.error(text);
      return 0;
    },
  };
  const notSupported = () => 52;
  const imports: Record<string, Record<string, (...args: number[]) => number>> = {};
  for (const { module: from, name } of WebAssembly.Module.imports(module)) {
    (imports[from] ??= {})[name] = calls[name] ?? notSupported;
  }
  return imports;
}
