// Painted 3D drinks (#46): light is painted, not computed. Every surface samples a hand-painted
// texture and is lit in two or three hard bands (warm key upper left, teal fill, painted rim). The
// glass is an illustrator's cheat: a near-invisible body, a painted rim ellipse, a few bold
// highlight strokes that stay put relative to the camera, and a hint of the thick base.
// No screen-space paint filter, no outlines.

#include <metal_stdlib>
using namespace metal;

struct Vertex {
  packed_float3 position;
  packed_float3 normal;
  packed_float2 uv;
};

// Keep in sync with `DrawUniforms` in Drink3DRenderer.swift.
struct DrawUniforms {
  float4x4 model;
  float4x4 viewProj;
  float4 camera;  // xyz eye
  float4 light;   // xyz key direction (towards the light)
  float4 color;   // base color, a = density
  float4 color2;  // secondary color (liquid color for ice and floor)
  float4 params;  // x rim y, y base y, z liquid top y, w glass radius
  int kind;
  int pad0;
  float seed;
  float angle;    // turntable angle, so camera-fixed paint can undo it
};

enum Kind : int {
  kFloor = 0, kGlass = 1, kLiquid = 2, kIce = 3, kPeel = 4, kLiquidTop = 5, kGlassRim = 6,
  kGlassInner = 7,
};

constant float3 kTeal = float3(0.184, 0.290, 0.306);      // #2F4A4E
constant float3 kBlueGray = float3(0.290, 0.333, 0.376);  // #4A5560
constant float3 kViolet = float3(0.239, 0.200, 0.275);    // #3D3346
constant float3 kTungsten = float3(1.0, 0.706, 0.420);    // #FFB46B
constant float3 kEmber = float3(1.0, 0.478, 0.102);       // #FF7A1A
constant float3 kIvory = float3(0.918, 0.859, 0.784);     // #EADBC8
constant float3 kUmber = float3(0.290, 0.180, 0.118);     // #4A2E1E

constexpr sampler paint(address::mirrored_repeat, filter::linear, mip_filter::linear);

float hash21(float2 p) {
  p = fract(p * float2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float vnoise(float2 p) {
  float2 i = floor(p), f = fract(p);
  f = f * f * (3 - 2 * f);
  float a = hash21(i), b = hash21(i + float2(1, 0));
  float c = hash21(i + float2(0, 1)), d = hash21(i + float2(1, 1));
  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float strokes(float2 p) {
  float n = vnoise(float2(p.x, p.y * 9.0));
  n += 0.5 * vnoise(float2(p.x * 2.1 + 7.3, p.y * 17.0));
  return n / 1.5;
}

float luma(float3 c) { return dot(c, float3(0.3, 0.59, 0.11)); }

/// Three painted tones: 0 core shadow, 1 halftone, 2 light. `paintValue` (0…1, from the
/// texture) moves the band edges so they follow the brush marks instead of the math.
float band(float ndl, float paintValue) {
  float t = ndl + (paintValue - 0.5) * 0.35;
  return step(-0.05, t) + step(0.45, t);
}

float3 tone(float3 base, float b) {
  float3 shadow = mix(base * 0.35, kTeal * 0.7, 0.4);
  float3 mid = base * mix(float3(1), kTungsten, 0.25) * 0.85;
  float3 light = mix(base, kTungsten, 0.18) * 1.2 + kEmber * 0.04;
  return b < 0.5 ? shadow : (b < 1.5 ? mid : light);
}

/// Thin warm rim on the lit-side silhouette, as a hard painted stroke.
float rim(float3 N, float3 V, float3 L) {
  float f = 1 - saturate(dot(N, V));
  float side = dot(normalize(float3(N.x, 0, N.z) + 1e-4), normalize(float3(L.x, 0, L.z)));
  return step(0.72, f) * step(0.1, side);
}

/// Signed angle of a point around the glass axis, seen from the camera: 0 faces the camera,
/// -π/2 is the left silhouette, +π/2 the right one. Independent of the turntable angle.
float viewAngle(float3 world, float3 camera) {
  float2 h = normalize(world.xz + 1e-5);
  float2 c = normalize(camera.xz);
  return atan2(c.x * h.y - c.y * h.x, dot(c, h)) * -1;
}

struct VOut {
  float4 position [[position]];
  float3 world;
  float3 normal;
  float2 uv;
};

vertex VOut drink_vertex(
  uint vid [[vertex_id]], const device Vertex *vertices [[buffer(0)]],
  constant DrawUniforms &u [[buffer(1)]]
) {
  Vertex v = vertices[vid];
  float4 w = u.model * float4(float3(v.position), 1);
  VOut out;
  out.position = u.viewProj * w;
  out.world = w.xyz;
  out.normal = (u.model * float4(float3(v.normal), 0)).xyz;
  out.uv = float2(v.uv);
  return out;
}

fragment float4 drink_fragment(
  VOut in [[stage_in]], bool front [[front_facing]], constant DrawUniforms &u [[buffer(1)]],
  texture2d<float> liquidTex [[texture(0)]], texture2d<float> iceTex [[texture(1)]],
  texture2d<float> peelTex [[texture(2)]], texture2d<float> strokeTex [[texture(3)]],
  texture2d<float> rimTex [[texture(4)]]
) {
  float3 N = normalize(in.normal);
  if (!front) N = -N;
  float3 V = normalize(u.camera.xyz - in.world);
  float3 L = normalize(u.light.xyz);
  float ndl = dot(N, L);
  float3 base = u.color.rgb;
  float alpha = 1;
  float3 c = base;
  float rimY = u.params.x, baseY = u.params.y, liquidY = u.params.z, radius = u.params.w;

  switch (u.kind) {
  case kFloor: {
    // Worn walnut in the lamp pool: broad grain strokes, stepped values, fading to black.
    float2 p = in.world.xz;
    float d = length((p - float2(-0.1, 0.15)) * float2(0.8, 1.3));
    float glow = exp(-d * d / 0.18) * (1 - smoothstep(0.4, 1.0, length(p)));
    float grain = strokes(float2(p.x * 3.0, p.y * 5.0) + u.seed);
    float lum = glow * (0.7 + 0.5 * grain);
    lum = mix(lum, floor(lum * 4 + 0.5) / 4, 0.35);
    c = kUmber * 1.6 * lum + kEmber * 0.35 * lum * lum;
    float2 away = -normalize(float2(u.light.x, u.light.z));
    float sd = length((p - away * radius * 0.9) * float2(0.85, 1.2));
    float shadow = 1 - smoothstep(radius * 0.75, radius * 1.25, sd);
    float contact = 1 - smoothstep(radius * 0.9, radius * 1.15, length(p));
    c *= 1 - 0.55 * max(shadow, contact * 0.6);
    c += u.color2.rgb * u.color2.a * 0.5 * shadow * glow * (0.5 + 0.6 * grain);
    alpha = 1 - smoothstep(0.5, 1.1, length(p * float2(1, 0.8)));
    break;
  }
  case kLiquid: {
    // A painted wash: stroke texture (value only) tinted by the drink, deeper toward the bottom.
    float h = saturate((liquidY - in.world.y) / max(liquidY - baseY, 1e-3));
    float a = viewAngle(in.world, u.camera.xyz);
    float wash = liquidTex.sample(paint, float2(a / 3.1416 * 0.9 + 0.5, h * 0.85 + 0.12)).r;
    float b = band(ndl * 0.7 - h * 0.25 + 0.1, wash);
    float3 deep = mix(base * 0.3, kViolet * 0.55, 0.3);
    float3 mid = base * 1.0 + kEmber * 0.04;
    float3 hot = mix(base * 1.3, kEmber, 0.35) * 1.15;
    c = b < 0.5 ? deep : (b < 1.5 ? mid : hot);
    c *= mix(0.45, 1.3, wash);
    // Denser than the data says: the liquid carries the image, what's inside only shows through.
    alpha = mix(u.color.a, 1.0, 0.55);
    break;
  }
  case kLiquidTop: {
    // The surface seen from above: a darker ellipse with one painted warm streak and a pale lip.
    float a = viewAngle(in.world, u.camera.xyz);
    float r = length(in.world.xz) / max(radius, 1e-3);
    float wash = liquidTex.sample(paint, float2(in.world.x * 1.4 + 0.3, in.world.z * 1.4 + 0.2)).r;
    c = base * mix(0.55, 0.85, wash);
    float streak = rimTex.sample(paint, float2(a / 3.1416 * 0.5 + 0.5, (r - 0.55) * 1.6 + 0.5)).r;
    float lit = smoothstep(0.0, -1.2, a);
    c = mix(c, mix(base, kTungsten, 0.55) * 1.3, saturate(streak * lit * 1.4));
    c = mix(c, base * 1.25 + kTungsten * 0.15, smoothstep(0.86, 0.96, r) * 0.6);
    alpha = max(u.color.a, 0.92);
    break;
  }
  case kIce: {
    float3 tex = iceTex.sample(paint, in.uv * 0.92 + 0.04).rgb;
    tex = mix(float3(luma(tex)), tex, 0.45);
    tex = (tex - 0.6) * 1.8 + 0.6;  // more of the painted fractures
    // Clear ice takes on the drink and the lamp: warm, slightly pink, never paper-white.
    tex *= mix(float3(1), u.color2.rgb * 0.6 + 0.55, 0.35);
    float b = band(ndl, luma(tex));
    float3 shadow = mix(kViolet, kBlueGray, 0.5) * 0.8 * (0.7 + 0.5 * tex);
    float3 mid = tex * 0.82;
    float3 light = mix(tex, kIvory, 0.3) * mix(float3(1), kTungsten, 0.2) * 1.08;
    c = b < 0.5 ? shadow : (b < 1.5 ? mid : light);
    float2 e2 = min(in.uv, 1 - in.uv);
    // One crisp lit edge per face (where the face meets the light), not an outline.
    float crisp = (1 - smoothstep(0.012, 0.028, e2.y)) * step(in.uv.y, 0.5) * step(0.35, ndl);
    c = mix(c, kIvory * 1.1, crisp * 0.75);
    c += kTungsten * rim(N, V, L) * 0.35;
    if (in.world.y < liquidY) c = mix(c * u.color2.rgb * 1.5, u.color2.rgb * 0.5, 0.3);
    break;
  }
  case kPeel: {
    // Zest side from the painted peel; pith side pale ivory. A lit edge where the peel turns.
    float3 zest = peelTex.sample(paint, float2(in.uv.x * 2.2, in.uv.y * 0.5 + 0.25)).rgb;
    float3 pith = float3(0.95, 0.86, 0.66) * (0.85 + 0.3 * peelTex.sample(paint, in.uv * 0.7).g);
    float3 col = front ? zest : pith;
    float b = band(ndl, luma(col) * 0.8 + 0.1);
    c = tone(col, b);
    float edge = 1 - smoothstep(0.0, 0.12, min(in.uv.y, 1 - in.uv.y));
    c = mix(c, mix(col, kTungsten, 0.5) * 1.2, edge * step(0.0, ndl) * 0.8);
    c += kTungsten * rim(N, V, L) * 0.4;
    break;
  }
  case kGlass: {
    // Near-invisible body; a faint tinted silhouette; three painted strokes on the lit side and
    // one cool one on the right, fixed relative to the camera; the thick base as a tinted band.
    float a = viewAngle(in.world, u.camera.xyz);
    float s = sin(a);
    float v = saturate(1 - in.world.y / rimY);
    float edge = pow(1 - abs(dot(N, V)), 3.0);
    float lit = smoothstep(0.3, -0.3, s);
    c = mix(kTeal * 1.1, kTungsten * 0.8, lit);
    alpha = 0.02 + step(0.55, edge) * 0.22;
    if (front && abs(a) < 1.5) {
      float warm = strokeTex.sample(paint, float2((s + 0.9) / 0.62, v * 0.94 + 0.03)).r;
      warm *= step(s, -0.28) * step(-0.9, s);
      float cool = strokeTex.sample(paint, float2((0.84 - s) / 0.5, v * 0.9 + 0.05)).r;
      cool *= step(0.45, s) * step(s, 0.84) * 0.45;
      float3 hl = mix(kIvory, kTungsten, 0.35) * 1.15;
      c = mix(c, hl, saturate(warm * 1.3));
      c = mix(c, kBlueGray * 1.6, saturate(cool * 1.5) * (1 - warm));
      alpha = max(alpha, saturate(warm * 1.2) * 0.7);
      alpha = max(alpha, saturate(cool * 1.5) * 0.4);
    }
    if (in.world.y < baseY) {
      float t = in.world.y / max(baseY, 1e-3);
      c = mix(c, mix(kTeal * 1.2, kTungsten * 0.75, lit * 0.8), 0.7);
      alpha = max(alpha, 0.16 + 0.12 * step(0.5, t));
    }
    break;
  }
  case kGlassInner: {
    float edge = pow(1 - abs(dot(N, V)), 3.0);
    c = kTeal;
    alpha = 0.015 + step(0.6, edge) * 0.08;
    if (in.world.y <= baseY + 0.002) {
      // The floor of the bowl seen through the liquid: a pale painted ellipse.
      c = mix(kTeal, kTungsten, 0.4);
      alpha = 0.12;
    }
    break;
  }
  case kGlassRim: {
    // The painted rim ellipse: bright and broken on the lit front-left, dim teal behind.
    float a = viewAngle(in.world, u.camera.xyz);
    float stroke = rimTex.sample(paint, float2(a / 3.1416 * 0.5 + 0.5, in.uv.y * 0.3 + 0.35)).r;
    float lit = smoothstep(0.6, -0.8, sin(a)) * (0.55 + 0.45 * step(abs(a), 1.6));
    c = mix(kTeal * 1.2, mix(kIvory, kTungsten, 0.4) * 1.25, lit);
    alpha = mix(0.3, 0.95, lit) * saturate(stroke * 1.6 + 0.25);
    break;
  }
  }

  return float4(c * alpha, alpha);
}

// MARK: Background and final pass

struct PostUniforms {
  float2 size;
  float seed;
  float pad;
  float4 glow;  // xy glow center (uv), z radius, w strength
};

struct QOut {
  float4 position [[position]];
  float2 uv;
};

vertex QOut fullscreen_vertex(uint vid [[vertex_id]]) {
  float2 p = float2((vid << 1) & 2, vid & 2);
  QOut out;
  out.position = float4(p * 2 - 1, 0, 1);
  out.uv = float2(p.x, 1 - p.y);
  return out;
}

/// Soft warm haze behind the glass, painted in broad horizontal strokes.
fragment float4 background_fragment(QOut in [[stage_in]], constant PostUniforms &p [[buffer(0)]]) {
  float2 d = (in.uv - p.glow.xy) * float2(p.size.x / p.size.y, 1);
  float g = exp(-dot(d, d) / (p.glow.z * p.glow.z)) * p.glow.w;
  float s = strokes(in.uv * float2(4, 14) + p.seed);
  float3 c = mix(kUmber, kEmber * 0.5, 0.3) * g * (0.8 + 0.3 * s);
  return float4(c, 1);
}

/// Every edge falls off to black; soft shoulder so nothing clips to white.
fragment float4 composite_fragment(QOut in [[stage_in]], texture2d<float> scene [[texture(0)]]) {
  constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
  float3 c = scene.sample(s, in.uv).rgb;
  float2 uv = in.uv;
  float fall = smoothstep(0.0, 0.14, uv.x) * smoothstep(0.0, 0.14, 1 - uv.x) *
               smoothstep(0.0, 0.12, uv.y) * smoothstep(0.0, 0.16, 1 - uv.y);
  c *= fall;
  c = c / (1 + 0.15 * c);
  return float4(c, 1);
}
