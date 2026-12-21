//! Draws the display list Swift writes (`SceneBytes.swift`), straight to pixels.
use crate::noise::Noise;
use crate::fill::Filler;
use tiny_skia_path::{LineCap, LineJoin, Path, PathBuilder, PathStroker, Stroke, StrokeDash, Transform};

pub type Fail = &'static str;

struct Reader<'a> {
    words: &'a [u32],
    at: usize,
}

impl<'a> Reader<'a> {
    fn word(&mut self) -> Result<u32, Fail> {
        let w = *self.words.get(self.at).ok_or("cut short")?;
        self.at += 1;
        Ok(w)
    }
    fn f(&mut self) -> Result<f32, Fail> {
        self.word().map(f32::from_bits)
    }
    fn take(&mut self, n: usize) -> Result<&'a [u32], Fail> {
        let end = self.at.checked_add(n).ok_or("cut short")?;
        let s = self.words.get(self.at..end).ok_or("cut short")?;
        self.at = end;
        Ok(s)
    }
}

#[derive(Clone, Copy, PartialEq)]
enum Ink {
    None,
    Flat([u8; 3]),
    Ref(usize),
}

fn rgb(w: u32) -> [u8; 3] {
    [(w >> 16) as u8, (w >> 8) as u8, w as u8]
}

fn ink(w: u32) -> Ink {
    match w >> 24 {
        0 => Ink::Flat(rgb(w)),
        1 => Ink::None,
        _ => Ink::Ref((w & 0xFFFF) as usize),
    }
}

struct Dots {
    size: f32,
    sin: f32,
    cos: f32,
    radius: f32,
    color: [u8; 3],
}

enum Def {
    Clip(Option<Path>),
    Gradient(f32, f32, Vec<(f32, [u8; 3])>),
    Dots(Dots),
    Grain(f32, f32),
    Paper,
}

/// What an element inherits from its group.
#[derive(Clone)]
struct Style {
    fill: Ink,
    fill_opacity: f32,
    stroke: Ink,
    width: f32,
    stroke_opacity: f32,
    join: LineJoin,
    cap: LineCap,
    dash: Option<StrokeDash>,
}

/// What stays with the element itself.
#[derive(Default)]
struct Own {
    opacity: Option<f32>,
    blend: bool,
    filter: Option<usize>,
    clip: Option<usize>,
    offset: (f32, f32),
}

/// Half-open pixel bounds.
#[derive(Clone, Copy)]
struct Bounds {
    x0: usize,
    y0: usize,
    x1: usize,
    y1: usize,
}

impl Bounds {
    const NONE: Bounds = Bounds { x0: usize::MAX, y0: usize::MAX, x1: 0, y1: 0 };
    fn is_empty(&self) -> bool {
        self.x0 >= self.x1 || self.y0 >= self.y1
    }
    fn add(&mut self, b: Bounds) {
        *self = Bounds {
            x0: self.x0.min(b.x0),
            y0: self.y0.min(b.y0),
            x1: self.x1.max(b.x1),
            y1: self.y1.max(b.y1),
        };
    }
}

/// A picture being drawn: premultiplied RGBA, and where anything has been drawn.
pub struct Layer {
    data: Vec<u8>,
    width: usize,
    height: usize,
    used: Bounds,
}

impl Layer {
    fn new(w: u32, h: u32) -> Self {
        let (width, height) = (w as usize, h as usize);
        Layer { data: vec![0; width * height * 4], width, height, used: Bounds::NONE }
    }
    fn clear(&mut self) {
        let w = self.width * 4;
        if !self.used.is_empty() {
            let u = self.used;
            for row in self.data.chunks_exact_mut(w).take(u.y1).skip(u.y0) {
                row[u.x0 * 4..u.x1 * 4].fill(0);
            }
        }
        self.used = Bounds::NONE;
    }
}

/// How grain is laid over an ink: worked out for each drawing (as SVG does, `exact`), or once per
/// image size and reused, which looks the same but isn't the same speckle.
struct Grain {
    alpha: Vec<u8>,
    key: (u32, u32, u32, u32, [u32; 3]),
}

/// Keeps its buffers and grain between drawings.
pub struct Canvas {
    noise: Noise,
    grains: Vec<Grain>,
    spare: Vec<Layer>,
    clip: Vec<u8>,
    filler: Filler,
    pub exact: bool,
    /// Off: flat inks, for previews that should compress well.
    pub grain: bool,
}

pub struct Drawing {
    layer: Layer,
    /// The flat colour everywhere outside `bounds`.
    ground: Option<[u8; 3]>,
    pub width: usize,
    pub height: usize,
}

impl Drawing {
    /// x0, y0, x1, y1 of what isn't plain ground.
    pub fn bounds(&self) -> [usize; 4] {
        let u = self.layer.used;
        match self.ground {
            Some(_) if u.is_empty() => [0; 4],
            Some(_) => [u.x0, u.y0, u.x1, u.y1],
            None => [0, 0, self.width, self.height],
        }
    }
    pub fn ground(&self) -> [u8; 3] {
        self.ground.unwrap_or_default()
    }
    pub fn data(&self) -> &[u8] {
        &self.layer.data
    }
}

struct Frame {
    style: Style,
    own: Own,
    /// The group draws into its own layer, blended when it closes.
    layered: bool,
    offset: (f32, f32),
    clipped: bool,
}

/// The scale the shared grain is made for: a glass in a 1200 px wide preview.
const GRAIN_SCALE_AT_1200: f32 = 2.05;

impl Canvas {
    pub fn new() -> Self {
        Canvas { noise: Noise::new(4), grains: vec![], spare: vec![], clip: vec![], filler: Filler::default(), exact: false, grain: true }
    }

    fn layer(&mut self, w: u32, h: u32) -> Result<Layer, Fail> {
        while let Some(l) = self.spare.pop() {
            if l.width == w as usize && l.height == h as usize {
                return Ok(l);
            }
        }
        if w == 0 || h == 0 || w > 4096 || h > 4096 {
            return Err("bad size");
        }
        Ok(Layer::new(w, h))
    }

    pub fn recycle(&mut self, d: Drawing) {
        let mut l = d.layer;
        l.used = Bounds { x0: 0, y0: 0, x1: d.width, y1: d.height };
        l.clear();
        self.spare.push(l);
    }

    fn grain(&mut self, w: u32, h: u32, a: f32, b: f32, scale: f32, x: f32, y: f32) -> usize {
        let shared = !self.exact;
        let (scale, x, y) = if shared { (w as f32 / 1200.0 * GRAIN_SCALE_AT_1200, 0.0, 0.0) } else { (scale, x, y) };
        let key = (w, h, a.to_bits(), b.to_bits(), [scale.to_bits(), x.to_bits(), y.to_bits()]);
        if let Some(i) = self.grains.iter().position(|g| g.key == key) {
            return i;
        }
        let mut alpha = Vec::with_capacity((w * h) as usize);
        for py in 0..h {
            for px in 0..w {
                let n = self.noise.fractal(px as f32 / scale + x, py as f32 / scale + y, 1.25, 2);
                alpha.push(((n * a + b).clamp(0.0, 1.0) * 255.0 + 0.5) as u8);
            }
        }
        self.grains.push(Grain { alpha, key });
        self.grains.len() - 1
    }

    /// Draws at `w` pixels wide on black. Errors on anything it doesn't know, never guesses.
    pub fn draw(&mut self, words: &[u32], w: u32) -> Result<Drawing, Fail> {
        let mut r = Reader { words, at: 0 };
        if r.word()? != 1 {
            return Err("another version's drawing");
        }
        let flags = r.word()?;
        let view = [r.f()?, r.f()?, r.f()?, r.f()?];
        let fade = if flags & 4 != 0 { Some((r.f()?, r.f()?, rgb(r.word()?))) } else { None };
        let scale = w as f32 / view[2];
        let h = (view[3] * scale).round() as u32;
        let mut defs = Vec::new();
        for _ in 0..r.word()? {
            defs.push(match r.word()? {
                1 => Def::Clip(path(&mut r)?),
                2 => {
                    let (a, b, n) = (r.f()?, r.f()?, r.word()?);
                    let mut stops = Vec::new();
                    for _ in 0..n {
                        stops.push((r.f()?, rgb(r.word()?)));
                    }
                    Def::Gradient(a, b, stops)
                }
                3 => {
                    let (size, turn) = (r.f()?, r.f()?.to_radians());
                    Def::Dots(Dots { size, sin: turn.sin(), cos: turn.cos(), radius: r.f()?, color: rgb(r.word()?) })
                }
                4 => Def::Grain(r.f()?, r.f()?),
                5 => Def::Paper,
                _ => return Err("unknown def"),
            });
        }
        let screen = flags & 1 != 0;
        let mut layers = vec![self.layer(w, h)?];
        let plain = Style {
            fill: Ink::Flat([0; 3]),
            fill_opacity: 1.0,
            stroke: Ink::None,
            width: 1.0,
            stroke_opacity: 1.0,
            join: LineJoin::Miter,
            cap: LineCap::Butt,
            dash: None,
        };
        let mut frames = vec![Frame { style: plain, own: Own::default(), layered: false, offset: (0.0, 0.0), clipped: false }];
        let mut first = true;
        let mut ground = None;
        loop {
            let op = r.word()?;
            match op {
                0 => break,
                1 | 2 | 5 => {
                    let top = frames.last().unwrap();
                    let (style, own) = style(&mut r, &top.style)?;
                    let offset = (top.offset.0 + own.offset.0, top.offset.1 + own.offset.1);
                    let ts = Transform::from_row(scale, 0.0, 0.0, scale, (offset.0 - view[0]) * scale, (offset.1 - view[1]) * scale);
                    let clipped = top.clipped;
                    let layered = own.blend || own.filter.is_some() || own.opacity.is_some();
                    let clips = if let Some(c) = own.clip {
                        if clipped { return Err("a clip in a clip") }
                        let Some(Def::Clip(p)) = defs.get(c) else { return Err("not a clip") };
                        self.set_clip(p.as_ref(), ts, w, h);
                        true
                    } else {
                        clipped
                    };
                    if layered {
                        layers.push(self.layer(w, h)?);
                    }
                    let frame = Frame { style, own, layered, offset, clipped: clips };
                    if op == 2 {
                        frames.push(frame);
                        first = false;
                        continue;
                    }
                    let shape = if op == 1 {
                        path(&mut r)?.map(|p| (p, ts))
                    } else {
                        let (cx, cy, rx, ry, turn) = (r.f()?, r.f()?, r.f()?, r.f()?, r.f()?);
                        let mut b = PathBuilder::new();
                        ellipse(&mut b, cx, cy, rx, ry);
                        let ts = if turn == 0.0 { ts } else { ts.pre_concat(Transform::from_rotate_at(turn, cx, cy)) };
                        b.finish().map(|p| (p, ts))
                    };
                    let layer = layers.last_mut().unwrap();
                    if let Some((p, ts)) = shape {
                        let clip = if frame.clipped { Some(&self.clip[..]) } else { None };
                        if first && covers(&p, ts, w, h) && matches!(frame.style.fill, Ink::Flat(_)) && frame.style.fill_opacity == 1.0 {
                            // The ground: every pixel, so fill it without the path.
                            let Ink::Flat(c) = frame.style.fill else { unreachable!() };
                            fill_all(layer, c);
                            ground = Some(c);
                        } else {
                            shape_in(&mut self.filler, layer, &p, ts, &frame.style, &defs, clip, view, scale, offset)?;
                        }
                    }
                    first = false;
                    if frame.layered {
                        self.close(&mut layers, &frame, &defs, screen, view, scale)?;
                    }
                }
                3 => {
                    let frame = frames.pop().ok_or("unbalanced")?;
                    if frames.is_empty() {
                        return Err("unbalanced");
                    }
                    if frame.layered {
                        self.close(&mut layers, &frame, &defs, screen, view, scale)?;
                    }
                }
                _ => return Err("unknown element"),
            }
        }
        let mut layer = layers.pop().ok_or("unbalanced")?;
        if let Some((from, to, ground)) = fade {
            fade_out(&mut layer, (from - view[1]) * scale, (to - view[1]) * scale, if flags & 2 != 0 { None } else { Some(ground) });
        }
        Ok(Drawing { ground, layer, width: w as usize, height: h as usize })
    }

    fn set_clip(&mut self, p: Option<&Path>, ts: Transform, w: u32, h: u32) {
        let width = w as usize;
        self.clip.clear();
        self.clip.resize(width * h as usize, 0);
        if let Some(p) = p {
            let clip = &mut self.clip;
            self.filler.fill(p, ts, width, h as usize, |y, x, cover| {
                clip[y * width + x..][..cover.len()].copy_from_slice(cover);
            });
        }
    }

    fn close(&mut self, layers: &mut Vec<Layer>, frame: &Frame, defs: &[Def], screen: bool, view: [f32; 4], scale: f32) -> Result<(), Fail> {
        let mut top = layers.pop().ok_or("unbalanced")?;
        let under = layers.last_mut().ok_or("unbalanced")?;
        let (w, h) = (top.width as u32, top.height as u32);
        let grain = match frame.own.filter.map(|f| defs.get(f)) {
            None => None,
            Some(Some(&Def::Grain(a, b))) if self.grain => {
                Some(self.grain(w, h, a, b, scale, view[0] - frame.offset.0, view[1] - frame.offset.1))
            }
            Some(Some(Def::Grain(..))) => None,
            _ => return Err("unknown filter"),
        };
        if frame.own.blend && !screen {
            return Err("multiply");
        }
        let b = top.used;
        if !b.is_empty() {
            under.used.add(b);
            let width = w as usize;
            let opacity = frame.own.opacity.map_or(255, |o| (o * 255.0 + 0.5) as u8);
            let grain = grain.map(|g| &self.grains[g].alpha[..]);
            let source = &top.data;
            let target = &mut under.data;
            for y in b.y0..b.y1 {
                let row = y * width + b.x0..y * width + b.x1;
                blend_row(
                    &mut target[row.start * 4..row.end * 4],
                    &source[row.start * 4..row.end * 4],
                    grain.map(|g| &g[row]),
                    opacity,
                    frame.own.blend,
                );
            }
        }
        top.clear();
        self.spare.push(top);
        Ok(())
    }
}

#[inline(always)]
fn mul(a: u8, b: u8) -> u8 {
    let v = a as u16 * b as u16 + 128;
    ((v + (v >> 8)) >> 8) as u8
}

/// `source` (times grain and opacity) over `target`, or screened onto it. Plain loops over fixed
/// blocks, which the compiler turns into SIMD.
fn blend_row(target: &mut [u8], source: &[u8], grain: Option<&[u8]>, opacity: u8, screen: bool) {
    const N: usize = 16;
    let n = target.len() / 4;
    let mut i = 0;
    while i < n {
        let k = N.min(n - i);
        let src = &source[i * 4..(i + k) * 4];
        if src.iter().fold(0, |a, b| a | b) == 0 {
            i += k;
            continue;
        }
        let mut s = [0u8; N * 4];
        s[..k * 4].copy_from_slice(src);
        let mut m = [opacity; N];
        if let Some(g) = grain {
            m[..k].copy_from_slice(&g[i..i + k]);
            if opacity != 255 {
                for v in &mut m {
                    *v = mul(*v, opacity);
                }
            }
        }
        if grain.is_some() || opacity != 255 {
            let mut wide = [0u8; N * 4];
            for (w, m) in wide.chunks_exact_mut(4).zip(&m) {
                w.copy_from_slice(&[*m; 4]);
            }
            for (s, m) in s.iter_mut().zip(&wide) {
                *s = mul(*s, *m);
            }
        }
        let mut d = [0u8; N * 4];
        d[..k * 4].copy_from_slice(&target[i * 4..(i + k) * 4]);
        if screen {
            for (d, s) in d.iter_mut().zip(&s) {
                *d = *s + mul(*d, 255 - *s);
            }
        } else {
            let mut left = [0u8; N * 4];
            for (l, s) in left.chunks_exact_mut(4).zip(s.chunks_exact(4)) {
                l.copy_from_slice(&[255 - s[3]; 4]);
            }
            for ((d, s), l) in d.iter_mut().zip(&s).zip(&left) {
                *d = s.saturating_add(mul(*d, *l));
            }
        }
        target[i * 4..(i + k) * 4].copy_from_slice(&d[..k * 4]);
        i += k;
    }
}

fn fill_all(layer: &mut Layer, c: [u8; 3]) {
    for p in layer.data.chunks_exact_mut(4) {
        p.copy_from_slice(&[c[0], c[1], c[2], 255]);
    }
}

fn covers(p: &Path, ts: Transform, w: u32, h: u32) -> bool {
    p.len() == 5 && p.bounds().transform(ts).is_some_and(|b| {
        b.left() <= 0.01 && b.top() <= 0.01 && b.right() >= w as f32 - 0.6 && b.bottom() >= h as f32 - 0.6
    })
}

/// The drawing fades to `ground`, or to nothing, between two heights.
fn fade_out(layer: &mut Layer, from: f32, to: f32, ground: Option<[u8; 3]>) {
    let w = layer.width * 4;
    for (y, row) in layer.data.chunks_exact_mut(w).enumerate() {
        let keep = 1.0 - ((y as f32 + 0.5 - from) / (to - from)).clamp(0.0, 1.0);
        if keep >= 1.0 {
            continue;
        }
        let k = (keep * 255.0 + 0.5) as u8;
        for p in row.chunks_exact_mut(4) {
            for v in p.iter_mut() {
                *v = mul(*v, k);
            }
            if let Some(g) = ground {
                for (v, g) in p.iter_mut().zip([g[0], g[1], g[2], 255]) {
                    *v += mul(g, 255 - k);
                }
            }
        }
    }
}

fn style(r: &mut Reader, base: &Style) -> Result<(Style, Own), Fail> {
    let flags = r.word()?;
    let on = |b: u32| flags & b != 0;
    let mut s = base.clone();
    let mut own = Own { blend: on(512), ..Default::default() };
    if on(1) { s.fill = ink(r.word()?) }
    if on(2) { s.fill_opacity = r.f()? }
    if on(4) { s.stroke = ink(r.word()?) }
    if on(8) { s.width = r.f()? }
    if on(16) { s.stroke_opacity = r.f()? }
    if on(32) { s.join = LineJoin::Round }
    if on(64) { s.cap = LineCap::Round }
    if on(128) {
        let n = r.word()? as usize;
        s.dash = StrokeDash::new(r.take(n)?.iter().map(|w| f32::from_bits(*w)).collect(), 0.0);
    }
    if on(256) { own.opacity = Some(r.f()?) }
    let reference = |w: u32| match ink(w) { Ink::Ref(i) => Ok(i), _ => Err("bad reference") };
    if on(1024) { own.filter = Some(reference(r.word()?)?) }
    if on(2048) { own.clip = Some(reference(r.word()?)?) }
    if on(4096) { own.offset = (r.f()?, r.f()?) }
    Ok((s, own))
}

fn path(r: &mut Reader) -> Result<Option<Path>, Fail> {
    let n = r.word()? as usize;
    let words = r.take(n)?;
    let mut p = PathBuilder::with_capacity(n / 2 + 1, n / 2 + 8);
    let mut r = Reader { words, at: 0 };
    while r.at < n {
        let w = r.word()?;
        match w & 7 {
            kind @ (1 | 2) => {
                for (i, xy) in r.take((w >> 3) as usize * 2)?.chunks_exact(2).enumerate() {
                    let (x, y) = (f32::from_bits(xy[0]), f32::from_bits(xy[1]));
                    if i == 0 && kind == 1 { p.move_to(x, y) } else { p.line_to(x, y) }
                }
            }
            3 => p.close(),
            4 => {
                let (x, y) = (r.f()?, r.f()?);
                p.move_to(x, y);
                p.line_to(x + 0.01, y);
            }
            5 => ellipse(&mut p, r.f()?, r.f()?, r.f()?, r.f()?),
            _ => return Err("unknown path command"),
        }
    }
    Ok(p.finish())
}

fn ellipse(p: &mut PathBuilder, cx: f32, cy: f32, rx: f32, ry: f32) {
    const K: f32 = 0.552_284_8;
    let (kx, ky) = (rx * K, ry * K);
    p.move_to(cx - rx, cy);
    p.cubic_to(cx - rx, cy + ky, cx - kx, cy + ry, cx, cy + ry);
    p.cubic_to(cx + kx, cy + ry, cx + rx, cy + ky, cx + rx, cy);
    p.cubic_to(cx + rx, cy - ky, cx + kx, cy - ry, cx, cy - ry);
    p.cubic_to(cx - kx, cy - ry, cx - rx, cy - ky, cx - rx, cy);
    p.close();
}

#[allow(clippy::too_many_arguments)]
fn shape_in(filler: &mut Filler, layer: &mut Layer, p: &Path, ts: Transform, s: &Style, defs: &[Def], clip: Option<&[u8]>, view: [f32; 4], scale: f32, offset: (f32, f32)) -> Result<(), Fail> {
    if s.fill != Ink::None && s.fill_opacity > 0.0 {
        let color = match s.fill {
            Ink::Ref(i) => match defs.get(i) {
                Some(Def::Dots(d)) => Tint::Dots(d),
                Some(Def::Gradient(a, b, stops)) => Tint::Gradient(*a, *b, stops),
                _ => return Err("unknown paint"),
            },
            Ink::Flat(c) => Tint::Flat(c),
            Ink::None => unreachable!(),
        };
        paint_path(filler, layer, p, ts, color, s.fill_opacity, clip, view, scale, offset);
    }
    if s.stroke != Ink::None && s.stroke_opacity > 0.0 && s.width > 0.0 {
        let Ink::Flat(c) = s.stroke else { return Err("unknown paint") };
        let stroke = Stroke { width: s.width, miter_limit: 4.0, line_cap: s.cap, line_join: s.join, dash: None };
        let dashed = s.dash.as_ref().and_then(|d| p.dash(d, scale));
        if let Some(outline) = PathStroker::new().stroke(dashed.as_ref().unwrap_or(p), &stroke, scale) {
            paint_path(filler, layer, &outline, ts, Tint::Flat(c), s.stroke_opacity, clip, view, scale, offset);
        }
    }
    Ok(())
}

#[derive(Clone, Copy)]
enum Tint<'a> {
    Flat([u8; 3]),
    Gradient(f32, f32, &'a [(f32, [u8; 3])]),
    Dots(&'a Dots),
}

fn at_height(u: f32, stops: &[(f32, [u8; 3])]) -> [u8; 3] {
    let Some(i) = stops.iter().position(|s| s.0 >= u) else { return stops.last().map_or([0; 3], |s| s.1) };
    if i == 0 {
        return stops[0].1;
    }
    let ((a, from), (b, to)) = (stops[i - 1], stops[i]);
    let t = if b > a { (u - a) / (b - a) } else { 1.0 };
    [0, 1, 2].map(|c| (from[c] as f32 + (to[c] as f32 - from[c] as f32) * t + 0.5) as u8)
}

#[allow(clippy::too_many_arguments)]
fn paint_path(filler: &mut Filler, layer: &mut Layer, p: &Path, ts: Transform, tint: Tint, opacity: f32, clip: Option<&[u8]>, view: [f32; 4], scale: f32, offset: (f32, f32)) {
    let alpha = (opacity.min(1.0) * 255.0 + 0.5) as u8;
    let (width, height) = (layer.width, layer.height);
    let Layer { data, used, .. } = layer;
    let step = 1.0 / scale;
    let mut scratch: Vec<u8> = Vec::new();
    filler.fill(p, ts, width, height, |y, x, whole: &[u8]| {
        used.add(Bounds { x0: x, y0: y, x1: x + whole.len(), y1: y + 1 });
        let line = &mut data[(y * width + x) * 4..][..whole.len() * 4];
        let cover = if let Some(clip) = clip {
            scratch.clear();
            scratch.extend(whole.iter().zip(&clip[y * width + x..]).map(|(a, b)| mul(*a, *b)));
            &scratch[..]
        } else {
            whole
        };
        let uy = (y as f32 + 0.5) * step + view[1] - offset.1;
        match tint {
            Tint::Flat(c) => tint_row(line, cover, c, alpha),
            Tint::Gradient(a, b, stops) => tint_row(line, cover, at_height((uy - a) / (b - a), stops), alpha),
            Tint::Dots(d) => {
                let half = d.size / 2.0;
                let inverse = 1.0 / d.size;
                for (i, (&c, px)) in cover.iter().zip(line.chunks_exact_mut(4)).enumerate() {
                    if c == 0 {
                        continue;
                    }
                    let ux = ((x + i) as f32 + 0.5) * step + view[0] - offset.0;
                    let (tx, ty) = (ux * d.cos + uy * d.sin, uy * d.cos - ux * d.sin);
                    let (fx, fy) = (tx - (tx * inverse).floor() * d.size - half, ty - (ty * inverse).floor() * d.size - half);
                    let near = ((d.radius - (fx * fx + fy * fy).sqrt()) * scale + 0.5).clamp(0.0, 1.0);
                    if near > 0.0 {
                        let a = (near * opacity * c as f32 + 0.5) as u8;
                        for (v, c) in px.iter_mut().zip([d.color[0], d.color[1], d.color[2], 255]) {
                            *v = mul(c, a).saturating_add(mul(*v, 255 - a));
                        }
                    }
                }
            }
        }
    });
}

/// One colour over a row, as much of it as `cover` says.
fn tint_row(line: &mut [u8], cover: &[u8], c: [u8; 3], alpha: u8) {
    const N: usize = 8;
    let full = [mul(c[0], alpha), mul(c[1], alpha), mul(c[2], alpha), alpha];
    let mut ink = [0u8; N * 4];
    for p in ink.chunks_exact_mut(4) {
        p.copy_from_slice(&full);
    }
    let mut lines = line.chunks_exact_mut(N * 4);
    let mut covers = cover.chunks_exact(N);
    for (d, m) in (&mut lines).zip(&mut covers) {
        match u64::from_le_bytes(m.try_into().unwrap()) {
            0 => continue,
            u64::MAX if alpha == 255 => d.copy_from_slice(&ink),
            u64::MAX => {
                for (d, s) in d.iter_mut().zip(&ink) {
                    *d = s.saturating_add(mul(*d, 255 - alpha));
                }
            }
            _ => {
                let mut wide = [0u8; N * 4];
                for (w, m) in wide.chunks_exact_mut(4).zip(m) {
                    w.copy_from_slice(&[*m; 4]);
                }
                for ((d, s), m) in d.iter_mut().zip(&ink).zip(&wide) {
                    *d = mul(*s, *m).saturating_add(mul(*d, 255 - mul(alpha, *m)));
                }
            }
        }
    }
    for (p, m) in lines.into_remainder().chunks_exact_mut(4).zip(covers.remainder()) {
        let left = 255 - mul(alpha, *m);
        for (d, s) in p.iter_mut().zip(full) {
            *d = mul(s, *m).saturating_add(mul(*d, left));
        }
    }
}
