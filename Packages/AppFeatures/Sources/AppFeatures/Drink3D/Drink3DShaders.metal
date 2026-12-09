// Painterly drink renderer (#46). Scene pass: stylized, banded lighting into an HDR color target
// plus a normal/depth buffer. Post: structure tensor → blur → anisotropic Kuwahara → composite
// (ink contours, fall-off to black).

#include <metal_stdlib>
using namespace metal;

// MARK: Shared

struct Vertex {
  packed_float3 position;
  packed_float3 normal;
  packed_float2 uv;
};

// Keep in sync with `DrawUniforms` in Drink3DRenderer.swift.
struct DrawUniforms {
  float4x4 model;
  float4x4 viewProj;
  float4 camera;   // xyz eye
  float4 light;    // xyz key direction (towards the light)
  float4 color;    // base color, a = density/alpha
  float4 color2;   // secondary color
  float4 params;   // x: rim y, y: base y, z: liquid top y, w: floor shadow radius
  int kind;
  int take;
  float seed;
  float pad;
};

enum Kind : int {
  kFloor = 0, kGlass = 1, kLiquid = 2, kIce = 3, kGarnish = 4, kLiquidTop = 5, kGlassRim = 6, kCitrusWheel = 7,
};

constant float3 kTeal = float3(0.184, 0.290, 0.306);      // #2F4A4E
constant float3 kBlueGray = float3(0.290, 0.333, 0.376);  // #4A5560
constant float3 kViolet = float3(0.239, 0.200, 0.275);    // #3D3346
constant float3 kTungsten = float3(1.0, 0.706, 0.420);    // #FFB46B
constant float3 kEmber = float3(1.0, 0.478, 0.102);       // #FF7A1A
constant float3 kIvory = float3(0.918, 0.859, 0.784);     // #EADBC8
constant float3 kUmber = float3(0.290, 0.180, 0.118);     // #4A2E1E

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

/// Elongated noise: long along x, narrow along y. Reads as brush strokes laid along x.
float strokes(float2 p) {
  float n = vnoise(float2(p.x * 1.0, p.y * 9.0));
  n += 0.5 * vnoise(float2(p.x * 2.1 + 7.3, p.y * 17.0));
  return n / 1.5;
}

struct VOut {
  float4 position [[position]];
  float3 world;
  float3 normal;
  float2 uv;
};

struct FOut {
  float4 color [[color(0)]];
  float4 gbuf [[color(1)]];  // xyz world normal, w view distance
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

/// Painted light ramp: how far into the light a point is, 0 (core shadow) … 1 (hottest light).
/// `s` is stroke noise in 0…1 that breaks the band edges like brush marks.
float2 ramp(float ndl, float s, int take) {
  if (take == 0) {
    // Gouache planes: three hard tones, slightly ragged edges.
    float t = ndl + (s - 0.5) * 0.22;
    return float2(step(0.02, t), step(0.55, t));
  }
  // Ink & wash: two soft-edged tones, edges strongly broken by strokes.
  float t = ndl + (s - 0.5) * 0.5;
  return float2(smoothstep(-0.06, 0.06, t), smoothstep(0.5, 0.62, t) * 0.8);
}

float3 painted(float3 base, float2 r, float3 shadowTint) {
  float3 shadow = mix(base * 0.32, shadowTint * 0.6, 0.45);
  float3 mid = base * mix(float3(1), kTungsten, 0.3) * 0.8;
  float3 light = base * kTungsten * 1.3 + kEmber * 0.06;
  return mix(mix(shadow, mid, r.x), light, r.y);
}

float rimLight(float3 N, float3 V, float3 L, int take) {
  float f = pow(1 - saturate(dot(N, V)), 4.0);
  float side = saturate(dot(normalize(float3(N.x, 0, N.z) + 1e-4), normalize(float3(L.x, 0, L.z))) + 0.15);
  float r = f * side;
  return take == 0 ? step(0.35, r) * 0.8 : smoothstep(0.2, 0.5, r) * 0.7;
}

// MARK: Scene

fragment FOut drink_fragment(VOut in [[stage_in]], bool front [[front_facing]],
                             constant DrawUniforms &u [[buffer(1)]]) {
  float3 N = normalize(in.normal);
  if (!front) N = -N;
  float3 V = normalize(u.camera.xyz - in.world);
  float3 L = normalize(u.light.xyz);
  float ndl = dot(N, L);
  float3 base = u.color.rgb;
  float alpha = 1;
  float3 c;

  switch (u.kind) {
  case kFloor: {
    // Worn walnut in a lamp pool, grain running left-right, fading to black.
    float2 p = in.world.xz;
    float d = length((p - float2(-0.1, 0.15)) * float2(0.8, 1.3));
    float glow = exp(-d * d / 0.3) * (1 - smoothstep(0.5, 1.3, length(p)));
    float grain = strokes(float2(p.x * 3.0, p.y * 5.0) + u.seed);
    float lum = glow * (0.65 + 0.6 * grain);
    if (u.take == 0) lum = floor(lum * 5 + 0.35) / 5;
    c = kUmber * 1.6 * lum + kEmber * 0.35 * lum * lum;
    // Glass shadow cast away from the key, tinted by the drink.
    float2 away = -normalize(float2(u.light.x, u.light.z));
    float2 sc = away * u.params.w * 0.9;
    float sd = length((p - sc) * float2(0.85, 1.2));
    float shadow = 1 - smoothstep(u.params.w * 0.75, u.params.w * 1.25, sd);
    float contact = 1 - smoothstep(u.params.w * 0.9, u.params.w * 1.15, length(p));
    c *= 1 - 0.55 * max(shadow, contact * 0.6);
    c += u.color2.rgb * u.color2.a * 0.55 * shadow * glow * (0.5 + 0.6 * grain);
    N = float3(0, 1, 0);
    // Melt into the background haze instead of ending on a horizon.
    alpha = 1 - smoothstep(0.6, 1.5, length(p * float2(1, 0.8)));
    break;
  }
  case kLiquid: {
    float h = saturate((in.world.y - u.params.y) / max(u.params.z - u.params.y, 1e-3));
    float s = strokes(float2(in.uv.y * 6 + u.seed, in.uv.x * 2.5));
    float2 r = ramp(ndl * 0.8 + h * 0.25, s, u.take);
    float3 deep = mix(base * 0.3, kViolet * 0.5, 0.25);
    float3 glow = base * 1.25 + kEmber * 0.1;
    float3 hot = mix(base * 1.4, kEmber, 0.4) * 1.2;
    c = mix(mix(deep, glow, r.x), hot, r.y * 0.85);
    alpha = u.color.a;
    break;
  }
  case kLiquidTop: {
    float s = strokes(float2(in.world.x * 9 + u.seed, in.world.z * 4));
    float3 R = reflect(-V, N);
    float spec = dot(R, L) + (s - 0.5) * 0.25;
    float band = u.take == 0 ? step(0.7, spec) : smoothstep(0.6, 0.8, spec);
    float edge = smoothstep(0.75, 0.98, length(in.uv));
    c = mix(base * 0.75, mix(base, kTungsten, 0.5) * 1.3, band) + kIvory * edge * 0.15;
    alpha = max(u.color.a, 0.9);
    break;
  }
  case kIce: {
    float s = strokes(float2(in.uv.x * 3 + u.seed, in.uv.y * 3));
    float2 r = ramp(ndl, s, u.take);
    float3 shadow = mix(kViolet, kBlueGray, 0.5) * 0.75;
    float3 mid = float3(0.58, 0.58, 0.55);
    float3 light = kIvory * mix(float3(1), kTungsten, 0.25) * 1.05;
    c = mix(mix(shadow, mid, r.x), light, r.y);
    float2 e2 = min(in.uv, 1 - in.uv);
    float e = min(e2.x, e2.y);
    float crisp = (1 - smoothstep(0.02, 0.045, e)) * step(0.15, ndl);
    c = mix(c, kTungsten * 1.15, crisp * 0.85);
    // Below the surface the ice takes the drink's color.
    if (in.world.y < u.params.z) c *= mix(float3(1), u.color2.rgb * 1.3, u.color2.a * 0.8);
    break;
  }
  case kCitrusWheel: {
    float s = strokes(float2(in.uv.x * 5 + u.seed, in.uv.y * 5));
    float2 r = ramp(ndl * 0.6 + 0.35, s, u.take);
    float rr = length(in.uv);
    float3 col;
    if (in.uv.x > 1.5) {
      col = base * 0.9;  // rind
    } else {
      // Translucent flesh in segments; pith ring, core and spokes in pale ivory.
      float a = atan2(in.uv.y, in.uv.x);
      float spoke = 1 - smoothstep(0.05, 0.09, abs(fract(a / 0.52 + 0.5) - 0.5) * rr * 1.6);
      float pith = smoothstep(0.74, 0.8, rr) * (1 - smoothstep(0.9, 0.94, rr)) +
                   (1 - smoothstep(0.08, 0.14, rr));
      float rind = smoothstep(0.92, 0.95, rr);
      float3 flesh = mix(base, float3(0.95, 0.35, 0.05), 0.4) * 0.85;
      col = mix(flesh, float3(1.0, 0.93, 0.78), saturate(max(spoke, pith)));
      col = mix(col, base * 0.8, rind);
    }
    c = col * mix(0.35, 1.0, r.x) + kTungsten * r.y * 0.12;
    c = mix(c, kTeal * 0.5, (1 - r.x) * 0.3);
    c += kTungsten * rimLight(N, V, L, u.take) * 0.5;
    break;
  }
  case kGlass:
  case kGlassRim: {
    // Painted glass: tinted fresnel, a few hard highlight strokes, teal in the shadow side and base.
    float ndv = abs(dot(N, V));
    float fres = pow(1 - ndv, 2.5);
    if (u.take == 0) fres = floor(fres * 3 + 0.4) / 3;
    float s = strokes(float2(in.uv.y * 5 + u.seed, in.uv.x * 40));
    float2 r = ramp(ndl, s, u.take);
    c = mix(kTeal * 0.8, kTungsten * 0.75, r.x * 0.8 + r.y * 0.2);
    alpha = 0.04 + 0.5 * fres;
    float3 R = reflect(-V, N);
    float hl = dot(R, L) + (s - 0.5) * 0.12;
    float stroke = u.take == 0 ? step(0.8, hl) : smoothstep(0.76, 0.86, hl);
    c = mix(c, kIvory * mix(float3(1), kTungsten, 0.4) * 1.2, stroke);
    alpha = max(alpha, stroke * 0.85);
    // Cool reflection of the room on the right.
    float3 F = normalize(float3(0.8, 0.25, 0.1));
    float cool = smoothstep(0.88, 0.95, dot(R, F) + (s - 0.5) * 0.1);
    c = mix(c, kBlueGray * 1.3, cool * 0.6);
    alpha = max(alpha, cool * 0.3);
    if (in.world.y < u.params.y) {
      // The thick base: denser, faceted teal and amber.
      c = mix(c, mix(kTeal * 1.1, kTungsten * 0.7, r.x * 0.6), 0.6);
      alpha = max(alpha, 0.35);
    }
    if (u.kind == kGlassRim) {
      float lit = smoothstep(-0.55, 0.15, dot(normalize(float3(in.world.x, 0, in.world.z) + 1e-4),
                                             normalize(float3(L.x, 0, L.z))));
      c = mix(kTeal * 0.9, kTungsten * 1.35, lit);
      alpha = mix(0.2, 0.95, lit);
    }
    break;
  }
  default:
    c = base;
  }

  // Broken color inside each plane: diagonal strokes the paint filter can pull into marks.
  if (u.kind != kFloor && u.kind != kCitrusWheel) {
    float2 sp = float2(in.world.x * 5 + in.world.z * 3, in.world.y * 3 - in.world.x * 9) * 1.6;
    float amp = (u.take == 0 ? 0.28 : 0.14) * (u.kind == kLiquid ? 0.5 : 1.0);
    float3 tint = mix(float3(1), mix(kTeal * 2.5, kTungsten, smoothstep(-0.25, 0.25, ndl)), 0.35);
    c *= mix(float3(1), tint, 0.5) * (1 - amp * 0.5 + amp * strokes(sp + u.seed));
  }

  FOut out;
  out.color = float4(c * alpha, alpha);
  out.gbuf = float4(N, length(u.camera.xyz - in.world));
  return out;
}

// MARK: Post

struct PostUniforms {
  float2 size;
  float2 direction;
  float radius;
  float ink;
  int take;
  float seed;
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

constexpr sampler px(coord::pixel, address::clamp_to_edge, filter::linear);

/// Soft warm haze behind the glass, drawn first so the paint filter picks it up.
fragment float4 background_fragment(QOut in [[stage_in]], constant PostUniforms &p [[buffer(0)]]) {
  float2 d = (in.uv - p.glow.xy) * float2(p.size.x / p.size.y, 1);
  float g = exp(-dot(d, d) / (p.glow.z * p.glow.z)) * p.glow.w;
  float s = strokes(in.uv * float2(6, 22) + p.seed);
  float3 c = mix(kUmber, kEmber * 0.5, 0.3) * g * (0.7 + 0.5 * s);
  c += kTeal * 0.05 * smoothstep(0.3, 1.0, in.uv.x) * (1 - in.uv.y);
  return float4(c, 1);
}

fragment float4 tensor_fragment(QOut in [[stage_in]], texture2d<float> src [[texture(0)]]) {
  float2 q = in.position.xy;
  const float3 lw = float3(0.3, 0.59, 0.11);
  float tl = dot(src.sample(px, q + float2(-1, -1)).rgb, lw);
  float t = dot(src.sample(px, q + float2(0, -1)).rgb, lw);
  float tr = dot(src.sample(px, q + float2(1, -1)).rgb, lw);
  float l = dot(src.sample(px, q + float2(-1, 0)).rgb, lw);
  float r = dot(src.sample(px, q + float2(1, 0)).rgb, lw);
  float bl = dot(src.sample(px, q + float2(-1, 1)).rgb, lw);
  float b = dot(src.sample(px, q + float2(0, 1)).rgb, lw);
  float br = dot(src.sample(px, q + float2(1, 1)).rgb, lw);
  float gx = (tr + 2 * r + br) - (tl + 2 * l + bl);
  float gy = (bl + 2 * b + br) - (tl + 2 * t + tr);
  return float4(gx * gx, gy * gy, gx * gy, 1);
}

fragment float4 blur_fragment(QOut in [[stage_in]], texture2d<float> src [[texture(0)]],
                              constant PostUniforms &p [[buffer(0)]]) {
  float2 q = in.position.xy;
  const float w[5] = {0.227, 0.194, 0.121, 0.054, 0.016};
  float4 sum = src.sample(px, q) * w[0];
  for (int i = 1; i < 5; i++) {
    float2 o = p.direction * float(i) * 2.0;
    sum += (src.sample(px, q + o) + src.sample(px, q - o)) * w[i];
  }
  return sum;
}

/// Anisotropic Kuwahara with polynomial sector weights (Kyprianidis et al.). Flattens the image
/// into strokes that follow the local edge direction.
fragment float4 kuwahara_fragment(QOut in [[stage_in]], texture2d<float> src [[texture(0)]],
                                  texture2d<float> tensor [[texture(1)]],
                                  constant PostUniforms &p [[buffer(0)]]) {
  float2 q = in.position.xy;
  float3 tt = tensor.sample(px, q).xyz;
  float E = tt.x, G = tt.y, F = tt.z;
  float root = sqrt((G - E) * (G - E) + 4 * F * F);
  float l1 = 0.5 * (E + G + root), l2 = 0.5 * (E + G - root);
  float2 v = float2(l1 - E, -F);
  float2 dir = length(v) > 1e-6 ? normalize(v) : float2(0, 1);
  float phi = -atan2(dir.y, dir.x);
  float A = (l1 + l2 > 1e-6) ? (l1 - l2) / (l1 + l2) : 0;

  const float alpha = 1.0;
  float radius = p.radius;
  float a = radius * clamp((alpha + A) / alpha, 0.1, 2.0);
  float b = radius * clamp(alpha / (alpha + A), 0.1, 2.0);
  float cp = cos(phi), sp = sin(phi);
  float2x2 R = float2x2(float2(cp, -sp), float2(sp, cp));
  float2x2 S = float2x2(float2(0.5 / a, 0), float2(0, 0.5 / b));
  float2x2 SR = S * R;
  int maxX = int(sqrt(a * a * cp * cp + b * b * sp * sp));
  int maxY = int(sqrt(a * a * sp * sp + b * b * cp * cp));

  const float zeta = 2.0 / radius;
  const float zeroCross = 0.58;
  const float sinZ = sin(zeroCross);
  const float eta = (zeta + cos(zeroCross)) / (sinZ * sinZ);

  float4 m[8];
  float3 s[8];
  for (int k = 0; k < 8; k++) {
    m[k] = 0;
    s[k] = 0;
  }
  for (int y = -maxY; y <= maxY; y++) {
    for (int x = -maxX; x <= maxX; x++) {
      float2 vv = SR * float2(x, y);
      if (dot(vv, vv) > 0.25) continue;
      float3 c = src.sample(px, q + float2(x, y)).rgb;
      float w[8];
      float sum = 0;
      float vxx = zeta - eta * vv.x * vv.x, vyy = zeta - eta * vv.y * vv.y;
      float z;
      z = max(0.0, vv.y + vxx); w[0] = z * z; sum += w[0];
      z = max(0.0, -vv.x + vyy); w[2] = z * z; sum += w[2];
      z = max(0.0, -vv.y + vxx); w[4] = z * z; sum += w[4];
      z = max(0.0, vv.x + vyy); w[6] = z * z; sum += w[6];
      float2 r = M_SQRT1_2_F * float2(vv.x - vv.y, vv.x + vv.y);
      vxx = zeta - eta * r.x * r.x; vyy = zeta - eta * r.y * r.y;
      z = max(0.0, r.y + vxx); w[1] = z * z; sum += w[1];
      z = max(0.0, -r.x + vyy); w[3] = z * z; sum += w[3];
      z = max(0.0, -r.y + vxx); w[5] = z * z; sum += w[5];
      z = max(0.0, r.x + vyy); w[7] = z * z; sum += w[7];
      float g = exp(-3.125 * dot(vv, vv)) / max(sum, 1e-6);
      for (int k = 0; k < 8; k++) {
        float wk = w[k] * g;
        m[k] += float4(c * wk, wk);
        s[k] += c * c * wk;
      }
    }
  }
  float4 out = 0;
  const float hardness = 8.0, sharpness = 8.0;
  for (int k = 0; k < 8; k++) {
    if (m[k].w <= 0) continue;
    float3 mean = m[k].rgb / m[k].w;
    float3 var = abs(s[k] / m[k].w - mean * mean);
    float sigma2 = var.r + var.g + var.b;
    float w = 1.0 / (1.0 + pow(hardness * 1000.0 * sigma2, 0.5 * sharpness));
    out += float4(mean * w, w);
  }
  return out.w > 0 ? float4(out.rgb / out.w, 1) : src.sample(px, q);
}

/// Ink contours (take B), fall-off to black at every edge, mild grade.
fragment float4 composite_fragment(QOut in [[stage_in]], texture2d<float> paint [[texture(0)]],
                                   texture2d<float> gbuf [[texture(1)]],
                                   constant PostUniforms &p [[buffer(0)]]) {
  float2 q = in.position.xy;
  float3 c = paint.sample(px, q).rgb;
  if (p.ink > 0) {
    float o = 1.5;
    float4 g0 = gbuf.sample(px, q);
    float4 gx0 = gbuf.sample(px, q + float2(-o, 0)), gx1 = gbuf.sample(px, q + float2(o, 0));
    float4 gy0 = gbuf.sample(px, q + float2(0, -o)), gy1 = gbuf.sample(px, q + float2(0, o));
    float dn = length(gx0.xyz - gx1.xyz) + length(gy0.xyz - gy1.xyz);
    float dd = (abs(gx0.w - gx1.w) + abs(gy0.w - gy1.w)) / max(g0.w, 1e-3);
    float edge = saturate(smoothstep(0.6, 1.4, dn) + smoothstep(0.03, 0.08, dd));
    // Broken, hand-drawn: lines fade in and out along their length.
    float brk = smoothstep(0.35, 0.65, vnoise(q / 14.0 + p.seed));
    float lum = dot(c, float3(0.3, 0.59, 0.11));
    float3 ink = mix(float3(0.10, 0.045, 0.02), kViolet * 0.5, 0.4);
    c = mix(c, ink, edge * brk * p.ink * (1 - smoothstep(0.55, 0.9, lum)));
  }
  float2 uv = in.uv;
  float fall = smoothstep(0.0, 0.14, uv.x) * smoothstep(0.0, 0.14, 1 - uv.x) *
               smoothstep(0.0, 0.12, uv.y) * smoothstep(0.0, 0.16, 1 - uv.y);
  c *= fall;
  c = c / (1 + 0.15 * c);  // soft shoulder, no clipped whites
  return float4(c, 1);
}
