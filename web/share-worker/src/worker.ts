// What Cloudflare runs: the service (index.ts) with its renderer, which only a Worker can import.
import plate from "../../plate/plate.wasm";
import raster from "../../plate/raster.wasm";
import { useRenderer, warmUp } from "./drawings.ts";

useRenderer(plate, raster);
warmUp();

export { default } from "./index.ts";
