#include <metal_stdlib>
using namespace metal;

[[ stitchable ]] half4 bookArtworkInk(float2 position, half4 color) {
    half brightest = max(color.r, max(color.g, color.b));
    return color * smoothstep(0.035h, 0.14h, brightest);
}
