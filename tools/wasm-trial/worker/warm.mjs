/** Drawn at startup, which has its own CPU allowance, so V8 has already compiled and optimised the
 * drawing code when a visitor's request comes. */
export function warm(draw, recipes, times = 20) {
  for (let i = 0; i < times; i++) draw(recipes[i % recipes.length], i % 2 ? 'riso' : 'engraved', 1200);
}
