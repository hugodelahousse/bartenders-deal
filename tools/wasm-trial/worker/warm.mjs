export function warm(plate, raster, json) {
  for (const style of ['riso', 'engraved']) raster.draw(plate.svg(json, { style, layout: 'square' }), 180);
  raster.png();
}
