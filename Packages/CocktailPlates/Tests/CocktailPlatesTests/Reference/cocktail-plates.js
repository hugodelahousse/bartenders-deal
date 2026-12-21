/*! cocktail-plates 0.1.0 — procedural cocktail illustrations (engraved + riso) */
(function (root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api; else root.CocktailPlates = api;
})(typeof self !== 'undefined' ? self : this, function () {
// ============================================================
// Parametric cocktail model — one source of truth, many renderers
// ============================================================
const TILT = 0.16, COS = Math.sqrt(1 - TILT * TILT), TAU = Math.PI * 2;
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;
const lerp3 = (a, b, t) => a.map((v, i) => lerp(v, b[i], t));
const sub = (a, b) => a.map((v, i) => v - b[i]), add = (a, b) => a.map((v, i) => v + b[i]);
const mul = (a, k) => a.map(v => v * k), dot = (a, b) => a[0]*b[0] + a[1]*b[1] + a[2]*b[2];
const cross = (a, b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
const norm = a => { const l = Math.hypot(...a) || 1; return a.map(v => v / l); };
const smoothstep = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
function rng(seed) { return () => { seed |= 0; seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
function hash(s) { let h = 2166136261; for (const c of s) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); } return h >>> 0; }
const hex2rgb = h => [0, 2, 4].map(i => parseInt(h.replace('#', '').slice(i, i + 2), 16));
const rgb2hex = c => '#' + c.map(v => clamp(Math.round(v), 0, 255).toString(16).padStart(2, '0')).join('');
const mix = (a, b, t) => { const A = hex2rgb(a), B = hex2rgb(b); return rgb2hex(A.map((v, i) => lerp(v, B[i], t))); };

function catmull(pts, seg) {
  const out = [];
  for (let i = 0; i < pts.length - 1; i++) {
    const p0 = pts[Math.max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[Math.min(i + 2, pts.length - 1)];
    for (let s = 0; s < seg; s++) {
      const t = s / seg, t2 = t * t, t3 = t2 * t;
      out.push(p1.map((_, k) => 0.5 * (2 * p1[k] + (-p0[k] + p2[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2 + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3)));
    }
  }
  out.push(pts[pts.length - 1].slice());
  return out;
}
function linear(pts, step) {
  const out = [pts[0].slice()];
  for (let i = 0; i < pts.length - 1; i++) {
    const a = pts[i], b = pts[i + 1], n = Math.max(1, Math.ceil(Math.hypot(b[0] - a[0], b[1] - a[1]) / step));
    for (let s = 1; s <= n; s++) out.push([lerp(a[0], b[0], s / n), lerp(a[1], b[1], s / n)]);
  }
  return out;
}

// ---------- glassware: interior profile + construction details ----------
const GLASSES = {
  fluted: {
    label: 'Fluted tumbler', stemmed: false, t: 0.026, smooth: false, fill: 0.55,
    inner: [[0, 0.17], [0.318, 0.17], [0.333, 0.176], [0.34, 0.19], [0.37, 0.8]],
    flutes: { n: 26, amp: 0.014, y0: 0.012, y1: 0.58 },
  },
  nick: {
    label: 'Nick & Nora', stemmed: true, t: 0.011, smooth: true, fill: 0.8,
    foot: 0.235, stemR: 0.016, stemTop: 0.505,
    knop: { y: 0.255, h: 0.075, r: 0.04, facets: 8 },
    inner: [[0, 0.535], [0.12, 0.548], [0.215, 0.59], [0.28, 0.66], [0.305, 0.745], [0.297, 0.855]],
    gilded: true,
  },
  coupe: {
    label: 'Ribbed coupe', stemmed: true, t: 0.011, smooth: true, fill: 0.8, foot: 0.27, stemR: 0.017, stemTop: 0.47,
    inner: [[0, 0.5], [0.16, 0.512], [0.28, 0.548], [0.37, 0.605], [0.43, 0.67], [0.455, 0.73]],
    flutes: { n: 34, amp: 0.009, y0: 0.478, y1: 0.645 },
  },
  martini: {
    label: 'Martini', stemmed: true, t: 0.011, smooth: false, fill: 0.78, foot: 0.27, stemR: 0.015, stemTop: 0.48,
    inner: [[0, 0.5], [0.035, 0.512], [0.5, 0.88]],
  },
  kiriko: {
    label: 'Kiriko tumbler', stemmed: false, t: 0.024, smooth: false, fill: 0.84,
    inner: [[0, 0.15], [0.31, 0.15], [0.325, 0.158], [0.332, 0.17], [0.35, 0.76]],
    kiriko: { n: 18, y0: 0.035, y1: 0.5 },
  },
  flute: {
    label: 'Champagne flute', stemmed: true, t: 0.009, smooth: true, fill: 0.8, foot: 0.22, stemR: 0.012, stemTop: 0.36,
    inner: [[0, 0.385], [0.04, 0.405], [0.082, 0.48], [0.106, 0.62], [0.114, 0.8], [0.11, 0.98], [0.102, 1.14]],
  },
  goblet: {
    label: 'Wine goblet', stemmed: true, t: 0.01, smooth: true, fill: 0.6, foot: 0.27, stemR: 0.016, stemTop: 0.41,
    inner: [[0, 0.43], [0.1, 0.437], [0.2, 0.47], [0.28, 0.53], [0.325, 0.61], [0.335, 0.7], [0.32, 0.8], [0.295, 0.9]],
  },
  highball: {
    label: 'Highball', stemmed: false, t: 0.022, smooth: false, fill: 0.8,
    inner: [[0, 0.12], [0.24, 0.12], [0.254, 0.128], [0.26, 0.145], [0.27, 1.08]],
    flutes: { n: 22, amp: 0.011, y0: 0.012, y1: 0.7 },
  },
  heavy: {
    label: 'Heavy rocks', stemmed: false, t: 0.03, smooth: false, fill: 0.62,
    inner: [[0, 0.22], [0.296, 0.22], [0.318, 0.232], [0.326, 0.25], [0.36, 0.74]],
  },
};
const CITRUS = {
  lime: { rind: '#4f8a2a', pith: '#eef0cf', flesh: '#b9d35c', riso: ['#00a95c', '#bfe05a'] },
  lemon: { rind: '#e9b915', pith: '#f8f1d2', flesh: '#f2da66', riso: ['#ffb511', '#ffe800'] },
  orange: { rind: '#e8711c', pith: '#f8e6c8', flesh: '#f5a03c', riso: ['#ff6c2f', '#ffb511'] },
  grapefruit: { rind: '#e9853a', pith: '#f9e7d4', flesh: '#ee7b72', riso: ['#ff6c2f', '#ff7477'] },
};

const GLASS_ALIAS = { collins: 'highball', fluteball: 'highball' };
function buildGlass(key) {
  key = GLASS_ALIAS[key] || key;
  const g = GLASSES[key];
  const inner = g.smooth ? catmull(g.inner, 14) : linear(g.inner, 0.02);
  const n = inner.length, [rimR, rimY] = inner[n - 1], floorY = inner[0][1], t = g.t;
  const rAt = y => {
    for (let i = n - 1; i > 0; i--) { const a = inner[i - 1], b = inner[i]; if (b[1] > a[1] && y >= a[1] && y <= b[1]) return lerp(a[0], b[0], (y - a[1]) / (b[1] - a[1])); }
    return y >= rimY ? rimR : 0;
  };
  const side = [];
  if (!g.stemmed) {
    const a = g.inner[g.inner.length - 2], b = g.inner[g.inner.length - 1];
    const wall = y => a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]);
    const Rb = wall(0) + t;
    side.push([Rb - 0.01, 0], [Rb - 0.002, 0.005]);
    for (let y = 0.02; y < rimY - 0.005; y += 0.015) side.push([wall(y) + t, y]);
  } else {
    const F = g.foot, s = g.stemR, T = g.stemTop, k = g.knop;
    side.push([F, 0], [F, 0.006], [F * 0.95, 0.011], [F * 0.7, 0.019], [F * 0.4, 0.03], [s * 2.6, 0.048], [s * 1.35, 0.078], [s, 0.11]);
    let y = 0.15;
    if (k) {
      for (; y < k.y - k.h / 2 - 0.02; y += 0.04) side.push([s, y]);
      side.push([s, k.y - k.h / 2 - 0.008], [k.r * 0.5, k.y - k.h / 2 + 0.002], [k.r * 0.88, k.y - k.h * 0.26], [k.r, k.y - k.h * 0.08], [k.r, k.y + k.h * 0.08], [k.r * 0.88, k.y + k.h * 0.26], [k.r * 0.5, k.y + k.h / 2 - 0.002], [s, k.y + k.h / 2 + 0.008]);
      y = k.y + k.h / 2 + 0.05;
    }
    for (; y < T - 0.04; y += 0.04) side.push([s, y]);
    side.push([s * 1.06, T - 0.018], [s * 1.9, T + 0.004]);
    for (let i = 1; i < n; i++) {
      const p = inner[i], q = inner[i - 1], L = Math.hypot(p[0] - q[0], p[1] - q[1]);
      const o = [p[0] + (p[1] - q[1]) / L * t, p[1] - (p[0] - q[0]) / L * t];
      if (o[0] > s * 1.9 + 0.01 && o[1] < rimY - 0.003) side.push(o);
    }
  }
  side.push([rimR + t, rimY]);
  const cap = [];
  for (let k = 1; k < 8; k++) { const a = Math.PI * k / 8; cap.push([rimR + t / 2 + Math.cos(a) * t / 2, rimY + Math.sin(a) * t / 2]); }
  const profile = [[0, 0], ...side, ...cap, ...inner.slice().reverse()];
  const rOut = y => {
    for (let i = side.length - 1; i > 0; i--) { const a = side[i - 1], b = side[i]; if (b[1] > a[1] && y >= a[1] && y <= b[1]) return lerp(a[0], b[0], (y - a[1]) / (b[1] - a[1])); }
    return side[0][0];
  };
  // angular modulation of the OUTER surface (flutes, faceted knop)
  const ribAt = th => Math.pow(0.5 + 0.5 * Math.cos(g.flutes.n * th), 0.45);
  const modR = (r, y, th) => {
    if (g.flutes) { const f = g.flutes, w = smoothstep(f.y0, f.y0 + 0.03, y) * (1 - smoothstep(f.y1 - 0.04, f.y1, y)); r += f.amp * ribAt(th) * w; }
    if (g.facets) { const f = g.facets; if (y >= f.y0 && y <= f.y1) { const a = TAU / f.n, m = ((th % a) + a) % a; r *= Math.cos(Math.PI / f.n) / Math.cos(m - Math.PI / f.n); } }
    if (g.knop) { const k = g.knop; if (y > k.y - k.h / 2 && y < k.y + k.h / 2 && r > g.stemR * 1.05) { const a = TAU / k.facets, m = ((th % a) + a) % a; r *= Math.cos(Math.PI / k.facets) / Math.cos(m - Math.PI / k.facets); } }
    return r;
  };
  return { key, g, label: g.label, stemmed: g.stemmed, t, inner, side, profile, rimR, rimY, floorY, rAt, rOut, modR, ribAt,
    R0: side[0][0], maxR: Math.max(...side.map(p => p[0])) + (g.flutes ? g.flutes.amp : 0), sideCount: side.length };
}

// interior wall section between two heights (for liquid volumes)
function innerBetween(G, y0, y1, inset) {
  const ins = r => Math.max(0, r - inset), pts = [];
  if (y0 <= G.floorY + 1e-6) { for (const p of G.inner) if (p[1] < y1 - 1e-4) pts.push([ins(p[0]), p[1] + (p[1] === G.floorY ? inset : 0)]); }
  else { pts.push([0, y0], [ins(G.rAt(y0)), y0]); for (const p of G.inner) if (p[1] > y0 && p[1] < y1 - 1e-4) pts.push([ins(p[0]), p[1]]); }
  pts.push([ins(G.rAt(y1)), y1]);
  return pts;
}

// ---------- the drink ----------
function makeRibbon(pts, W0, hwMax, taperMin) {
  return pts.map((p, i) => {
    const T = norm(sub(pts[Math.min(i + 1, pts.length - 1)], pts[Math.max(i - 1, 0)]));
    const W = norm(sub(W0, mul(T, dot(W0, T)))), N = cross(T, W);
    const u = i / (pts.length - 1), hw = hwMax * (taperMin + (1 - taperMin) * Math.pow(Math.sin(Math.PI * u), 0.55));
    return { p, T, W, N, hw };
  });
}
function buildModel(spec) {
  const G = buildGlass(spec.glass), g = G.g, rand = rng(hash(spec.name || 'x'));
  const fill = spec.fill ?? g.fill;
  const fillY = G.floorY + (G.rimY - G.floorY) * fill;
  const M = { spec, G, fillY, color: spec.color, ice: [], spheres: [], garnish: [], bubbles: [], top: G.rimY + 0.03, extentR: G.maxR + 0.03, rand };
  const grow = (y, x) => { M.top = Math.max(M.top, y); if (x !== undefined) M.extentR = Math.max(M.extentR, x); };
  if (spec.layer) M.layer = { y: G.floorY + (fillY - G.floorY) * spec.layer.at, color: spec.layer.color };
  if (spec.foam) M.foam = { y0: fillY, y1: Math.min(fillY + 0.045, G.rimY - 0.006), bitters: !!spec.bitters };
  M.salt = !!spec.salt; M.gilded = !!(spec.gilded || g.gilded);
  M.gradient = spec.gradient || null; M.opacity = spec.opaque ? 1 : (spec.opacity || 0); M.opaque = M.opacity >= 0.9; M.spice = spec.spice || null;
  M.colorAt = y => {
    if (M.layer && y > M.layer.y) return M.layer.color;
    if (!M.gradient) return M.color;
    const u = clamp((y - G.floorY) / (fillY - G.floorY), 0, 1), st = M.gradient;
    for (let i = 1; i < st.length; i++) if (u <= st[i][0]) return mix(st[i - 1][1], st[i][1], (u - st[i - 1][0]) / ((st[i][0] - st[i - 1][0]) || 1));
    return st[st.length - 1][1];
  };
  const Rlow = G.rAt(G.floorY + 0.05);

  // ---- ice
  // ice floats: about a tenth of each piece rides above the surface, and nothing goes where the bowl is too narrow
  const minR = (y0, y1) => { let m = Infinity; for (let i = 0; i <= 8; i++) m = Math.min(m, G.rAt(clamp(lerp(y0, y1, i / 8), G.floorY + 0.0005, G.rimY))); return m; };
  if (spec.ice === 'block') {
    for (let s = Math.min(Rlow * 1.18, G.rAt(fillY) * 1.15, (fillY - G.floorY) * 1.05); s > 0.05; s *= 0.96) {
      const y0 = Math.max(G.floorY + 0.004, fillY + 0.1 * s - s);
      if (minR(y0, Math.min(y0 + s, G.rimY)) < s * 0.64) continue;
      M.ice.push({ kind: 'cube', c: [0, y0 + s / 2, 0], size: [s, s, s], rot: [0, 0.74, 0.02], r: s * 0.055 });
      M.iceTop = y0 + s; break;
    }
  }
  if (spec.ice === 'sphere') {
    for (let r = Math.min(Rlow * 0.86, (G.rimY - G.floorY) * 0.42, G.rAt(fillY) * 0.9); r > 0.03; r *= 0.96) {
      const cy = Math.max(G.floorY + r + 0.002, fillY - 0.8 * r);
      let ok = true; for (let i = 0; i <= 10 && ok; i++) { const y = cy - r + 2 * r * i / 10; if (y > G.rimY) break; ok = Math.sqrt(Math.max(0, r * r - (y - cy) ** 2)) <= G.rAt(Math.max(y, G.floorY + 0.0005)) - 0.004; }
      if (!ok) continue;
      M.spheres.push({ c: [0, cy, 0], r }); M.iceTop = cy + r; break;
    }
  }
  if (spec.ice === 'cubes') {
    const s = Math.min(clamp(G.rAt(fillY) * 0.6, 0.1, 0.165), G.rAt(fillY) * 0.95);
    let y = fillY + s * 0.12 - s * 0.5; M.iceTop = y + s * 0.5;
    while (y - s * 0.5 > G.floorY - 0.002) {
      const Rl = minR(y - s * 0.5, Math.min(y + s * 0.5, G.rimY));
      if (Rl < s * 0.72) break;
      const rho = Math.max(0, Rl - s * 0.74), n = rho < s * 0.5 ? 1 : clamp(Math.floor(TAU * rho / (s * 1.45)), 1, 3), off = rand() * TAU;
      for (let k = 0; k < n; k++) {
        const a = off + TAU * k / n, rr = n === 1 ? 0 : rho;
        M.ice.push({ kind: 'cube', c: [rr * Math.cos(a), y + (rand() - 0.5) * s * 0.06, rr * Math.sin(a)], size: [s * (0.92 + rand() * 0.1), s * (0.9 + rand() * 0.1), s * (0.92 + rand() * 0.1)], rot: [(rand() - 0.5) * 0.45, rand() * TAU, (rand() - 0.5) * 0.45] });
      }
      y -= s;
    }
    if (!M.ice.length) M.iceTop = undefined;
  }
  if (spec.ice === 'crushed') {
    const top = G.rimY - 0.006, Rt = G.rAt(top), h = Math.min(0.055, Rt * 0.22);
    M.crushed = { top, h, Rt }; M.iceTop = top + h;
    const shard = (c, n, sz) => {
      const e1 = norm(cross(Math.abs(n[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0], n)), e2 = cross(n, e1), k = 4 + Math.floor(rand() * 2), a0 = rand() * TAU, pts = [];
      for (let j = 0; j < k; j++) { const a = a0 + TAU * (j + (rand() - 0.5) * 0.5) / k, r = sz * (0.55 + rand() * 0.6); pts.push(add(c, add(mul(e1, r * Math.cos(a)), mul(e2, r * Math.sin(a) * 0.8)))); }
      M.ice.push({ kind: 'shard', c, n, pts, lit: rand() });
    };
    for (let i = 0; i < 46; i++) {
      const y = lerp(G.floorY + 0.03, top - 0.01, rand()), th = 0.25 + rand() * (Math.PI - 0.5), R = G.rAt(y) - 0.012;
      if (R < 0.03) continue;
      const n = norm([Math.cos(th), (rand() - 0.5) * 0.5, Math.sin(th)]);
      shard([R * Math.cos(th), y, R * Math.sin(th)], n, 0.014 + rand() * 0.014);
    }
    for (let i = 0; i < 22; i++) {
      const rho = Math.sqrt(rand()) * Rt * 0.86, th = rand() * TAU, x = rho * Math.cos(th), z = rho * Math.sin(th), y = top + h * (1 - (rho / Rt) ** 2) + 0.004;
      shard([x, y, z], norm([x * 2 * h / Rt ** 2 + (rand() - 0.5) * 0.6, 1, z * 2 * h / Rt ** 2 + (rand() - 0.5) * 0.6]), 0.014 + rand() * 0.012);
    }
  }
  M.ice.sort((a, b) => dot(a.c, VIEW) - dot(b.c, VIEW));

  // ---- sparkle
  if (spec.sparkling && !spec.opaque) for (let i = 0; i < 70; i++) {
    const y = G.floorY + 0.02 + rand() * (fillY - G.floorY - 0.03), th = 0.15 + rand() * (Math.PI - 0.3), rho = Math.sqrt(rand()) * G.rAt(y) * 0.92;
    M.bubbles.push({ c: [rho * Math.cos(th), y, rho * Math.sin(th)], r: 0.004 + Math.pow(rand(), 2) * 0.008 });
  }

  // ---- garnish (see garnish.js)
  M.prims = [].concat(...[].concat(spec.garnish || []).map(n => buildGarnish(M, n)));
  return M;
}

// rotation matrix, three.js 'XYZ' Euler order (R = Rx*Ry*Rz)
function euler(r) {
  const [a, b, c] = r, ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b), cc = Math.cos(c), sc = Math.sin(c);
  return [[cb * cc, -cb * sc, sb], [ca * sc + sa * sb * cc, ca * cc - sa * sb * sc, -sa * cb], [sa * sc - ca * sb * cc, sa * cc + ca * sb * sc, ca * cb]];
}
const mv = (m, v) => [dot(m[0], v), dot(m[1], v), dot(m[2], v)];
const VIEW = [0, TILT, COS], LIGHT = norm([-0.55, 0.75, 0.45]);
function boxFaces(piece) {
  const R = euler(piece.rot), h = piece.size.map(v => v / 2), C = [];
  for (const sx of [-1, 1]) for (const sy of [-1, 1]) for (const sz of [-1, 1]) C.push(add(piece.c, mv(R, [sx * h[0], sy * h[1], sz * h[2]])));
  const F = [[[4, 6, 7, 5], [1, 0, 0]], [[0, 1, 3, 2], [-1, 0, 0]], [[2, 3, 7, 6], [0, 1, 0]], [[0, 4, 5, 1], [0, -1, 0]], [[1, 5, 7, 3], [0, 0, 1]], [[0, 2, 6, 4], [0, 0, -1]]];
  return F.map(([idx, n]) => ({ pts: idx.map(i => C[i]), n: mv(R, n) })).filter(f => dot(f.n, VIEW) > 0.02);
}
function clipAbove(poly, y) { return clipBelow(poly.map(p => [p[0], -p[1], p[2]]), -y).map(p => [p[0], -p[1], p[2]]); }
function clipBelow(poly, y) { // Sutherland–Hodgman against plane Y=y, keep below
  const out = [];
  for (let i = 0; i < poly.length; i++) {
    const a = poly[i], b = poly[(i + 1) % poly.length], ia = a[1] <= y, ib = b[1] <= y;
    if (ia) out.push(a);
    if (ia !== ib) out.push(lerp3(a, b, (y - a[1]) / (b[1] - a[1])));
  }
  return out;
}

// ============================================================
// 2D projection helpers (shared by SVG styles)
// ============================================================
function makeView(M, area) {
  const G = M.G, bottom = -G.R0 * TILT;
  const s = Math.min(area.w / (2 * M.extentR), area.h / (M.top * COS - bottom));
  const cx = area.x + area.w / 2, by = area.y + area.h + bottom * s;
  const p = q => [cx + q[0] * s, by - (q[1] * COS - q[2] * TILT) * s];
  const ring = (R, y, a0, a1, n = 72) => { const o = []; for (let i = 0; i <= n; i++) { const a = lerp(a0, a1, i / n); o.push(p([R * Math.cos(a), y, R * Math.sin(a)])); } return o; };
  return { s, p, ring, cx, by };
}
const f2 = v => v.toFixed(2);
const D = (pts, close) => pts.length ? 'M' + pts.map(q => f2(q[0]) + ' ' + f2(q[1])).join('L') + (close ? 'Z' : '') : '';
const meridian = (V, prof, th, modR) => prof.map(([r, y]) => { const rr = modR ? modR(r, y, th) : r; return V.p([rr * Math.cos(th), y, rr * Math.sin(th)]); });

function silhouette(V, G) {
  return [...G.side.slice().reverse().map(p => V.p([-p[0], p[1], 0])), ...V.ring(G.R0, 0, Math.PI, 0), ...G.side.map(p => V.p([p[0], p[1], 0])), ...V.ring(G.rimR + G.t, G.rimY, 0, -Math.PI)];
}
function liquidPoly(V, G, y0, y1) {
  const pr = innerBetween(G, y0, y1, 0);
  const right = pr.filter(p => p[0] > 0).map(p => V.p([p[0], p[1], 0]));
  const left = pr.filter(p => p[0] > 0).reverse().map(p => V.p([-p[0], p[1], 0]));
  const r0 = pr.find(p => p[0] > 0)[0], yb = pr.find(p => p[0] > 0)[1];
  const r1 = G.rAt(y1);
  return [...left, ...V.ring(r0, yb, Math.PI, 0, 48), ...right, ...V.ring(r1, y1, 0, -Math.PI)];
}
function stemPoly(V, G) {
  const pts = G.side.filter(p => p[1] > 0.015 && p[0] < 0.06);
  return [...pts.map(p => V.p([p[0], p[1], 0])), ...pts.slice().reverse().map(p => V.p([-p[0], p[1], 0]))];
}
function peelPoly(V, g) {
  const e1 = g.frames.map(f => V.p(add(f.p, mul(f.W, f.hw)))), e2 = g.frames.map(f => V.p(sub(f.p, mul(f.W, f.hw))));
  return [...e1, ...e2.reverse()];
}

// ============================================================
// Garnish library: 3D primitives -> style-agnostic "plate" layers
// Each primitive paints: fill -> shading (hatch/stipple) -> contour -> highlight
// through a painter S, so one garnish works in every style.
// ============================================================
const GNAT = {
  'rind-orange': '#df6d1f', 'flesh-orange': '#f2a446', 'rind-lemon': '#e2b623', 'flesh-lemon': '#f0d96c',
  'rind-lime': '#5b8f30', 'flesh-lime': '#bdd468', 'rind-grapefruit': '#e4843f', 'flesh-grapefruit': '#e98276',
  pith: '#f7eedb', leaf: '#61814f', 'leaf-under': '#a3b78c', stem: '#7a7a45', cherry: '#4a0611', 'cherry-stem': '#6d5a2e', olive: '#7d8a33',
  pimento: '#c43a2a', berry: '#2a1230', brass: '#c9a456', bean: '#4b2d18', anise: '#7a4426', seed: '#b0702f',
  rosemary: '#4f6c47', wood: '#8a5a32', celery: '#c6d49a', 'celery-pale': '#e4e6c0', 'celery-shade': '#aebd84', 'celery-leaf': '#859c5c', 'celery-leaf-shade': '#6c8550', 'leaf-shade': '#4d6b42', onion: '#efe8d2',
};
const GRISO = {
  'rind-orange': '#ff6c2f', 'flesh-orange': '#ffb511', 'rind-lemon': '#ffb511', 'flesh-lemon': '#ffe800',
  'rind-lime': '#00a95c', 'flesh-lime': '#e3ed55', 'rind-grapefruit': '#ff6c2f', 'flesh-grapefruit': '#ff7477',
  pith: '#f3ecdf', leaf: '#4f9a6a', 'leaf-under': '#9cc7a4', stem: '#407060', cherry: '#a3122a', 'cherry-stem': '#407060', olive: '#93a03a',
  pimento: '#f15060', berry: '#5b3a78', brass: '#d39a1e', bean: '#7a4a2a', anise: '#a2552c', seed: '#e0a03a',
  rosemary: '#407060', wood: '#b0703a', celery: '#bcd58e', 'celery-pale': '#e4e7a6', 'celery-shade': '#bcd58e', 'celery-leaf': '#7fae6a', 'celery-leaf-shade': '#7fae6a', 'leaf-shade': '#4f9a6a', onion: '#e9dccb',
};
function ellPts(c, rx, ry, ang, n = 40) {
  const ca = Math.cos(ang), sa = Math.sin(ang), o = [];
  for (let i = 0; i < n; i++) { const t = TAU * i / n, x = rx * Math.cos(t), y = ry * Math.sin(t); o.push([c[0] + x * ca - y * sa, c[1] + x * sa + y * ca]); }
  return o;
}

// ---------- primitives ----------
function primRibbon(frames, rind, pith, flip, rand, opts = {}) {
  const out = [], P = (f, u) => add(f.p, mul(f.W, f.hw * u));
  for (let i = 0; i < frames.length - 1; i++) {
    const a = frames[i], b = frames[i + 1], N = mul(a.N, flip ? -1 : 1), front = dot(N, VIEW) > 0;
    const lit = dot(front ? N : mul(N, -1), LIGHT), mid = lerp3(a.p, b.p, 0.5);
    const stip = front && rand() < 0.75 ? [rand() * 1.5 - 0.75, rand()] : null;
    out.push({ c: mid, depth: dot(mid, VIEW), paint(V, S) {
      let o = S.fill([P(a, 1), P(b, 1), P(b, -1), P(a, -1)].map(V.p), front ? rind : pith, true);
      const us = lit < 0.05 ? [-0.6, -0.25, 0.1, 0.45] : lit < 0.3 ? [-0.35, 0.15] : lit < 0.5 ? [0.2] : [];
      for (const u of (opts.ribs || us)) o += S.hatch([V.p(P(a, u)), V.p(P(b, u))]);
      if (opts.ribs && lit < 0.3) o += S.hatch([V.p(P(a, -0.8)), V.p(P(b, -0.8))]);
      if (front && !opts.ribs) { for (const u of [0.78, -0.78]) o += S.tline([V.p(P(a, u)), V.p(P(b, u))], pith, 0.75); if (stip) o += S.dot(V.p(add(lerp3(a.p, b.p, stip[1]), mul(a.W, a.hw * stip[0])))); }
      o += S.contour([V.p(P(a, 1)), V.p(P(b, 1))]) + S.contour([V.p(P(a, -1)), V.p(P(b, -1))]);
      if (i === 0) o += S.contour([V.p(P(a, 1)), V.p(P(a, -1))], false, 0.75);
      if (i === frames.length - 2) o += S.contour([V.p(P(b, 1)), V.p(P(b, -1))], false, 0.75);
      return o;
    } });
  }
  return out;
}
function primBall(o) { // {c, a, b, dir, col, pimento, groove, hi, w}
  return { c: o.c, depth: dot(o.c, VIEW) + (o.bias || 0), paint(V, S) {
    const c = V.p(o.c); let rx = o.b * V.s, ry = o.b * V.s, ang = 0;
    if (o.dir && o.a) { const e = V.p(add(o.c, mul(o.dir, o.a))), dx = e[0] - c[0], dy = e[1] - c[1]; rx = Math.max(Math.hypot(dx, dy), ry * 0.9); ang = Math.atan2(dy, dx); }
    if (o.dimple) { rx = o.b * 1.13 * V.s; ry = o.b * 0.88 * V.s; }
    const body = o.dimple ? Array.from({ length: 56 }, (_, k) => { const f = TAU * k / 56, dn = 1 - 0.17 * Math.exp(-((Math.atan2(Math.sin(f - Math.PI / 2), Math.cos(f - Math.PI / 2)) / 0.32) ** 2)), fl = Math.sin(f) < 0 ? 0.94 : 1; return [c[0] + rx * Math.cos(f) * dn, c[1] - ry * Math.sin(f) * dn * fl]; }) : ellPts(c, rx, ry, ang), id = S.clip(body), R = Math.min(rx, ry);
    let out = S.fill(body, o.col), h = '';
    for (let k = 0; k < 7; k++) h += S.hatch(ellPts([c[0] - 0.42 * R, c[1] - 0.5 * R], rx * (1.04 + k * 0.07), ry * (1.04 + k * 0.07), ang, 36), true);
    out += `<g clip-path="url(#${id})">${h}</g>`;
    if (o.pimento) { const pc = V.p(sub(o.c, mul(o.dir, o.a * 0.8))); out += S.fill(ellPts(pc, R * 0.42, R * 0.36, ang), 'pimento') + S.contour(ellPts(pc, R * 0.42, R * 0.36, ang), true, 0.6); }
    if (o.groove) { const ca = Math.cos(ang), sa = Math.sin(ang), g = []; for (let i = 0; i <= 16; i++) { const t = -0.8 + 1.6 * i / 16, x = t * rx, y = 0.16 * ry * Math.sin(t * Math.PI * 1.2); g.push([c[0] + x * ca - y * sa, c[1] + x * sa + y * ca]); } out += S.contour(g, false, 1.1); }
    out += S.contour(body, true, o.w || 1);
    if (o.dimple) { const d = []; for (let i = 0; i <= 12; i++) { const t = -1 + 2 * i / 12; d.push([c[0] + t * rx * 0.24, c[1] - ry * 0.8 + (1 - t * t) * ry * 0.1]); } out += S.contour(d, false, 0.5); }
    if (o.hi !== false && R > 1.2) out += o.dimple ? S.hi(ellPts([c[0] - 0.42 * R, c[1] - 0.3 * R], R * 0.1, R * 0.05, -0.9, 12)) : S.hi(ellPts([c[0] - 0.36 * R, c[1] - 0.42 * R], R * 0.24, R * 0.12, -0.6, 16));
    return out;
  } };
}
function primStick(a, b, r, col, bias = 0) {
  const m = lerp3(a, b, 0.5);
  return { c: m, depth: dot(m, VIEW) + bias, paint(V, S) { return S.rod(V.p(a), V.p(b), Math.max(r * 2 * V.s, 0.8), col); } };
}
const shapeF = {
  mint: t => Math.pow(t, 0.5) * Math.pow(1 - t, 0.75) / 0.41,
  needle: t => Math.pow(Math.sin(Math.PI * Math.min(t * 1.05, 1)), 0.45),
  celery: t => { const b = Math.pow(t, 0.75) * Math.pow(1 - t, 0.4) / 0.476; return b * (1 - 0.42 * Math.exp(-(((t - 0.56) / 0.05) ** 2)) - 0.36 * Math.exp(-(((t - 0.8) / 0.045) ** 2))); },
  pod: t => Math.pow(t, 0.35) * Math.pow(1 - t, 0.5) / 0.42,
};
function primLeaf(o) { // {b,u,v,L,w,shape,col,shade,under,curl,bend,fold,teeth:[n,amp]}
  const n0 = cross(o.u, o.v), f = o.fold || 0;
  const mid = t => add(add(o.b, mul(o.u, o.L * t)), add(mul(n0, o.L * (o.curl || 0) * t * t), mul(o.v, o.L * (o.bend || 0) * Math.sin(Math.PI * t))));
  const tooth = t => o.teeth ? 1 + o.teeth[1] * Math.pow((t * o.teeth[0]) % 1, 1.8) * smoothstep(0.04, 0.18, t) * (1 - smoothstep(0.86, 1, t)) : 1;
  const half = t => o.w * shapeF[o.shape](clamp(t, 0, 1));
  const dir = s => norm(add(mul(o.v, s * Math.cos(f)), mul(n0, Math.sin(f))));
  const nrm = s => norm(add(mul(n0, Math.cos(f)), mul(o.v, -s * Math.sin(f))));
  const m5 = mid(0.5), needle = o.shape === 'needle';
  return { c: m5, depth: dot(m5, VIEW) + (o.bias || 0), paint(V, S) {
    const N = needle ? 20 : 72, M = [];
    for (let i = 0; i <= N; i++) M.push(mid(i / N));
    const Mp = M.map(V.p);
    const halves = [1, -1].map(s => {
      const d = dir(s), E = M.map((m, i) => add(m, mul(d, half(i / N) * tooth(i / N)))), nn = nrm(s), facing = dot(nn, VIEW) > 0;
      return { d, E, facing, lit: dot(facing ? nn : mul(nn, -1), LIGHT), depth: dot(add(m5, mul(d, o.w * 0.5)), VIEW) };
    }).sort((a, b) => a.depth - b.depth);
    const q = o.quiet, nv = needle ? 0 : o.shape === 'celery' ? (q ? 2 : 4) : o.shape === 'pod' ? 3 : (q ? 4 : 6), span = 0.74;
    const vein = (h, t0, sc) => { const p = []; for (let q = 0; q <= 1.001; q += 0.125) { const t = Math.min(t0 + q * 0.24, 0.98); p.push(V.p(add(mid(t), mul(h.d, half(t) * Math.pow(q, 0.8) * sc)))); } return p; };
    let out = '';
    for (const h of halves) {
      const col = !h.facing ? (o.under || o.col) : (h.lit < 0.35 && o.shade ? o.shade : o.col);
      out += S.fill([...Mp, ...h.E.map(V.p).reverse()], col, true);
      for (let k = 0; k < nv; k++) out += S.contour(vein(h, 0.08 + k * span / nv, 0.92), false, q ? 0.3 : 0.4);
      const dens = q ? (h.lit < 0.3 ? 1 : 0) : h.lit < 0.15 ? 3 : h.lit < 0.4 ? 2 : h.lit < 0.62 ? 1 : 0;
      for (let k = 0; k < nv; k++) for (let j = 1; j <= dens; j++) out += S.hatch(vein(h, 0.08 + (k + j / (dens + 1)) * span / nv, 0.86));
      if (needle && h.lit < 0.3) out += S.hatch(Mp.slice(2, N - 2));
      out += S.contour(h.E.map(V.p), false, needle ? 0.6 : q ? 0.55 : 0.8);
    }
    out += S.contour(Mp.slice(0, N - 2), false, needle ? 0.35 : q ? 0.4 : 0.6);
    return out;
  } };
}
function primPeel(o) { // {b, up, side, L, w, shape: 'almond'|'strip', twist, curl, bend, citrus}
  const N = o.helix ? 90 : o.shape === 'strip' ? 36 : 22, face0 = norm(cross(o.side, o.up));
  const rot = (v, ax, a) => add(add(mul(v, Math.cos(a)), mul(cross(ax, v), Math.sin(a))), mul(ax, dot(ax, v) * (1 - Math.cos(a))));
  const F = [];
  const hx = o.helix, P = [];
  for (let i = 0; i <= N; i++) {
    const u = i / N, th = hx ? hx.turns * TAU * u : 0;
    let p = add(add(o.b, mul(o.up, o.L * u)), mul(face0, -(o.bend || 0) * o.L * Math.sin(Math.PI * u)));
    if (hx) p = add(p, add(mul(o.side, hx.r * Math.cos(th)), mul(face0, hx.r * Math.sin(th))));
    P.push(p);
  }
  for (let i = 0; i <= N; i++) {
    const u = i / N, T = norm(sub(P[Math.min(i + 1, N)], P[Math.max(i - 1, 0)]));
    const sd0 = hx ? o.up : rot(o.side, o.up, (o.twist || 0) * u), sd = norm(sub(sd0, mul(T, dot(sd0, T)))), n = norm(cross(sd, T));
    const hw = o.shape === 'strip' ? o.w * Math.pow(Math.min(1, u * 7, (1 - u) * 7), 0.35) : o.w * Math.pow(Math.sin(Math.PI * u), 0.34) * (1 - 0.12 * u);
    F.push({ p: P[i], sd, n, hw });
  }
  const E = (f, v) => add(add(f.p, mul(f.sd, f.hw * v)), mul(f.n, -(o.curl || 0) * f.hw * v * v));
  const T = (f, v) => sub(E(f, v), mul(f.n, o.thick || 0.004));
  const rind = 'rind-' + o.citrus, out = [], step = o.helix ? 5 : o.shape === 'strip' ? 6 : 4;
  for (let i0 = 0; i0 < N; i0 += step) {
    const i1 = Math.min(N, i0 + step), mid = F[(i0 + i1) >> 1].p;
    out.push({ c: mid, depth: dot(mid, VIEW) + (o.bias || 0), paint(V, S) {
      let s = '';
      for (let i = i0; i < i1; i++) { const a = F[i], b = F[i + 1]; for (const v of [-1, 1]) s += S.fill([T(a, v), T(b, v), E(b, v), E(a, v)].map(V.p), 'pith', true); }
      let sb = '', sf = '';
      for (let i = i0; i < i1; i++) {
        const a = F[i], b = F[i + 1];
        for (const [v0, v1] of [[-1, 0], [0, 1]]) { let s = '';
          const q = [E(a, v0), E(b, v0), E(b, v1), E(a, v1)], g = norm(cross(sub(E(a, v1), E(a, v0)), sub(b.p, a.p))), front = dot(g, VIEW) > 0;
          const nf = front ? g : mul(g, -1), lit = dot(nf, LIGHT), P = q.map(V.p);
          s += S.fill(P, front ? rind : 'pith', true);
          const dens = lit < 0.12 ? 3 : lit < 0.4 ? 2 : lit < 0.6 ? 1 : 0;
          if (o.shape === 'strip') { for (let j = 1; j <= dens; j++) { const vv = v0 + (v1 - v0) * j / (dens + 1); s += S.hatch([V.p(E(a, vv)), V.p(E(b, vv))]); } }
          else if (front) { // citrus skin: pores, denser in shade, and the pale cut edge along the rim of the piece
            for (let j = 0; j < dens + 1; j++) { const h = Math.sin((i + 1) * 12.9898 + (v0 + 2) * 78.233 + j * 37.719) * 43758.5453, fu = h - Math.floor(h), fv = (h * 7.13) % 1; s += S.dot(V.p(E(fu < 0.5 ? a : b, lerp(v0, v1, 0.12 + 0.76 * Math.abs(fv))))); }
            const ev = v0 < 0 ? -1 : 1, ew = v0 < 0 ? 0.13 : 0.07; s += S.fill([E(a, ev), E(b, ev), E(b, ev * (1 - ew)), E(a, ev * (1 - ew))].map(V.p), 'pith', true);
          }
          if (front) sf += s; else sb += s;
        }
      }
      s += sb + sf;
      for (const v of [-1, 1]) s += S.contour(F.slice(i0, i1 + 1).map(f => V.p(E(f, v))), false, 0.85);
      if (i0 === 0 && o.shape === 'strip') s += S.contour([V.p(E(F[0], -1)), V.p(E(F[0], 1))], false, 0.7);
      if (i1 === N && o.shape === 'strip') s += S.contour([V.p(E(F[N], -1)), V.p(E(F[N], 1))], false, 0.7);
      return s;
    } });
  }
  return out;
}
const lerpF = (a, b) => ({ p: lerp3(a.p, b.p, 0.5), sd: norm(add(a.sd, b.sd)), n: norm(add(a.n, b.n)), hw: (a.hw + b.hw) / 2 });
function primStalk(frames) { // celery: rounded ribbed stalk, wide face to the viewer
  const out = [], P = (f, u) => add(f.p, mul(f.W, f.hw * u));
  const ribs = [-0.3, 0.45];
  for (let i = 0; i < frames.length - 1; i++) {
    const a = frames[i], b = frames[i + 1], mid = lerp3(a.p, b.p, 0.5);
    out.push({ c: mid, depth: dot(mid, VIEW), paint(V, S) {
      const q = (u0, u1) => [P(a, u0), P(b, u0), P(b, u1), P(a, u1)].map(V.p), ln = u => [V.p(P(a, u)), V.p(P(b, u))];
      let o = S.fill(q(1, -1), a.pale ? 'celery-pale' : 'celery', true);
      o += S.fill(q(0.5, 1), a.pale ? 'celery' : 'celery-shade', true);
      o += S.hi(q(-0.5, -0.32));
      for (const u of ribs) o += S.contour(ln(u), false, 0.35);
      o += S.hatch(ln(0.78));
      o += S.contour(ln(1), false, 0.75) + S.contour(ln(-1), false, 0.75);
      if (i === 0) o += S.contour([V.p(P(a, 1)), V.p(P(a, -1))], false, 0.75);
      if (i === frames.length - 2) o += S.contour([V.p(P(b, 1)), V.p(P(b, -1))], false, 0.75);
      return o;
    } });
  }
  return out;
}
function primMeniscus(c, ea, eb, ra, rb) { // front half of the liquid ring around something entering the surface
  const m = add(c, [0, 0.001, 0]);
  return { c: m, depth: dot(m, VIEW) + 0.012, paint(V, S) {
    const pts = []; for (let i = 0; i <= 24; i++) { const a = Math.PI * i / 24; pts.push(V.p(add(m, add(mul(ea, ra * Math.cos(a)), mul(eb, rb * Math.sin(a)))))); }
    return S.contour(pts, false, 0.6);
  } };
}
// sample a straight-ish stem by arc length, forcing a sample exactly at the waterline so prims split cleanly there
function stemSamples(len, n, sw) { const ss = Array.from({ length: n + 1 }, (_, i) => len * i / n); if (sw > 0 && sw < len) { ss.push(sw); ss.sort((x, y) => x - y); } return ss.filter((v, i, a) => !i || v - a[i - 1] > 1e-4); }

function primWheel(w) {
  return { c: w.c, depth: dot(w.c, VIEW), paint(V, S) {
    const ex = [Math.cos(w.yaw), 0, -Math.sin(w.yaw)], ey = [0, 1, 0], n = [Math.sin(w.yaw), 0, Math.cos(w.yaw)];
    const pt = (c, rho, a) => add(c, add(mul(ex, rho * Math.cos(a)), mul(ey, rho * Math.sin(a))));
    const circ = (c, rho, k = 72) => Array.from({ length: k }, (_, i) => V.p(pt(c, rho, TAU * i / k)));
    const back = sub(w.c, mul(n, w.d)), rind = 'rind-' + w.citrus, flesh = 'flesh-' + w.citrus;
    let o = S.fill(circ(back, w.r), rind);
    let side = ''; for (let k = 0; k < 40; k++) { const a = TAU * k / 40; side += S.hatch([V.p(pt(w.c, w.r, a)), V.p(pt(back, w.r, a))]); }
    o += side + S.contour(circ(back, w.r), true, 0.8);
    o += S.fill(circ(w.c, w.r), rind);
    for (let k = 0; k < 30; k++) { const a = TAU * k / 30 + 0.1, rr = w.r * (0.93 + 0.05 * ((k * 7) % 3) / 2); o += S.dot(V.p(pt(w.c, rr, a))); }
    o += S.fill(circ(w.c, w.r * 0.88), 'pith');
    const K = 10;
    for (let k = 0; k < K; k++) {
      const a0 = TAU * k / K + 0.06, a1 = TAU * (k + 1) / K - 0.06, am = (a0 + a1) / 2, wp = [V.p(pt(w.c, w.r * 0.1, am))];
      for (let i = 0; i <= 10; i++) wp.push(V.p(pt(w.c, w.r * 0.8, lerp(a0, a1, i / 10))));
      o += S.fill(wp, flesh);
      for (const f of [0.28, 0.5, 0.72]) { const a = lerp(a0, a1, f); o += S.hatch([V.p(pt(w.c, w.r * 0.3, lerp(am, a, 0.5))), V.p(pt(w.c, w.r * 0.74, a))]); }
      o += S.contour(wp, true, 0.45);
    }
    o += S.contour(circ(w.c, w.r * 0.88), true, 0.4) + S.contour(circ(w.c, w.r), true, 1);
    return o;
  } };
}

function primWedge(w) { // lengthwise citrus wedge: half-ellipse cut face, rind behind; xr clips it to one side of the slit
  const lo = (w.xr || [-1, 1])[0] * w.a, hi = (w.xr || [-1, 1])[1] * w.a;
  const c = w.cc || add(w.c, add(mul(w.ex, (lo + hi) / 2), mul(w.ey, w.b * 0.3)));
  return { c, depth: dot(w.c, VIEW) + 0.02 + (w.bias || 0), paint(V, S) {
    const at = (cc, x, y) => V.p(add(cc, add(mul(w.ex, x), mul(w.ey, y))));
    const yOf = (x, sx, sy) => w.b * sy * Math.sqrt(Math.max(0, 1 - (x / (w.a * sx)) ** 2));
    const span = sx => [Math.max(lo, -w.a * sx), Math.min(hi, w.a * sx)];
    const arc = (cc, sx, sy, k = 40) => { const [x0, x1] = span(sx), o = []; if (x1 <= x0) return o; for (let i = 0; i <= k; i++) { const x = lerp(x0, x1, i / k); o.push(at(cc, x, yOf(x, sx, sy))); } return o; };
    const shape = (cc, sx, sy) => { const A = arc(cc, sx, sy), [x0, x1] = span(sx); return A.length ? [...A, at(cc, x1, 0), at(cc, x0, 0)] : A; };
    const base = (cc, sx) => { const [x0, x1] = span(sx); return [at(cc, x0, 0), at(cc, x1, 0)]; };
    const inX = x => x >= lo - 1e-9 && x <= hi + 1e-9;
    const back = sub(w.c, mul(w.n, w.d)), rind = 'rind-' + w.citrus, flesh = 'flesh-' + w.citrus;
    let o = S.fill(shape(back, 1, 1), rind);
    for (let k = 0; k <= 28; k++) { const x = w.a * (-1 + 2 * k / 28); if (!inX(x)) continue; const y = yOf(x, 1, 1); o += S.hatch([at(w.c, x, y), at(back, x, y)]); }
    o += S.contour(arc(back, 1, 1), false, 0.8);
    for (let k = 0; k < 26; k++) { const x = w.a * (-0.95 + 1.9 * ((k * 0.618) % 1)); if (!inX(x)) continue; o += S.dot(at(back, x, 0.985 * yOf(x, 1, 1) + 0.002)); }
    o += S.fill(shape(w.c, 1, 1), rind) + S.fill(shape(w.c, 0.96, 0.9), 'pith');
    const fl = shape(w.c, 0.9, 0.8); o += S.fill(fl, flesh);
    for (const k of [0.38, 0.64]) o += S.contour(arc(w.c, 0.9 * (0.45 + k * 0.55), 0.8 * k, 30).slice(1, -1), false, 0.4);
    for (let i = 1; i < 15; i++) { const x = w.a * (-0.8 + 1.6 * i / 15); if (!inX(x) || !inX(x * 0.92)) continue; const y2 = 0.74 * w.b * Math.sqrt(Math.max(0, 1 - (x / (0.9 * w.a)) ** 2)); o += S.hatch([at(w.c, x * 0.92, 0.08 * w.b), at(w.c, x, y2)]); }
    o += S.tline([at(w.c, clamp(-0.86 * w.a, lo, hi), 0.03 * w.b), at(w.c, clamp(0.86 * w.a, lo, hi), 0.03 * w.b)], 'pith', 1.6);
    return o + S.contour(arc(w.c, 0.9, 0.8), false, 0.45) + S.contour(base(w.c, 0.9), false, 0.45) + S.contour(arc(w.c, 1, 1), false, 1) + S.contour(base(w.c, 1), false, 1);
  } };
}

// ---------- builders: place garnish on a drink ----------
function buildGarnish(M, name) {
  const G = M.G, rand = M.rand, prims = [];
  const grow = (y, x) => { M.top = Math.max(M.top, y); if (x !== undefined) M.extentR = Math.max(M.extentR, x); };
  const pickWith = (fruits) => {
    const P = [-(G.rimR + G.t * 0.5), G.rimY + 0.006, 0.02];
    const By = G.floorY + (M.fillY - G.floorY) * 0.24, B = [G.rAt(By) * 0.3, By, 0.03], d = norm(sub(B, P)), A = sub(P, mul(d, 0.075));
    const cuts = [0, ...fruits.map(f => f.t), 1], seg = t => lerp3(A, B, t);
    for (let i = 0; i < 20; i++) prims.push(primStick(seg(i / 20), seg((i + 1) / 20), 0.0042, 'brass', -0.02));
    prims.push(primBall({ c: A, b: 0.016, col: 'brass', w: 0.8 }));
    for (const f of fruits) prims.push(primBall({ c: lerp3(P, B, f.t), dir: d, ...f }));
    grow(A[1] + 0.03, Math.abs(A[0]) + 0.03);
  };
  const ribbon = (pts, W0, hw, taper, citrus, flipTest) => {
    const fr = makeRibbon(pts, W0, hw, taper);
    prims.push(...primRibbon(fr, 'rind-' + citrus, 'pith', flipTest(fr), rand));
    grow(Math.max(...pts.map(p => p[1] + hw + 0.02)), Math.max(...pts.map(p => Math.abs(p[0]) + hw + 0.03)));
  };
  const tucked = (th, L, top) => { // a point low against the inner wall at angle th, leaning on it
    const up = norm([Math.cos(th) * 0.16, 1, Math.sin(th) * 0.16]), by = Math.max(G.floorY + 0.02, top - L * up[1]);
    const r = Math.min(G.rAt(by), G.rAt(Math.min(top, G.rimY))) * 0.72;
    return { b: [r * Math.cos(th), by, r * Math.sin(th)], up, side: [-Math.sin(th), 0, Math.cos(th)] };
  };
  // where a citrus peel sits depends on the drink: floating flat on an ice-free drink, leaning on a big block or
  // sphere, or tucked between cubes / crushed ice and the wall
  const citrusPose = (L, th, lift) => {
    const ice = M.spec.ice || 'none', er = [Math.cos(th), 0, Math.sin(th)], et = [-Math.sin(th), 0, Math.cos(th)];
    if ((ice === 'block' && M.ice.length) || (ice === 'sphere' && M.spheres.length)) {
      let rc, yc;
      if (ice === 'block') { rc = M.ice[0].size[0] * 0.56; yc = M.iceTop - 0.015; }
      else { const sp = M.spheres[0]; yc = sp.c[1] + sp.r * 0.45; rc = sp.r * 0.9 + 0.012; }
      const lean = 0.38, up = norm(add(mul(er, -Math.sin(lean)), [0, Math.cos(lean), 0])), touch = add(mul(er, rc), [0, yc, 0]);
      let b = sub(touch, mul(up, L - 0.045));
      if (b[1] < G.floorY + 0.012) { const cut = (G.floorY + 0.012 - b[1]) / up[1]; b = add(b, mul(up, cut)); L -= cut; }
      return { b, up, side: mul(et, -1), L, mode: 'lean' };
    }
    if (ice === 'none' || M.iceTop === undefined) {
      const surf = M.foam ? M.foam.y1 : M.fillY, R = G.rAt(surf), cr = R * 0.22, c = [cr * Math.cos(0.7), surf + lift, cr * Math.sin(0.7)];
      L = Math.min(L, 2 * (R * 0.9 - cr));
      const up = norm([1, -0.06, 0.28]);
      return { b: sub(c, mul(up, L / 2)), up, side: norm(cross(up, [0, 1, 0])), L, mode: 'float' };
    }
    return { ...tucked(th, L, G.rimY + 0.06), L, mode: 'tuck' };
  };
  const tilt = (t, k) => { const up = t.mode === 'tuck' ? norm(add(t.up, mul(t.side, k))) : t.up; return { ...t, up, side: norm(sub(t.side, mul(up, dot(t.side, up)))) }; };
  if (name === 'peel') { // wide orange peel, curled
    const t = tilt(citrusPose(clamp(G.rimR * 0.75, 0.15, 0.22), (M.spec.ice === 'block' || M.spec.ice === 'sphere') ? 1.15 : 0.55, 0.008), -0.45);
    prims.push(...primPeel({ ...t, w: t.L * 0.25, shape: 'almond', twist: t.mode === 'float' ? 0.15 : 0.8, curl: t.mode === 'float' ? 0.8 : 0.95, bend: t.mode === 'float' ? 0 : 0.06, citrus: 'orange', thick: 0.008 }));
    grow(G.rimY + 0.09);
  }
  if (name === 'twist') { // lemon corkscrew
    const t = tilt(citrusPose(clamp(G.rimR * 0.6, 0.13, 0.18), (M.spec.ice === 'block' || M.spec.ice === 'sphere') ? 1.9 : 2.2, -0.004), 0.35);
    prims.push(...primPeel({ ...t, w: 0.017, shape: 'strip', helix: { r: 0.024, turns: 1.35 * t.L / 0.16 }, citrus: 'lemon', thick: 0.003 }));
    grow(G.rimY + 0.09);
  }
  if (name.startsWith('wheel')) {
    const citrus = name.split('-')[1], r = clamp(G.rimR * 0.44, 0.1, 0.14);
    const w = { citrus, c: [G.rimR + G.t / 2, G.rimY - 0.012, 0], r, yaw: -0.5, d: 0.02 };
    prims.push(primWheel(w)); grow(w.c[1] + r + 0.02, w.c[0] + r + 0.04);
  }
  if (name === 'cherry') pickWith([{ t: 0.7, b: 0.04, col: 'cherry', dimple: true }]);
  if (name === 'olives') pickWith([0.46, 0.63, 0.8].map(t => ({ t, a: 0.05, b: 0.038, col: 'olive', pimento: true })));
  if (name === 'onions') pickWith([0.48, 0.65, 0.82].map(t => ({ t, b: 0.035, col: 'onion' })));
  if (name === 'berry') {
    const rest = Math.max(M.fillY, M.iceTop || 0), c = [-G.rAt(M.fillY) * 0.25, Math.min(rest, G.rimY + 0.02) + 0.03, G.rAt(M.fillY) * 0.25], n = 34;
    for (let i = 0; i < n; i++) { const yy = 1 - 2 * (i + 0.5) / n, rr = Math.sqrt(1 - yy * yy), a = i * 2.39996; prims.push(primBall({ c: add(c, [0.03 * rr * Math.cos(a), 0.037 * yy, 0.03 * rr * Math.sin(a)]), b: 0.0135, col: 'berry', w: 0.7 })); }
    grow(c[1] + 0.06);
  }
  const herbBase = (depth) => { const rest = Math.max(M.fillY, Math.min(M.iceTop || 0, G.rimY)), r = G.rAt(Math.min(rest, G.rimY)); return { y: rest - depth, r }; };
  if (name === 'mint') { // three short tops bunched together, stems down in the drink
    const hb = herbBase(0.075), face = norm([0, 0.5, 0.87]), ctr = [-hb.r * 0.22, hb.y, -hb.r * 0.3];
    [[0.6, 0.12, 0], [2.5, 0.1, 1], [4.4, 0.105, 2]].forEach(([ak, len, k]) => {
      const up = norm([0.32 * Math.cos(ak), 1, 0.32 * Math.sin(ak)]), base = add(ctr, [0.012 * Math.cos(ak), 0, 0.012 * Math.sin(ak)]);
      const S0 = s => add(base, mul(up, s)), ss = stemSamples(len, 8, (M.fillY - base[1]) / up[1]);
      for (let i = 0; i < ss.length - 1; i++) prims.push(primStick(S0(ss[i]), S0(ss[i + 1]), 0.0034, 'stem', -0.004));
      const leafAt = (s, phi, el, L, fold, curl) => {
        const o3 = [Math.cos(phi), 0, Math.sin(phi)], out = norm(sub(o3, mul(up, dot(o3, up))));
        const u = norm(add(mul(out, Math.cos(el)), mul(up, Math.sin(el))));
        let nt = norm(add(mul(up, 0.55), mul(face, 0.85))); nt = norm(sub(nt, mul(u, dot(nt, u))));
        const pet = add(S0(s), mul(u, 0.01));
        prims.push(primStick(S0(s), pet, 0.0026, 'stem', 0.001));
        prims.push(primLeaf({ b: pet, u, v: cross(nt, u), L, w: L * 0.54, shape: 'mint', teeth: [9, 0.12], col: 'leaf', shade: 'leaf-shade', under: 'leaf-under', curl, fold, bend: 0.06 * (rand() - 0.5), quiet: true }));
      };
      const p0 = ak + 0.4 + k * 0.7;
      leafAt(len - 0.05, p0, 0.2, 0.092, 0.32, -0.28); leafAt(len - 0.05, p0 + Math.PI, 0.2, 0.086, 0.32, -0.28);
      leafAt(len - 0.016, p0 + 1.5, 0.75, 0.06, 0.48, -0.12); leafAt(len - 0.016, p0 + 1.5 + Math.PI, 0.75, 0.056, 0.48, -0.12);
      leafAt(len, p0, 1.3, 0.03, 0.85, 0); leafAt(len, p0 + Math.PI, 1.3, 0.027, 0.85, 0);
    });
    grow(hb.y + 0.2, hb.r + 0.1);
  }
  if (name === 'rosemary') { // two short tips, mostly in the drink
    const hb = herbBase(0.07), ctr = [-hb.r * 0.2, hb.y, -hb.r * 0.32];
    [[0.3, 0.17], [2.6, 0.15]].forEach(([ak, len]) => {
      const up = norm([0.28 * Math.cos(ak), 1, 0.2 * Math.sin(ak)]), base = add(ctr, [0.01 * Math.cos(ak), 0, 0.01 * Math.sin(ak)]);
      const S0 = s => add(base, mul(up, s)), ss = stemSamples(len, 8, (M.fillY - base[1]) / up[1]);
      for (let i = 0; i < ss.length - 1; i++) prims.push(primStick(S0(ss[i]), S0(ss[i + 1]), 0.003, 'wood', -0.004));
      let phi = ak; for (let s = len * 0.3; s < len - 0.003; s += 0.0068) {
        const o3 = [Math.cos(phi), 0, Math.sin(phi)], out = norm(sub(o3, mul(up, dot(o3, up)))), u = norm(add(mul(out, 0.72), mul(up, 0.7))), side = norm(cross(up, out)), v = norm(sub(side, mul(u, dot(side, u))));
        prims.push(primLeaf({ b: S0(s), u, v, L: 0.04 * (1 - 0.45 * (s / len) ** 3), w: 0.0055, shape: 'needle', col: 'rosemary', under: 'leaf-under', curl: 0.05 }));
        phi += 2.4;
      }
    });
    grow(hb.y + 0.2, hb.r + 0.06);
  }
  if (name === 'anise') {
    const top = M.iceTop || M.fillY, c = [0.02, top + 0.012, 0.05], nrm = norm([0.1, 0.7, 0.7]), e1 = norm(cross([0, 0, 1], nrm)), e2 = cross(nrm, e1);
    for (let k = 0; k < 8; k++) {
      const a = TAU * k / 8 + 0.2, u = add(mul(e1, Math.cos(a)), mul(e2, Math.sin(a))), v = cross(nrm, u);
      prims.push(primLeaf({ b: add(c, mul(u, 0.006)), u, v, L: 0.054, w: 0.018, shape: 'pod', col: 'anise', under: 'anise', curl: 0.12, bias: 0.001 }));
      if (k % 2 === 0) prims.push(primBall({ c: add(add(c, mul(u, 0.033)), mul(nrm, 0.007)), dir: u, a: 0.011, b: 0.008, col: 'seed', w: 0.6, bias: 0.01 }));
    }
    prims.push(primBall({ c: add(c, mul(nrm, 0.004)), b: 0.008, col: 'anise', w: 0.7, bias: 0.02 }));
    grow(c[1] + 0.06);
  }
  if (name.startsWith('wedge')) { // slit onto the right of the rim, cut face toward the viewer
    const citrus = name.split('-')[1], th = 0.32, er = [Math.cos(th), 0, Math.sin(th)], et = [-Math.sin(th), 0, Math.cos(th)];
    const a = clamp(G.rimR * 0.5, 0.09, 0.13), b = a * 0.62, ex = norm(add(er, [0, 0.1, 0])), ey = norm(cross(et, ex));
    const c = add(mul(er, G.rimR + G.t * 0.5), [0, G.rimY - b * 0.22, 0]), w = { c, ex, ey, n: et, a, b, d: 0.026, citrus };
    prims.push(primWedge({ ...w, xr: [-1, 0], cc: add(mul(er, G.rimR - a * 0.45), [0, G.rimY - 0.01, 0]) }), primWedge({ ...w, xr: [0, 1] }));
    grow(c[1] + b + 0.03, Math.abs(c[0]) + a + 0.03);
  }
  if (name === 'celery') {
    const hw0 = 0.027, th = -2.2, Rc = G.rimR - hw0 * 1.2;
    const base = [G.rAt(G.floorY + 0.02) * 0.1, G.floorY + 0.018, G.rAt(G.floorY + 0.02) * -0.15], rest = [Rc * Math.cos(th), G.rimY, Rc * Math.sin(th)];
    const up = norm(sub(rest, base)), len = Math.hypot(...sub(rest, base)) + 0.1, face = [0, 0.3, 0.95];
    const side0 = norm(cross(up, face)), at = s => add(add(base, mul(up, s)), mul(side0, -0.01 * Math.max(0, (s - len + 0.1) / 0.1) ** 2));
    const ss = stemSamples(len, 44, (M.fillY - base[1]) / up[1]), pts = ss.map(at);
    const fr = makeRibbon(pts, [1, 0, 0.3], hw0, 1);
    fr.forEach((f, i) => { const u = ss[i] / len; f.hw = hw0 * (1 - 0.3 * u * u); f.pale = u < 0.5; });
    prims.push(...primStalk(fr));
    const wi = ss.findIndex(v => Math.abs(base[1] + up[1] * v - M.fillY) < 1e-6);
    if (wi > 0) { const f = fr[wi], hz = v => norm([v[0], 0, v[2]]); prims.push(primMeniscus(f.p, hz(f.W), hz(f.N), f.hw * 1.12, f.hw * 0.55)); }
    const tip = pts[pts.length - 1];
    grow(tip[1] + 0.04, Math.abs(tip[0]) + 0.06);
  }
  if (name === 'beans') {
    const y = (M.foam ? M.foam.y1 : M.fillY) + 0.008;
    [[-0.075, 0.03, 0.3], [0, 0.07, -0.25], [0.075, 0.03, 0.9]].forEach(([x, z, a]) => prims.push(primBall({ c: [x, y, z], dir: [Math.cos(a), 0, Math.sin(a)], a: 0.024, b: 0.016, col: 'bean', groove: true, w: 0.8 })));
  }
  return prims;
}

// ============================================================
// Renderers: B (engraved spec card) and C (riso overprint)
// ============================================================
const xy = (a, b) => `x1="${f2(a[0])}" y1="${f2(a[1])}" x2="${f2(b[0])}" y2="${f2(b[1])}"`;
// ============================================================
// Painters: how each style inks a garnish "plate"
// ============================================================
function painterEngraved(id, INK, PAPER) {
  let n = 0; const S = { defs: '', tint: null };
  const col = k => { let c = mix(GNAT[k] || k, PAPER, 0.1); return S.tint ? mix(c, S.tint, S.tintAmt || 0.4) : c; };
  const op = () => S.tint ? 0.5 : 1;
  S.fill = (pts, k, seam) => `<path d="${D(pts, 1)}" fill="${col(k)}"${seam ? ` stroke="${col(k)}" stroke-width=".8" stroke-linejoin="round"` : ' transform="translate(.4 .3)"'}/>`;
  S.hatch = (pts, closed) => `<path d="${D(pts, closed)}" fill="none" stroke="${INK}" stroke-width=".3" stroke-opacity="${f2(0.8 * op())}"/>`;
  S.contour = (pts, closed, w = 1) => `<path d="${D(pts, closed)}" fill="none" stroke="${INK}" stroke-width="${f2(0.62 * w)}" stroke-opacity="${op()}" stroke-linejoin="round" stroke-linecap="round"/>`;
  S.tline = (pts, k, w) => `<path d="${D(pts)}" fill="none" stroke="${col(k)}" stroke-width="${w}"/>`;
  S.dot = p => `<circle cx="${f2(p[0])}" cy="${f2(p[1])}" r=".38" fill="${INK}" fill-opacity="${f2(0.65 * op())}"/>`;
  S.hi = pts => `<path d="${D(pts, 1)}" fill="#fffdf6" fill-opacity="${f2(0.9 * op())}"/>`;
  S.clip = pts => { const cid = id + 'c' + (n++); S.defs += `<clipPath id="${cid}"><path d="${D(pts, 1)}"/></clipPath>`; return cid; };
  S.rod = (a, b, w, k) => `<line ${xy(a, b)} stroke="${INK}" stroke-opacity="${op()}" stroke-width="${f2(w + 1.1)}"/><line ${xy(a, b)} stroke="${col(k)}" stroke-width="${f2(w)}"/>`;
  return S;
}
function painterRiso(id, KEY, PAPER) {
  let n = 0; const S = { defs: '', tint: null };
  const col = k => { const c = k === 'pith' ? PAPER : (GRISO[k] || k); return S.tint ? mix(c, S.tint, S.tintAmt || 0.35) : c; };
  const mis = ' transform="translate(.65 -.5)"';
  S.fill = (pts, k, seam) => `<path d="${D(pts, 1)}" fill="${col(k)}"${seam ? ` stroke="${col(k)}" stroke-width=".45"` : ''}/>`;
  S.hatch = (pts, closed) => `<path d="${D(pts, closed)}" fill="none" stroke="${KEY}" stroke-width=".45"${mis}/>`;
  S.contour = (pts, closed, w = 1) => `<path d="${D(pts, closed)}" fill="none" stroke="${KEY}" stroke-width="${f2(0.42 * w)}" stroke-opacity=".6" stroke-linejoin="round"${mis}/>`;
  S.tline = (pts, k, w) => `<path d="${D(pts)}" fill="none" stroke="${col(k)}" stroke-width="${w}"/>`;
  S.dot = p => `<circle cx="${f2(p[0])}" cy="${f2(p[1])}" r=".6" fill="${KEY}"${mis}/>`;
  S.hi = pts => `<path d="${D(pts, 1)}" fill="${PAPER}"/>`;
  S.clip = pts => { const cid = id + 'c' + (n++); S.defs += `<clipPath id="${cid}"><path d="${D(pts, 1)}"/></clipPath>`; return cid; };
  S.rod = (a, b, w, k) => `<line ${xy(a, b)} stroke="${col(k)}" stroke-width="${f2(w + 0.4)}"/>`;
  return S;
}
// crushed ice: frost over the body, a mound above the rim, shards on the front and on top
function crushedFrost(M, V, rand, paper, dots) {
  const G = M.G, cr = M.crushed; let o = `<path d="${D(liquidPoly(V, G, G.floorY, Math.min(M.fillY, cr.top)), 1)}" fill="${paper}" fill-opacity="${f2(lerp(0.42, 0.18, M.opacity))}"/>`;
  if (cr.top > M.fillY) o += `<path d="${D(liquidPoly(V, G, M.fillY, cr.top), 1)}" fill="${paper}" fill-opacity=".88"/>`;
  let st = ''; for (let i = 0; i < 240; i++) { const y = lerp(G.floorY + 0.02, cr.top, rand()), a = 0.1 + rand() * (Math.PI - 0.2), r = G.rAt(y) * Math.sqrt(rand()), q = V.p([r * Math.cos(a), y, r * Math.sin(a)]); st += `M${f2(q[0])} ${f2(q[1])}h.01`; }
  return o + `<path d="${st}" stroke="${dots}" stroke-width=".7" stroke-linecap="round" stroke-opacity=".35"/>`;
}
function crushedDome(M, V, rand, fill, ink, shard) {
  const cr = M.crushed, pts = [];
  for (let i = 0; i <= 48; i++) { const x = -cr.Rt + 2 * cr.Rt * i / 48; pts.push(V.p([x, cr.top + cr.h * (1 - (x / cr.Rt) ** 2), 0])); }
  let o = `<path d="${D([...pts, ...V.ring(cr.Rt, cr.top, 0, Math.PI, 48)], 1)}" fill="${fill}" stroke="${ink}" stroke-width=".55" stroke-linejoin="round"/>`;
  let st = ''; for (let i = 0; i < 90; i++) { const rho = Math.sqrt(rand()) * cr.Rt * 0.95, th = rand() * TAU, q = V.p([rho * Math.cos(th), cr.top + cr.h * (1 - (rho / cr.Rt) ** 2), rho * Math.sin(th)]); st += `M${f2(q[0])} ${f2(q[1])}h.01`; }
  o += `<path d="${st}" stroke="${ink}" stroke-width=".7" stroke-linecap="round" stroke-opacity=".4"/>`;
  return o + M.ice.filter(p => p.kind === 'shard' && p.c[1] > cr.top).sort((a, b) => dot(a.c, VIEW) - dot(b.c, VIEW)).map(p => shard(p, true)).join('');
}
// where a garnish primitive lives: 'sub' (in the liquid), 'in' (inside the bowl, above the liquid), 'top' (above the rim / outside)
function primClass(M, p) {
  const G = M.G, [x, y, z] = p.c;
  const inside = y < G.rimY && Math.hypot(x, z) < G.rAt(clamp(y, G.floorY, G.rimY)) + 0.004;
  return !inside ? 'top' : y < M.fillY ? 'sub' : 'in';
}
function paintPrim(M, S, V, p, cls) {
  S.tint = cls === 'sub' ? M.colorAt(p.c[1]) : null; S.tintAmt = lerp(0.4, 0.92, M.opacity);
  const o = p.paint(V, S); S.tint = null; return o;
}
function paintPrims(M, S, V) { // garnish outside the bowl, drawn over the glass
  return M.prims.filter(p => primClass(M, p) === 'top').sort((a, b) => a.depth - b.depth).map(p => paintPrim(M, S, V, p, 'top')).join('');
}
// everything inside the bowl (ice, spheres, garnish) sorted back-to-front; garnish runs are wrapped by `wrap`
function paintInside(M, S, V, ice, sphere, wrap = s => s) {
  const items = [];
  for (const piece of M.ice) items.push({ d: dot(piece.c, VIEW), f: () => ice(piece) });
  M.spheres.forEach((sp, i) => items.push({ d: dot(sp.c, VIEW), f: () => sphere(sp, i) }));
  for (const p of M.prims) { const k = primClass(M, p); if (k === 'top' || (k === 'sub' && M.opaque)) continue; items.push({ d: p.depth, g: 1, f: () => paintPrim(M, S, V, p, k) }); }
  items.sort((a, b) => a.d - b.d);
  let o = '', buf = '';
  for (const it of items) { if (it.g) { buf += it.f(); continue; } if (buf) { o += wrap(buf); buf = ''; } o += it.f(); }
  return o + (buf ? wrap(buf) : '');
}
function cropBox(M, V, W, H) {
  if (!M.prims.length) return null;
  let pts = M.prims.filter(p => p.c[1] > M.fillY - 0.02).map(p => V.p(p.c)); if (!pts.length) pts = M.prims.map(p => V.p(p.c)); let x0 = Math.min(...pts.map(p => p[0])), x1 = Math.max(...pts.map(p => p[0])), y0 = Math.min(...pts.map(p => p[1])), y1 = Math.max(...pts.map(p => p[1]));
  const cx = (x0 + x1) / 2, cy = (y0 + y1) / 2; let w = Math.max(x1 - x0, (y1 - y0) * 0.75) * 1.45 + 30; w = Math.min(w, W); const h = w / 0.75;
  return [clamp(cx - w / 2, 0, W - w), clamp(cy - h / 2, 0, H - h), w, h].map(f2).join(' ');
}
function gradDef(id, V, M, PAPER, pm) {
  const G = M.G, y0 = V.p([0, G.floorY, 0])[1], y1 = V.p([0, M.fillY, 0])[1];
  return `<linearGradient id="${id}lg" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1="${f2(y0)}" y2="${f2(y1)}">` + M.gradient.map(([u, c]) => `<stop offset="${u}" stop-color="${mix(c, PAPER, pm)}"/>`).join('') + `</linearGradient>`;
}
const bandOf = (V, prof, a, b, mod) => [...meridian(V, prof, a, mod), ...meridian(V, prof, b, mod).reverse()];

// glass surface ornament (flutes / facets / kiriko) as line sets, shared by both styles
function glassOrnament(V, G) {
  const g = G.g, lines = [], light = [], fills = [];
  if (g.flutes) {
    const fl = g.flutes, sp = G.side.filter(p => p[1] >= fl.y0 && p[1] <= fl.y1 - 0.035);
    for (let k = 0; k < fl.n; k++) {
      const th = (2 * k + 1) * Math.PI / fl.n; if (Math.sin(th) < 0.04) continue;
      lines.push(meridian(V, sp, th, G.modR));
      const sh = th - Math.PI / fl.n * 0.55; if (Math.cos(sh) > 0.15) light.push(meridian(V, sp, sh, G.modR));
      if (k % 2 === 0) { const c2 = th + 2 * Math.PI / fl.n; fills.push([bandOf(V, sp, Math.max(th, 0.01), Math.min(c2, Math.PI - 0.01), G.modR), Math.max(0, Math.cos((th + c2) / 2))]); }
    }
    const top = []; for (let i = 0; i <= 260; i++) { const th = lerp(0.02, Math.PI - 0.02, i / 260), y = fl.y1 - 0.04 + 0.034 * Math.sqrt(G.ribAt(th)); const r = G.modR(G.rOut(y), y, th); top.push(V.p([r * Math.cos(th), y, r * Math.sin(th)])); }
    lines.push(top);
  }
  if (g.facets) {
    const f = g.facets, a = TAU / f.n, sp = G.side.filter(p => p[1] >= Math.max(f.y0, 0.006) && p[1] <= f.y1);
    for (let k = 0; k <= f.n; k++) {
      const th = k * a; if (Math.sin(th) > 0.04) lines.push(meridian(V, sp, th, G.modR));
      const cm = th + a / 2; if (Math.sin(cm) > 0 && Math.cos(cm) > 0.2) for (const u of [0.33, 0.66]) light.push(meridian(V, sp, th + a * u, G.modR));
      if (k % 2 === 0 && Math.sin(cm) > 0) fills.push([bandOf(V, sp, th, th + a, G.modR), Math.max(0, Math.cos(cm))]);
    }
    const top = []; for (let i = 0; i <= 120; i++) { const th = Math.PI * i / 120, r = G.modR(G.rOut(f.y1), f.y1, th); top.push(V.p([r * Math.cos(th), f.y1, r * Math.sin(th)])); }
    lines.push(top);
  }
  if (g.kiriko) {
    const kk = g.kiriko, dl = TAU / kk.n, al = 1 / G.rOut((kk.y0 + kk.y1) / 2), ys = Array.from({ length: 61 }, (_, i) => lerp(kk.y0, kk.y1, i / 60));
    for (let k = 0; k < kk.n; k++) for (const sg of [1, -1]) {
      let run = [];
      for (const y of ys) { const th = k * dl + sg * al * (y - kk.y0); if (Math.sin(th) > 0.03) { const r = G.rOut(y); run.push(V.p([r * Math.cos(th), y, r * Math.sin(th)])); } else { if (run.length > 1) lines.push(run); run = []; } }
      if (run.length > 1) lines.push(run);
    }
    for (const y of [kk.y0, kk.y1, kk.y1 + 0.02]) lines.push(V.ring(G.rOut(y), y, 0.02, Math.PI - 0.02));
    for (let m = 1; ; m++) {
      const y = kk.y0 + m * dl / (2 * al); if (y > kk.y1 - 0.03) break;
      for (let k = 0; k < kk.n; k++) {
        const th = k * dl + m * dl / 2 + dl / 2; if (Math.sin(th) < 0.2) continue; const r = G.rOut(y), d = 0.017;
        const P = (yy, tt) => V.p([r * Math.cos(tt), yy, r * Math.sin(tt)]);
        light.push([P(y - d, th), P(y + d, th)], [P(y, th - d / r), P(y, th + d / r)], [P(y - d * 0.7, th - d * 0.7 / r), P(y + d * 0.7, th + d * 0.7 / r)], [P(y + d * 0.7, th - d * 0.7 / r), P(y - d * 0.7, th + d * 0.7 / r)]);
      }
    }
  }
  return { lines, light, fills };
}

// ============================================================
// B — Engraved spec card
// ============================================================
function svgEngraved2(M, id, crop) {
  const W = 300, H = 400, PAPER = '#f1ece1', INK = '#1d1a16', G = M.G, g = G.g, spec = M.spec, rand = rng(hash(spec.name + 'e'));
  const V = makeView(M, { x: 34, y: 50, w: 232, h: 236 });
  const S = painterEngraved(id, INK, PAPER), sil = silhouette(V, G), rs = G.rAt(M.fillY);
  const layers = M.layer ? [[G.floorY, M.layer.y, M.color], [M.layer.y, M.fillY, M.layer.color]] : [[G.floorY, M.fillY, M.color]];
  const topCol = M.colorAt(M.fillY);
  let defs = `<clipPath id="${id}s"><path d="${D(sil, 1)}"/></clipPath>`, o = '';
  o += `<rect width="${W}" height="${H}" fill="${PAPER}"/>`;
  o += `<rect x="10.5" y="10.5" width="${W - 21}" height="${H - 21}" fill="none" stroke="${INK}" stroke-width=".5" stroke-opacity=".7"/><rect x="13.5" y="13.5" width="${W - 27}" height="${H - 27}" fill="none" stroke="${INK}" stroke-width=".3" stroke-opacity=".5"/>`;
  o += `<g font-family="IBM Plex Mono" font-size="6.6" letter-spacing="1.4" fill="${INK}"><text x="26" y="34">Nº ${spec.no}</text><text x="${W - 26}" y="34" text-anchor="end">${G.label.toUpperCase()}</text></g>`;
  const base = V.p([0, 0, G.R0]);
  for (let i = 0; i < 7; i++) { const y = base[1] - 1.6 + i * 1.7, w = (G.R0 * V.s) * (1.25 - i * 0.14); o += `<line x1="${f2(V.cx - w * 0.75)}" x2="${f2(V.cx + w * 1.1)}" y1="${f2(y)}" y2="${f2(y)}" stroke="${INK}" stroke-width=".4" stroke-opacity="${f2(0.55 - i * 0.06)}"/>`; }
  o += `<path d="${D(sil, 1)}" fill="#fbf8f2" fill-opacity=".7"/>`;
  if (G.stemmed) {
    o += `<path d="${D(V.ring(G.R0, 0.006, 0, TAU), 1)}" fill="#f8f5ee" stroke="${INK}" stroke-width=".7"/>`;
    for (const k of [0.55, 0.75, 0.9]) o += `<path d="${D(V.ring(G.R0 * k, 0.012, 0.15, Math.PI - 0.15))}" fill="none" stroke="${INK}" stroke-width=".35" stroke-opacity=".5"/>`;
    o += `<path d="${D(stemPoly(V, G), 1)}" fill="#f8f5ee" stroke="${INK}" stroke-width=".8"/>`;
    o += `<path d="${D(meridian(V, G.side.filter(p => p[1] > 0.04 && p[1] < g.stemTop), 0.4))}" fill="none" stroke="${INK}" stroke-width=".3" stroke-opacity=".6"/>`;
    if (g.knop) { const k = g.knop, kp = G.side.filter(p => p[1] > k.y - k.h / 2 && p[1] < k.y + k.h / 2); for (let j = 1; j < k.facets / 2; j++) o += `<path d="${D(meridian(V, kp, j * TAU / k.facets, G.modR))}" fill="none" stroke="${INK}" stroke-width=".45"/>`; }
  } else {
    for (let y = 0.035; y < G.floorY - 0.01; y += 0.035) o += `<path d="${D(V.ring(G.rOut(y) - 0.004, y, 0.05, Math.PI - 0.05))}" fill="none" stroke="${INK}" stroke-width=".35" stroke-opacity=".45"/>`;
    o += `<path d="${D(V.ring(G.inner[1][0], G.floorY, 0, TAU), 1)}" fill="none" stroke="${INK}" stroke-width=".5" stroke-opacity=".6"/>`;
  }
  if (M.gradient) defs += gradDef(id, V, M, PAPER, 0.06);
  // liquid
  layers.forEach(([y0, y1, col], li) => {
    const poly = liquidPoly(V, G, y0, y1), lp = innerBetween(G, y0, y1, 0), LD = mix(M.colorAt((y0 + y1) / 2), INK, 0.5);
    defs += `<clipPath id="${id}l${li}"><path d="${D(poly, 1)}"/></clipPath>`;
    o += `<path d="${D(poly, 1)}" fill="${M.gradient ? `url(#${id}lg)` : mix(col, PAPER, 0.06)}"/>`;
    o += `<g clip-path="url(#${id}l${li})" fill="none" stroke="${LD}" stroke-width=".5">` + [0.035, 0.08, 0.13, 0.19, 0.26, 0.34, 0.43, 0.54, 0.68, Math.PI - 0.04, Math.PI - 0.1, Math.PI - 0.18].map(ph => `<path d="${D(meridian(V, lp, ph))}"/>`).join('') + `</g>`;
  });
  if (M.layer) o += `<path d="${D(V.ring(G.rAt(M.layer.y), M.layer.y, 0.05, Math.PI - 0.05))}" fill="none" stroke="${INK}" stroke-width=".4" stroke-dasharray="1.2 1.4" stroke-opacity=".7"/>`;
  for (const b of M.bubbles) { const c = V.p(b.c); o += `<circle cx="${f2(c[0])}" cy="${f2(c[1])}" r="${f2(b.r * V.s)}" fill="${PAPER}" fill-opacity=".45" stroke="${hex2rgb(M.color).reduce((a, b) => a + b) < 200 ? mix(PAPER, M.color, 0.25) : mix(M.color, INK, 0.55)}" stroke-width=".4"/>`; }
  let surfY = M.fillY;
  if (M.foam) {
    const fp = liquidPoly(V, G, M.foam.y0, M.foam.y1), fr = G.rAt(M.foam.y1); surfY = M.foam.y1;
    const fc = spec.foamColor || '#f3ecd9', fSide = mix(fc, '#a88a58', 0.3), fTop = mix(fc, '#c4ad80', 0.14);
    o += `<path d="${D(fp, 1)}" fill="${fSide}" stroke="${INK}" stroke-width=".55"/>`;
    let sd = ''; for (let i = 0; i < 220; i++) { const a = 0.08 + rand() * (Math.PI - 0.16), y = lerp(M.foam.y0, M.foam.y1, Math.pow(rand(), 0.7)), q = V.p([G.rAt(y) * Math.cos(a), y, G.rAt(y) * Math.sin(a)]); sd += `M${f2(q[0])} ${f2(q[1])}h.01`; }
    o += `<path d="${sd}" stroke="${INK}" stroke-width=".7" stroke-linecap="round" stroke-opacity=".5"/>`;
    o += `<path d="${D(V.ring(fr, surfY, 0, TAU), 1)}" fill="${fTop}" stroke="${INK}" stroke-width=".6"/>`;
    let st = ''; for (let i = 0; i < 320; i++) { const a = rand() * TAU, rr = Math.sqrt(rand()) * fr * 0.95, q = V.p([rr * Math.cos(a), surfY, rr * Math.sin(a)]); st += `M${f2(q[0])} ${f2(q[1])}h.01`; }
    o += `<path d="${st}" stroke="${INK}" stroke-width=".75" stroke-linecap="round" stroke-opacity=".42"/>`;
    let bb = ''; for (let i = 0; i < 34; i++) { const a = 0.15 + rand() * (Math.PI - 0.3), rr = fr * (0.8 + 0.17 * rand()), q = V.p([rr * Math.cos(a), surfY, rr * Math.sin(a)]), r = 0.5 + rand() * 1.1; bb += `M${f2(q[0] - r)} ${f2(q[1])}a${f2(r)} ${f2(r * 0.7)} 0 1 0 ${f2(2 * r)} 0a${f2(r)} ${f2(r * 0.7)} 0 1 0 ${f2(-2 * r)} 0`; }
    o += `<path d="${bb}" fill="${PAPER}" fill-opacity=".6" stroke="${INK}" stroke-width=".3" stroke-opacity=".7"/>`;
  } else {
    const LL = mix(topCol, PAPER, 0.45), LD = mix(topCol, INK, 0.5);
    o += `<path d="${D(V.ring(rs, M.fillY, 0, TAU), 1)}" fill="${LL}" stroke="${INK}" stroke-width=".55"/>`;
    for (const k of [0.55, 0.7, 0.85]) o += `<path d="${D(V.ring(rs * k, M.fillY, -0.35, -Math.PI + 0.35, 40))}" fill="none" stroke="${LD}" stroke-width=".35" stroke-opacity=".6"/>`;
  }
  if (M.crushed) o += crushedFrost(M, V, rand, '#f7f7f3', INK);
  const shardE = (piece, dome) => {
    if (!dome && piece.c[1] > M.crushed.top) return '';
    const sub = piece.c[1] < M.fillY; if (sub && M.opaque) return '';
    const P = D(piece.pts.map(V.p), 1), f = mix('#fdfcf9', '#cfd9da', 0.15 + (1 - piece.lit) * 0.5);
    let o = `<path d="${P}" fill="${sub ? mix(f, M.colorAt(piece.c[1]), lerp(0.3, 0.6, M.opacity)) : f}" stroke="${INK}" stroke-width=".4" stroke-linejoin="round" stroke-opacity=".75"/>`;
    if (piece.lit > 0.6) o += `<line ${xy(V.p(piece.pts[0]), V.p(piece.pts[1]))} stroke="#fff" stroke-width=".7"/>`;
    return o;
  };
  // ice, spheres and garnish inside the bowl, back to front
  const iceE = piece => {
    if (piece.kind === 'shard') return shardE(piece);
    let o = '';
    const chunk = piece.kind === 'chunk';
    for (const f of boxFaces(piece)) {
      const P = f.pts.map(V.p), lit = clamp(dot(f.n, LIGHT), 0, 1), iceFill = mix('#fdfcf9', '#d9e1e1', 0.25 + (1 - lit) * 0.5);
      if (M.opaque) { const a3 = clipAbove(f.pts, M.fillY); if (a3.length > 2) o += `<path d="${D(a3.map(V.p), 1)}" fill="${iceFill}" stroke="${INK}" stroke-width="${chunk ? 0.5 : 0.8}" stroke-linejoin="round"/>`; continue; }
      o += `<path d="${D(P, 1)}" fill="${iceFill}" fill-opacity=".94"/>`;
      if (!chunk) { const c = f.pts.reduce((a, b) => add(a, b)).map(v => v / 4); o += `<path d="${D(f.pts.map(q => V.p(lerp3(c, q, 0.86))), 1)}" fill="none" stroke="${INK}" stroke-width=".3" stroke-opacity=".55"/>`; }
      if (lit < (chunk ? 0.3 : 0.55)) { const [a, b, cc, d] = f.pts; for (let u = 0.15; u < 0.9; u += lit < 0.3 ? 0.14 : 0.22) o += `<line ${xy(V.p(lerp3(a, d, u)), V.p(lerp3(b, cc, u)))} stroke="${INK}" stroke-width=".3" stroke-opacity=".5"/>`; }
      o += `<path d="${D(P, 1)}" fill="none" stroke="${INK}" stroke-width="${chunk ? 0.5 : 0.8}" stroke-linejoin="round"/>`;
      const s3 = clipBelow(f.pts, M.fillY); if (s3.length > 2) o += `<path d="${D(s3.map(V.p), 1)}" fill="${M.colorAt(piece.c[1])}" fill-opacity="${f2(lerp(0.42, 0.9, M.opacity))}"/>`;
      if (!chunk) { const wl = []; for (let i = 0; i < 4; i++) { const a = f.pts[i], b = f.pts[(i + 1) % 4]; if ((a[1] - M.fillY) * (b[1] - M.fillY) < 0) wl.push(lerp3(a, b, (M.fillY - a[1]) / (b[1] - a[1]))); } if (wl.length === 2) o += `<line ${xy(V.p(wl[0]), V.p(wl[1]))} stroke="${INK}" stroke-width=".6"/>`; }
    }
    return o;
  };
  const sphE = (sp, i) => {
    let o = '';
    const c = V.p(sp.c), r = sp.r * V.s, cid = `${id}sp${i}`, wy = V.p([0, M.fillY, 0])[1];
    defs += `<clipPath id="${cid}"><circle cx="${f2(c[0])}" cy="${f2(c[1])}" r="${f2(r)}"/></clipPath>`;
    o += `<circle cx="${f2(c[0])}" cy="${f2(c[1])}" r="${f2(r)}" fill="#f7f7f2" fill-opacity=".94"/>`;
    o += `<g clip-path="url(#${cid})"><rect x="0" y="${f2(wy)}" width="${W}" height="${H}" fill="${M.color}" fill-opacity=".42"/>`;
    for (let k = 0; k < 9; k++) o += `<circle cx="${f2(c[0] - 0.32 * r)}" cy="${f2(c[1] - 0.38 * r)}" r="${f2(r * (1.04 + k * 0.06))}" fill="none" stroke="${INK}" stroke-width=".3" stroke-opacity=".55"/>`;
    o += `</g>`;
    const dy = M.fillY - sp.c[1]; if (Math.abs(dy) < sp.r) o += `<path d="${D(V.ring(Math.sqrt(sp.r ** 2 - dy ** 2), M.fillY, 0, Math.PI))}" fill="none" stroke="${INK}" stroke-width=".55"/>`;
    o += `<circle cx="${f2(c[0])}" cy="${f2(c[1])}" r="${f2(r)}" fill="none" stroke="${INK}" stroke-width=".8"/><ellipse cx="${f2(c[0] - r * 0.4)}" cy="${f2(c[1] - r * 0.45)}" rx="${f2(r * 0.16)}" ry="${f2(r * 0.08)}" transform="rotate(-35 ${f2(c[0] - r * 0.4)} ${f2(c[1] - r * 0.45)})" fill="#fff"/>`;
    return o;
  };
  o += paintInside(M, S, V, iceE, sphE);
  o += `<path d="${D(V.ring(G.rAt(surfY), surfY, 0.02, Math.PI - 0.02))}" fill="none" stroke="${INK}" stroke-width=".6"/>`;
  // glass
  const orn = glassOrnament(V, G);
  o += `<path d="${orn.lines.map(l => D(l)).join('')}" fill="none" stroke="${INK}" stroke-width=".5" stroke-opacity=".8"/><path d="${orn.light.map(l => D(l)).join('')}" fill="none" stroke="${INK}" stroke-width=".32" stroke-opacity=".55"/>`;
  const wallR = G.inner.filter(p => p[0] > (G.stemmed ? 0 : G.inner[1][0] + 0.005));
  o += `<path d="${D([...wallR.slice().reverse().map(p => V.p([-p[0], p[1], 0])), ...(G.stemmed ? [] : V.ring(G.inner[1][0], G.floorY, Math.PI, 0, 40)), ...wallR.map(p => V.p([p[0], p[1], 0]))])}" fill="none" stroke="${INK}" stroke-width=".5" stroke-opacity=".55"/>`;
  o += `<g clip-path="url(#${id}s)" fill="none" stroke="${INK}" stroke-width=".35" stroke-opacity=".5">` + [0.03, 0.07, Math.PI - 0.035].map(ph => `<path d="${D(meridian(V, G.side.filter(p => p[1] > 0.02), ph, G.modR))}"/>`).join('') + `</g>`;
  const hl = G.side.filter(p => p[1] > (G.stemmed ? g.stemTop + 0.03 : 0.04) && p[1] < G.rimY - 0.04);
  o += `<path d="${D(bandOf(V, hl, 2.28, 2.4), 1)}" fill="#fffdf8" fill-opacity=".8"/><path d="${D(bandOf(V, hl, 2.5, 2.53), 1)}" fill="#fffdf8" fill-opacity=".7"/>`;
  o += `<path d="${D(sil, 1)}" fill="none" stroke="${INK}" stroke-width="1.05" stroke-linejoin="round"/>`;
  const rimArcs = (a0, a1) => `<path d="${D(V.ring(G.rimR + G.t, G.rimY, a0, a1))}" fill="none" stroke="${INK}" stroke-width=".8"/><path d="${D(V.ring(G.rimR, G.rimY, a0, a1))}" fill="none" stroke="${INK}" stroke-width=".5"/>`;
  if (M.gilded) {
    const Ro = G.rimR + G.t, band = [...V.ring(Ro, G.rimY, 0.01, Math.PI - 0.01, 64), ...V.ring(G.rOut(G.rimY - 0.014) + 0.0005, G.rimY - 0.014, Math.PI - 0.01, 0.01, 64)];
    o += `<path d="${D(V.ring(Ro, G.rimY, Math.PI, TAU))}" fill="none" stroke="#b8923f" stroke-width="1.1" stroke-opacity=".55"/>`;
    o += `<path d="${D(band, 1)}" fill="#c9a14a" stroke="#7d5f22" stroke-width=".35"/><path d="${D(V.ring(Ro, G.rimY - 0.005, 1.75, 2.75, 30))}" fill="none" stroke="#f6e7b4" stroke-width=".7" stroke-linecap="round"/>`;
  }
  o += rimArcs(0, TAU);
  if (M.crushed) o += crushedDome(M, V, rand, '#f8f8f4', INK, shardE) + rimArcs(0.03, Math.PI - 0.03);
  if (M.salt) {
    let d1 = '', d2 = ''; const Ro = G.rimR + G.t + 0.003;
    for (let i = 0; i < 420; i++) { const th = rand() * TAU, y = G.rimY + 0.004 - Math.pow(rand(), 1.6) * 0.05, q = V.p([Ro * Math.cos(th), y, Ro * Math.sin(th)]), s = `M${f2(q[0])} ${f2(q[1])}h.01`; if (Math.sin(th) > -0.1) d1 += s; else d2 += s; }
    o += `<path d="${d2}" stroke="${INK}" stroke-width=".9" stroke-linecap="round" stroke-opacity=".3"/><path d="${d1}" stroke="${INK}" stroke-width="1.05" stroke-linecap="round" stroke-opacity=".8"/>`;
    if (M.spice) { let d3 = ''; for (let i = 0; i < 160; i++) { const th = rand() * TAU, y = G.rimY + 0.004 - Math.pow(rand(), 1.6) * 0.05; if (Math.sin(th) < -0.1) continue; const q = V.p([Ro * Math.cos(th), y, Ro * Math.sin(th)]); d3 += `M${f2(q[0])} ${f2(q[1])}h.01`; } o += `<path d="${d3}" stroke="${M.spice}" stroke-width="1.3" stroke-linecap="round"/>`; }
  }
  o += paintPrims(M, S, V);
  if ([].concat(spec.garnish || []).some(n => n.startsWith('wheel'))) o += rimArcs(0, 0.9);
  if (M.foam && M.foam.bitters) for (const [x, z] of [[-0.09, 0.02], [0, 0.05], [0.09, 0.02]]) { const q = V.p([x, surfY, z]); o += `<ellipse cx="${f2(q[0])}" cy="${f2(q[1])}" rx="${f2(0.017 * V.s)}" ry="${f2(0.006 * V.s)}" fill="#7a1d14"/>`; }
  o += `<line x1="26" x2="${W - 26}" y1="312.5" y2="312.5" stroke="${INK}" stroke-width=".4"/>`;
  o += `<text x="${W / 2}" y="343" text-anchor="middle" font-family="Cormorant Garamond" font-style="italic" font-weight="500" font-size="27" fill="${INK}">${spec.name}</text>`;
  o += `<text x="${W / 2}" y="362" text-anchor="middle" font-family="IBM Plex Mono" font-size="6" letter-spacing="1.3" fill="${INK}" fill-opacity=".8">${spec.notes.toUpperCase()}</text>`;
  o += `<circle cx="${W / 2 - 30}" cy="377" r="3.2" fill="${M.color}" stroke="${INK}" stroke-width=".4"/><text x="${W / 2 - 23}" y="379.2" font-family="IBM Plex Mono" font-size="6" letter-spacing="1" fill="${INK}" fill-opacity=".7">${M.color.toUpperCase()}</text>`;
  const vb = crop ? cropBox(M, V, W, H) : `0 0 ${W} ${H}`;
  return `<svg viewBox="${vb}" xmlns="http://www.w3.org/2000/svg"><defs>${defs}${S.defs}</defs>${o}</svg>`;
}

// ============================================================
// C — Riso overprint
// ============================================================
function svgRiso2(M, id, crop) {
  const W = 300, H = 400, PAPER = '#efe7d9', KEY = M.spec.ink || '#2b4c9b', G = M.G, spec = M.spec, g = G.g, rand = rng(hash(spec.name + 'r'));
  const V = makeView(M, { x: 30, y: 44, w: 240, h: 240 });
  const S = painterRiso(id, KEY, PAPER), sil = silhouette(V, G), rs = G.rAt(M.fillY);
  const MUL = `style="mix-blend-mode:multiply"`, GR = `filter="url(#${id}g)"`;
  const layers = M.layer ? [[G.floorY, M.layer.y, M.color], [M.layer.y, M.fillY, M.layer.color]] : [[G.floorY, M.fillY, M.color]];
  const topCol = M.colorAt(M.fillY);
  let defs = `
    <filter id="${id}g" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="1.25" numOctaves="2" seed="4" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 3.2 0 0 0 -0.5" result="a"/><feComposite in="SourceGraphic" in2="a" operator="in"/></filter>
    <filter id="${id}p" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".7" numOctaves="3" seed="9" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 .35 0 0 0 0 .3 0 0 0 0 .25 2.2 0 0 0 -1.05"/></filter>
    <pattern id="${id}d1" width="3.4" height="3.4" patternUnits="userSpaceOnUse" patternTransform="rotate(22)"><circle cx="1.7" cy="1.7" r="1.05" fill="${KEY}"/></pattern>
    <pattern id="${id}d2" width="3.4" height="3.4" patternUnits="userSpaceOnUse" patternTransform="rotate(22)"><circle cx="1.7" cy="1.7" r=".6" fill="${KEY}"/></pattern>`;
  let o = `<rect width="${W}" height="${H}" fill="${PAPER}"/>`;
  const raw = spec.name.toUpperCase().split(' '), vlen = w => w.replace(/&#\d+;/g, 'x').length;
  let words = raw;
  if (raw.length > 2) { let best = null; for (let k = 1; k < raw.length; k++) { const p = [raw.slice(0, k).join(' '), raw.slice(k).join(' ')], m = Math.max(...p.map(vlen)); if (!best || m < best[0]) best = [m, p]; } words = best[1]; }
  const maxLen = Math.max(...words.map(vlen)), fs = Math.min(74, 252 / (0.43 * maxLen));
  o += `<g ${MUL} ${GR} fill="${KEY}" font-family="Big Shoulders Display" font-weight="800" font-size="${f2(fs)}" letter-spacing="-1">` + words.map((w, i) => `<text x="22" y="${f2(H - 22 - (words.length - 1 - i) * fs * 0.84)}" fill-opacity="${i ? 1 : 0.85}">${w}</text>`).join('') + `</g>`;
  if (M.gradient) defs += gradDef(id, V, M, PAPER, 0);
  // liquid ink
  let li = '';
  layers.forEach(([y0, y1, col], k) => {
    const lp = innerBetween(G, y0, y1, 0), poly = liquidPoly(V, G, y0, y1), dk = mix(M.colorAt((y0 + y1) / 2), '#000000', 0.35);
    defs += `<pattern id="${id}d3${k}" width="3" height="3" patternUnits="userSpaceOnUse" patternTransform="rotate(-15)"><circle cx="1.5" cy="1.5" r=".95" fill="${dk}"/></pattern>`;
    li += `<path d="${D(poly, 1)}" fill="${M.gradient ? `url(#${id}lg)` : col}"/><path d="${D(bandOf(V, lp, 0, 0.62), 1)}" fill="url(#${id}d3${k})"/><path d="${D(bandOf(V, lp, 0, 0.2), 1)}" fill="${dk}" fill-opacity=".55"/>`;
  });
  o += `<g ${MUL} ${GR} transform="translate(1.6 -1)">${li}</g>`;
  // knockouts
  let surfY = M.fillY;
  if (M.foam) { surfY = M.foam.y1; o += `<g transform="translate(1.6 -1)"><path d="${D(liquidPoly(V, G, M.foam.y0, M.foam.y1), 1)}" fill="${mix(spec.foamColor || '#f3ecd9', KEY, 0.12)}"/><path d="${D(V.ring(G.rAt(surfY), surfY, 0, TAU), 1)}" fill="${mix(spec.foamColor || '#f3ecd9', PAPER, 0.3)}"/></g>`; }
  else o += `<path d="${D(V.ring(rs, M.fillY, 0, TAU), 1)}" fill="${mix(topCol, PAPER, 0.55)}" transform="translate(1.6 -1)"/>`;
  for (const b of M.bubbles) { const c = V.p(b.c); o += `<circle cx="${f2(c[0] + 1.6)}" cy="${f2(c[1] - 1)}" r="${f2(b.r * V.s)}" fill="${PAPER}" fill-opacity=".85"/>`; }
  if (M.crushed) o += crushedFrost(M, V, rand, PAPER, KEY);
  const shardC = (piece, dome) => {
    if (!dome && piece.c[1] > M.crushed.top) return '';
    const sub = piece.c[1] < M.fillY; if (sub && M.opaque) return '';
    const P = D(piece.pts.map(V.p), 1);
    return `<path d="${P}" fill="${PAPER}" fill-opacity=".9"/>` + (sub ? `<path d="${P}" fill="${M.colorAt(piece.c[1])}" fill-opacity=".3" ${MUL}/>` : '') + `<path d="${P}" fill="${KEY}" fill-opacity="${f2(0.04 + (1 - piece.lit) * 0.16)}" stroke="${KEY}" stroke-width=".5" stroke-opacity=".55" ${MUL}/>`;
  };
  const iceC = piece => {
    if (piece.kind === 'shard') return shardC(piece);
    let o = '';
    for (const f of boxFaces(piece)) {
      const lit = clamp(dot(f.n, LIGHT), 0, 1), vis = M.opaque ? clipAbove(f.pts, M.fillY) : f.pts; if (vis.length < 3) continue;
      const P = D(vis.map(V.p), 1);
      o += `<path d="${P}" fill="${PAPER}" fill-opacity="${f2(0.84 + lit * 0.14)}"/>`;
      const s3 = M.opaque ? [] : clipBelow(f.pts, M.fillY); if (s3.length > 2) o += `<path d="${D(s3.map(V.p), 1)}" fill="${M.colorAt(piece.c[1])}" fill-opacity="${f2(lerp(0.38, 0.88, M.opacity))}" ${MUL}/>`;
      if (lit < 0.6) o += `<path d="${P}" fill="${KEY}" fill-opacity="${f2(0.08 + (0.6 - lit) * 0.3)}" ${MUL}/>`;
    }
    return o;
  };
  const sphC = (sp, i) => {
    const c = V.p(sp.c), r = sp.r * V.s, cid = `${id}sp${i}`, wy = V.p([0, M.fillY, 0])[1];
    defs += `<clipPath id="${cid}"><circle cx="${f2(c[0])}" cy="${f2(c[1])}" r="${f2(r)}"/></clipPath>`;
    return `<circle cx="${f2(c[0])}" cy="${f2(c[1])}" r="${f2(r)}" fill="${PAPER}"/><g clip-path="url(#${cid})"><circle cx="${f2(c[0])}" cy="${f2(c[1])}" r="${f2(r)}" fill="url(#${id}d1)" ${MUL}/><circle cx="${f2(c[0] - r * 0.2)}" cy="${f2(c[1] - r * 0.24)}" r="${f2(r * 0.95)}" fill="${PAPER}"/><rect x="0" y="${f2(wy)}" width="${W}" height="${H}" fill="${M.color}" fill-opacity=".4" ${MUL}/></g>`;
  };
  o += paintInside(M, S, V, iceC, sphC, s => `<g ${MUL} ${GR}>${s}</g>`);
  const hl = G.side.filter(p => p[1] > (G.stemmed ? g.stemTop + 0.03 : 0.04) && p[1] < G.rimY - 0.05);
  o += `<path d="${D(bandOf(V, hl, 2.25, 2.42), 1)}" fill="${PAPER}" fill-opacity=".9"/>`;
  // key ink: the glass
  const orn = glassOrnament(V, G);
  let b = `<path d="${D(sil, 1)}" fill="${KEY}" fill-opacity=".12"/>`;
  b += `<path d="${D(bandOf(V, G.side.filter(p => p[1] > 0.01), 0, 0.5, G.modR), 1)}" fill="url(#${id}d2)"/><path d="${D(bandOf(V, G.side.filter(p => p[1] > 0.01), 0, 0.22, G.modR), 1)}" fill="url(#${id}d1)"/>`;
  for (const [poly, k] of orn.fills) b += `<path d="${D(poly, 1)}" fill="${KEY}" fill-opacity="${f2(0.14 + 0.22 * k)}"/>`;
  if (g.kiriko) b += `<path d="${orn.lines.map(l => D(l)).join('')}${orn.light.map(l => D(l)).join('')}" fill="none" stroke="${KEY}" stroke-width=".7"/>`;
  if (G.stemmed) {
    b += `<path d="${D(V.ring(G.R0, 0.006, 0, TAU), 1)}" fill="${KEY}" fill-opacity=".22"/><path d="${D(stemPoly(V, G), 1)}" fill="${KEY}" fill-opacity=".45"/>`;
    if (g.knop) { const k = g.knop, kp = G.side.filter(p => p[1] > k.y - k.h / 2 && p[1] < k.y + k.h / 2); b += `<path d="${D(bandOf(V, kp, 0, TAU / k.facets, G.modR), 1)}" fill="${KEY}" fill-opacity=".5"/>`; }
  } else b += `<path d="${D([...V.ring(G.R0, 0, Math.PI, 0, 48), ...V.ring(G.rOut(G.floorY), G.floorY, 0, Math.PI, 48)], 1)}" fill="${KEY}" fill-opacity=".25"/>`;
  b += `<path d="${D(sil, 1)}" fill="none" stroke="${KEY}" stroke-width="1.1" stroke-linejoin="round"/><path d="${D(V.ring(G.rimR + G.t, G.rimY, 0, TAU), 1)}" fill="none" stroke="${KEY}" stroke-width="1"/>`;
  if (M.salt) b += `<path d="${D(V.ring(G.rimR + G.t + 0.004, G.rimY - 0.02, 0, TAU), 1)}" fill="none" stroke="${KEY}" stroke-width="${f2(0.045 * V.s)}" stroke-opacity=".35"/>`;
  o += `<g ${MUL} ${GR}>${b}</g>`;
  if (M.crushed) o += crushedDome(M, V, rand, PAPER, KEY, shardC);
  if (M.salt) { let d = ''; const Ro = G.rimR + G.t + 0.004; for (let i = 0; i < 300; i++) { const th = rand() * TAU, y = G.rimY + 0.004 - Math.pow(rand(), 1.4) * 0.045, q = V.p([Ro * Math.cos(th), y, Ro * Math.sin(th)]); d += `M${f2(q[0])} ${f2(q[1])}h.01`; } o += `<path d="${d}" stroke="${PAPER}" stroke-width="1.2" stroke-linecap="round"/>`; if (M.spice) { let d3 = ''; for (let i = 0; i < 130; i++) { const th = rand() * TAU, y = G.rimY + 0.004 - Math.pow(rand(), 1.4) * 0.045, q = V.p([Ro * Math.cos(th), y, Ro * Math.sin(th)]); d3 += `M${f2(q[0])} ${f2(q[1])}h.01`; } o += `<path ${MUL} d="${d3}" stroke="${M.spice}" stroke-width="1.4" stroke-linecap="round"/>`; } }
  if (M.gilded) { const Ro = G.rimR + G.t, band = [...V.ring(Ro, G.rimY, 0.01, Math.PI - 0.01, 64), ...V.ring(G.rOut(G.rimY - 0.014) + 0.0005, G.rimY - 0.014, Math.PI - 0.01, 0.01, 64)]; o += `<g ${MUL} transform="translate(-.8 .6)"><path d="${D(V.ring(Ro, G.rimY, Math.PI, TAU))}" fill="none" stroke="#e0a62c" stroke-width="1" stroke-opacity=".6"/><path d="${D(band, 1)}" fill="#e0a62c"/></g>`; }
  // garnish inks
  o += `<g ${MUL} ${GR}>${paintPrims(M, S, V)}</g>`;
  if (M.foam && M.foam.bitters) for (const [x, z] of [[-0.09, 0.02], [0, 0.05], [0.09, 0.02]]) { const q = V.p([x, surfY, z]); o += `<ellipse ${MUL} cx="${f2(q[0])}" cy="${f2(q[1])}" rx="${f2(0.017 * V.s)}" ry="${f2(0.006 * V.s)}" fill="#f15060"/>`; }
  o += `<g font-family="IBM Plex Mono" font-size="6.6" letter-spacing="1.3" fill="${KEY}" ${MUL}><text x="22" y="30">Nº ${spec.no}</text><text x="${W - 22}" y="30" text-anchor="end">${G.label.toUpperCase()}</text><text x="${W - 22}" y="42" text-anchor="end" fill-opacity=".75">${spec.method.toUpperCase()}</text></g>`;
  o += `<rect width="${W}" height="${H}" filter="url(#${id}p)" opacity=".55" ${MUL}/>`;
  const vb = crop ? cropBox(M, V, W, H) : `0 0 ${W} ${H}`;
  return `<svg viewBox="${vb}" xmlns="http://www.w3.org/2000/svg"><defs>${defs}${S.defs}</defs>${o}</svg>`;
}

// ============================================================
// Recipe -> drink spec
// Reads recipes in the bartenders-deal RecipeKit JSON format
// ({ id, name, glass, ice, technique, ingredients: [{ name, amount: { value | approx, unit }, garnish }], steps })
// and derives everything the renderer needs: glass, ice, liquid colour and opacity, foam, layers, garnish.
// ============================================================
const CLEAR = '#f1eee4';
const capFirst = s => s ? s[0].toUpperCase() + s.slice(1) : s;

// [pattern, colour, tint strength, opacity]. First match wins, so specific names come before generic ones.
// Strength is how hard an ingredient tints per ml (clear spirits barely do, Campari or grenadine dominate).
const INGREDIENT_COLOURS = [
  [/tomato/, '#b0261c', 1, 1], [/espresso|hot coffee/, '#2a160d', 1.3, .95], [/coffee liqueur/, '#2b140c', 1, .6], [/cola/, '#3b1a10', 1, .75],
  [/irish cream/, '#c9a27a', .9, 1], [/coconut|cream|egg yolk|milk/, '#f1e9d6', .9, 1], [/butter/, '#e8b84a', .5, .5], [/egg white/, '#f5f0e2', .1, .2], [/green crème de menthe/, '#2f9e57', 1, 0], [/white crème|vanilla vodka/, CLEAR, .05, 0],
  [/crème de cacao/, '#5a2f17', .8, 0], [/violette/, '#8a7bb5', .7, 0],
  [/blue curaçao/, '#1f8fd8', 3, 0], [/sour apple/, '#8fd14a', 1.2, 0], [/limoncello/, '#f2e04a', 1, .5], [/sloe gin/, '#8a1838', 1.2, 0],
  [/strawberr/, '#d8344a', 1.2, .6], [/campari/, '#c0141f', 1, .05], [/aperol/, '#f0561c', 1, .05],
  [/suze|yellow chartreuse|galliano/, '#e9cf3c', .6, 0], [/green chartreuse/, '#9cb33a', .7, 0],
  [/grenadine|raspberry|cassis|mûre|cherry (liqueur|brandy)/, '#9c0f2a', 1.3, 0], [/cranberry/, '#c41e3a', 1, .3],
  [/passion fruit/, '#f2a42a', .8, .7], [/peach purée/, '#f6d6ae', .8, .9], [/peach/, '#e8b27a', .3, 0], [/orange juice/, '#f39a1e', 1, .85],
  [/pineapple/, '#f3d36b', .8, .8], [/grapefruit juice/, '#f2a08a', .7, .6], [/grapefruit soda/, '#f3c9b8', .3, .2],
  [/lemon juice|lemon wedge|lemon wheel/, '#f3edc0', .3, .35], [/lime juice|^lime$/, '#dfe8b0', .3, .35], [/cane juice/, '#c9c48a', .5, .5],
  [/honey|agave/, '#e0a940', .4, .2], [/demerara syrup/, '#b0702a', .4, .1], [/orgeat|donn/, '#f1ead8', .3, .5], [/marmalade/, '#e8901e', .6, .5],
  [/ginger (beer|ale)/, '#e7d6a0', .3, .3], [/lager/, '#e9b83e', .6, .2], [/champagne|prosecco|sparkling|white wine/, '#f0e2a6', .35, 0],
  [/peychaud/, '#c01d2b', 2.5, 0], [/bitters/, '#6b1a12', 2.5, 0],
  [/blackstrap|navy|black seal|dark rum|molasses/, '#4a1d0c', .8, 0], [/port|palo cortado|red wine/, '#6a1a18', .9, 0],
  [/sweet vermouth|averna|amaro|cynar|fernet|pimm/, '#5f1a12', .9, 0],
  [/bénédictine|drambuie|frangelico|amaretto|grand marnier|apricot|orange curaçao|allspice/, '#c27a2a', .6, 0],
  [/fino|amontillado/, '#d9b360', .4, 0], [/dry vermouth|lillet|elderflower|chamomile/, '#efe6b8', .2, 0],
  [/absinthe|pernod/, '#b9c97a', .5, .2],
  [/whisk|bourbon|rye|scotch|islay|cognac|brandy|calvados|aged|gold|amber|añejo|jamaican|demerara rum|profundo|smoky|agricole/, '#b0621e', .55, 0],
  [/mint|basil|pepper|jalapeño|salt|tabasco|hot sauce|worcestershire|sugar|ginger|vanilla extract|clove|cinnamon|star anise|olive brine/, null, 0, 0],
  [/./, CLEAR, .12, 0],
];
const SPARKLING = /soda|tonic|champagne|prosecco|sparkling|ginger beer|ginger ale|cola|lager/;
const RISO_INKS = ['#3d5588', '#00838a', '#2a2826', '#0078bf', '#407060', '#a1395c', '#8a4b2a', '#d1502b'];
const METHODS = { shake: 'Shaken', stir: 'Stirred', build: 'Built', blend: 'Blended', muddle: 'Muddled', swizzle: 'Swizzled' };

// rough volume in ml, for colour weighting only
function ingredientMl(name, amount) {
  const v = amount ? (amount.value ?? amount.approx) : undefined, u = amount && amount.unit;
  if (u === 'ml') return typeof v === 'number' ? v : 10;
  if (v === 'topUp') return 80; if (v === 'splash') return 10;
  const n = typeof v === 'number' ? v : 2;
  return ({ dash: .9, drop: .1, barSpoon: 5, teaspoon: 5, tablespoon: 15 })[u] * n || (u === 'piece' ? (/espresso/.test(name) ? 30 : 20) : 0);
}
function blendColour(items) { // [[lowercase name, ml]] -> { color, op }
  const hx = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), toHex = a => '#' + a.map(v => Math.round(v).toString(16).padStart(2, '0')).join('');
  let w = 0, ow = 0, op = 0; const rgb = [0, 0, 0];
  for (const [n, v] of items) {
    const r = INGREDIENT_COLOURS.find(e => e[0].test(n)); if (!r[1]) continue;
    const k = v * r[2]; w += k; hx(r[1]).forEach((c, i) => rgb[i] += c * k); ow += v; op += v * r[3];
  }
  return { color: w ? toHex(rgb.map(c => c / w)) : CLEAR, op: ow ? op / ow : 0 };
}
// garnish names from the recipe -> engine garnish keys. One rim item, one pick, plus herbs/berries/beans.
function garnishFromNames(names) {
  const out = { rim: null, pick: null, extra: [], salt: false, bitters: false };
  for (const raw of names) {
    const n = raw.toLowerCase(), cit = (n.match(/lime|lemon|orange|grapefruit/) || [])[0];
    if (/rim/.test(n)) out.salt = true;
    else if (/amargo bitters/.test(n)) out.bitters = true;
    else if (/celery/.test(n)) out.extra.push('celery');
    else if (/olive/.test(n)) out.pick = out.pick || 'olives';
    else if (/onion/.test(n)) out.pick = out.pick || 'onions';
    else if (/coffee bean/.test(n)) out.extra.push('beans');
    else if (/mint/.test(n)) out.extra.push('mint');
    else if (/rosemary/.test(n)) out.extra.push('rosemary');
    else if (/star anise/.test(n)) out.extra.push('anise');
    else if (/cherr/.test(n)) out.pick = out.pick || 'cherry';
    else if (/berr/.test(n)) out.extra.push('berry');
    else if (cit && /wedge/.test(n)) out.rim = out.rim || 'wedge-' + cit;
    else if (cit && /slice|wheel/.test(n)) out.rim = out.rim || 'wheel-' + cit;
    else if (/lemon (twist|zest|peel)|lime (twist|peel)/.test(n) && !/or/.test(n)) out.rim = out.rim || 'twist';
    else if (/zest|twist|peel|citrus/.test(n)) out.rim = out.rim || 'peel';
  }
  return out;
}
function glassFromRecipe(r) {
  const h = hash(r.id || r.name);
  switch (r.glass) {
    case 'cocktail': return /martini|vesper/i.test(r.name) ? 'martini' : r.technique === 'stir' ? (h % 2 ? 'nick' : 'martini') : 'coupe';
    case 'highball': case 'hurricane': case 'tiki': return 'highball';
    case 'rocks': return r.technique === 'stir' ? (h % 2 ? 'kiriko' : 'heavy') : (h % 2 ? 'fluted' : 'heavy');
    case 'doubleRocks': return 'kiriko';
    case 'flute': return 'flute';
    case 'julepCup': case 'copperMug': return 'heavy';
    default: return 'goblet'; // wine, goblet, copo, irishCoffee
  }
}
// steps reference ingredients as "{index:label}"; "float" / "sink" in a step makes those ingredients a layer
function layerHints(steps) {
  const fl = new Set(), sk = new Set();
  for (const st of steps || []) {
    const idx = [...st.matchAll(/\{(\d+):/g)].map(m => +m[1]);
    if (/\bfloat|\blayer\b|on top\b/i.test(st)) idx.forEach(i => fl.add(i));
    if (/\bsink|settle|to the bottom|drizzle/i.test(st)) idx.forEach(i => sk.add(i));
  }
  return { fl, sk };
}
function specFromRecipe(r, index = 0) {
  const ings = r.ingredients || [], { fl, sk } = layerHints(r.steps);
  const main = ings.map((g, k) => ({ g, k })).filter(e => !e.g.garnish);
  const amt = main.map(e => ({ k: e.k, n: e.g.name.toLowerCase(), ml: ingredientMl(e.g.name.toLowerCase(), e.g.amount) }));
  const mixOf = f => blendColour(amt.filter(f).map(a => [a.n, a.ml]));
  const base = mixOf(a => !fl.has(a.k) && !sk.has(a.k)), names = amt.map(a => a.n).join(' ');
  const opacity = Math.min(1, base.op * 1.5 + (r.technique === 'shake' && /juice|purée|cream|egg|pineapple/.test(names) ? .12 : 0));
  const gar = garnishFromNames(ings.filter(g => g.garnish).map(g => g.name)), spirits = names;
  const ice = { none: 'none', crushed: 'crushed', pebble: 'crushed', cracked: 'cubes',
    cubes: /rocks/i.test(r.glass) && r.technique !== 'shake' && !SPARKLING.test(names) && !/juice/.test(names) ? 'block' : 'cubes' }[r.ice] || 'none';
  const ink = /tequila|mezcal/.test(spirits) ? RISO_INKS[1] : /vodka/.test(spirits) ? RISO_INKS[2] : /rum|cachaça/.test(spirits) ? RISO_INKS[3]
    : /whisk|bourbon|rye|scotch/.test(spirits) ? RISO_INKS[6] : /cognac|brandy|pisco|calvados/.test(spirits) ? RISO_INKS[5] : /prosecco|champagne|wine/.test(spirits) ? RISO_INKS[4] : RISO_INKS[0];
  const spec = {
    no: String(index + 1).padStart(3, '0'), name: r.name, glass: glassFromRecipe(r), color: base.color, opacity, ice,
    garnish: [gar.rim, gar.pick, ...new Set(gar.extra)].filter(Boolean).slice(0, 3), sparkling: SPARKLING.test(names), salt: gar.salt,
    method: METHODS[r.technique] || 'Built', notes: main.slice(0, 3).map(e => capFirst(e.g.name.replace(/^fresh /i, ''))).join(' · '), ink,
  };
  if (/egg white/.test(names)) { spec.foam = true; spec.foamColor = '#f6f1e4'; spec.bitters = gar.bitters; }
  if (/espresso/.test(names) && r.technique === 'shake') { spec.foam = true; spec.foamColor = '#c79a6c'; }
  if (fl.size) spec.layer = { at: .8, color: mixOf(a => fl.has(a.k)).color };
  if (sk.size) { const b = mixOf(a => sk.has(a.k)).color; spec.gradient = [[0, b], [.3, mix(b, base.color, .5)], [.6, base.color], [1, base.color]]; }
  if (opacity >= .9) spec.opaque = true;
  return spec;
}

// ============================================================
// Public API
// ============================================================
const VERSION = '0.1.0';
const GARNISHES = {
  peel: 'Orange peel', twist: 'Lemon twist',
  'wheel-orange': 'Orange wheel', 'wheel-lemon': 'Lemon wheel', 'wheel-lime': 'Lime wheel', 'wheel-grapefruit': 'Grapefruit wheel',
  'wedge-lime': 'Lime wedge', 'wedge-lemon': 'Lemon wedge', 'wedge-orange': 'Orange wedge', 'wedge-grapefruit': 'Grapefruit wedge',
  cherry: 'Cherry on a pick', olives: 'Olives on a pick', onions: 'Cocktail onions on a pick', berry: 'Blackberry', mint: 'Mint', rosemary: 'Rosemary',
  celery: 'Celery stalk', anise: 'Star anise', beans: 'Coffee beans',
};
const ICE_TYPES = ['none', 'cubes', 'block', 'sphere', 'crushed'];
const STYLES = ['engraved', 'riso'];
const escText = s => String(s ?? '').replace(/[&<>"']/g, c => '&#' + c.charCodeAt(0) + ';');
const HEX = /^#[0-9a-fA-F]{6}$/;
let autoId = 0;

// Check a spec and return a cleaned copy with text escaped for SVG. Throws on anything the renderer can't draw.
function normalizeSpec(spec) {
  if (!spec || typeof spec !== 'object') throw new TypeError('spec must be an object');
  const glass = GLASS_ALIAS[spec.glass] || spec.glass;
  if (!GLASSES[glass]) throw new Error(`unknown glass "${spec.glass}" (use one of ${Object.keys(GLASSES).join(', ')})`);
  if (!HEX.test(spec.color || '')) throw new Error('spec.color must be a 6-digit hex colour like #a3121c');
  for (const k of ['ink', 'foamColor', 'spice']) if (spec[k] != null && !HEX.test(spec[k])) throw new Error(`spec.${k} must be a 6-digit hex colour`);
  if (spec.ice != null && !ICE_TYPES.includes(spec.ice)) throw new Error(`unknown ice "${spec.ice}" (use one of ${ICE_TYPES.join(', ')})`);
  const garnish = [].concat(spec.garnish || []);
  for (const gk of garnish) if (!GARNISHES[gk]) throw new Error(`unknown garnish "${gk}" (use one of ${Object.keys(GARNISHES).join(', ')})`);
  if (spec.layer && !HEX.test(spec.layer.color || '')) throw new Error('spec.layer.color must be a 6-digit hex colour');
  if (spec.gradient && !spec.gradient.every(s => Array.isArray(s) && typeof s[0] === 'number' && HEX.test(s[1]))) throw new Error('spec.gradient must be [[0..1, "#rrggbb"], ...]');
  return { ...spec, glass, garnish, name: escText(spec.name || 'Untitled'), notes: escText(spec.notes || ''), method: escText(spec.method || ''), no: escText(spec.no || '') };
}
// Render a drink spec to an SVG string. opts: { style: 'engraved' | 'riso', id, crop }
function render(spec, opts = {}) {
  const style = opts.style || 'engraved';
  if (!STYLES.includes(style)) throw new Error(`unknown style "${style}" (use engraved or riso)`);
  const id = opts.id || 'cp' + (autoId++).toString(36), M = buildModel(normalizeSpec(spec));
  return style === 'riso' ? svgRiso2(M, id, !!opts.crop) : svgEngraved2(M, id, !!opts.crop);
}
return {
  VERSION, render, normalizeSpec, buildModel, specFromRecipe,
  GLASSES: Object.fromEntries(Object.entries(GLASSES).map(([k, g]) => [k, { label: g.label, defaultFill: g.fill, stemmed: !!g.stemmed }])),
  GARNISHES, ICE_TYPES, STYLES, RISO_INKS, mix,
};

});
