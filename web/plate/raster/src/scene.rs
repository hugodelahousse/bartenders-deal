//! Draws the display list Swift writes (`Packages/PlateWasm/…/SceneBytes.swift`), straight to
//! pixels, on a black page or none.
use crate::noise::Noise;
use crate::fill::Filler;
use crate::text::Face;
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

/// How much of an ink the grain lets through, worked out once per page size and kept.
struct Grain {
    alpha: Vec<u8>,
    key: [u32; 5],
}

/// A page and what it takes to draw on it. Keeps its buffers and grain from one page to the next.
pub struct Canvas {
    page: Layer,
    ground: [u8; 4],
    /// Grain units per pixel.
    grain_scale: f32,
    noise: Noise,
    grains: Vec<Grain>,
    spare: Vec<Layer>,
    clip: Vec<u8>,
    filler: Filler,
}

/// Where a drawing goes: its units times `scale`, moved to `x`, `y`.
#[derive(Clone, Copy)]
pub struct Place {
    pub scale: f32,
    pub x: f32,
    pub y: f32,
}

/// Left, top, right, bottom, in a drawing's units.
type Extent = [f32; 4];
const NOWHERE: Extent = [f32::MAX, f32::MAX, f32::MIN, f32::MIN];

struct Frame {
    style: Style,
    own: Own,
    /// The group draws into its own layer, blended when it closes.
    layered: bool,
    offset: (f32, f32),
    clipped: bool,
    /// Only for measuring: the clip's own extent, and how opaque the groups around this are.
    within: Extent,
    solid: f32,
}

impl Canvas {
    pub fn new() -> Self {
        Canvas { page: Layer::new(1, 1), ground: [0; 4], grain_scale: 1.0, noise: Noise::new(4), grains: vec![], spare: vec![], clip: vec![], filler: Filler::default() }
    }

    /// Starts a page, clear or black. `grain`: how many pixels a unit of the grain is.
    pub fn start(&mut self, w: u32, h: u32, grain: f32, clear: bool) -> Result<(), Fail> {
        if w == 0 || h == 0 || w > 4096 || h > 4096 {
            return Err("bad size");
        }
        if (self.page.width, self.page.height) != (w as usize, h as usize) {
            self.page = Layer::new(w, h);
            self.spare.clear();
        }
        self.ground = [0, 0, 0, if clear { 0 } else { 255 }];
        fill_all(&mut self.page, self.ground);
        self.page.used = Bounds::NONE;
        self.grain_scale = grain;
        Ok(())
    }

    pub fn png(&self) -> Vec<u8> {
        let (p, u) = (&self.page, self.page.used);
        let bounds = if u.is_empty() { [0; 4] } else { [u.x0, u.y0, u.x1, u.y1] };
        crate::png::encode(&p.data, p.width, p.height, bounds, self.ground)
    }
    pub fn pixels(&self) -> &[u8] {
        &self.page.data
    }

    fn grain(&mut self, w: u32, h: u32, a: f32, b: f32) -> usize {
        let scale = self.grain_scale;
        let key = [w, h, a.to_bits(), b.to_bits(), scale.to_bits()];
        if let Some(i) = self.grains.iter().position(|g| g.key == key) {
            return i;
        }
        // On a small drink the grain is finer than a pixel: average it, or it turns to noise.
        let fine = (2.0 / scale).ceil().clamp(1.0, 4.0) as u32;
        let mut alpha = Vec::with_capacity((w * h) as usize);
        for py in 0..h {
            for px in 0..w {
                let mut sum = 0.0;
                for i in 0..fine * fine {
                    let at = |p: u32, i: u32| (p as f32 + i as f32 / fine as f32) / scale;
                    let n = self.noise.fractal(at(px, i % fine), at(py, i / fine), 1.25, 2);
                    sum += (n * a + b).clamp(0.0, 1.0);
                }
                alpha.push((sum / (fine * fine) as f32 * 255.0 + 0.5) as u8);
            }
        }
        self.grains.push(Grain { alpha, key });
        self.grains.len() - 1
    }

    /// A line of text from its baseline. False when the face lacks one of its characters.
    pub fn text(&mut self, face: &Face, text: &[u32], size: f32, x: f32, y: f32, color: [u8; 3]) -> bool {
        if face.width(text).is_none() {
            return false;
        }
        if let Some(p) = face.outline(text) {
            let k = size / face.units();
            let ts = Transform::from_row(k, 0.0, 0.0, k, x, y);
            paint_path(&mut self.filler, &mut self.page, &p, ts, Tint::Flat(color), 1.0, None);
        }
        true
    }

    /// What the drawing covers, whatever its frame: a clear ground isn't part of it.
    pub fn measure(&mut self, words: &[u32]) -> Result<Extent, Fail> {
        let mut extent = NOWHERE;
        self.run(words, Place { scale: 1.0, x: 0.0, y: 0.0 }, Some(&mut extent))?;
        if extent[0] >= extent[2] { Err("an empty drawing") } else { Ok(extent) }
    }

    /// Draws on the page. Errors on anything it doesn't know, never guesses.
    pub fn draw(&mut self, words: &[u32], place: Place) -> Result<(), Fail> {
        self.run(words, place, None)
    }

    fn run(&mut self, words: &[u32], place: Place, mut measured: Option<&mut Extent>) -> Result<(), Fail> {
        let mut r = Reader { words, at: 0 };
        if r.word()? != 1 {
            return Err("another version's drawing");
        }
        let flags = r.word()?;
        if flags & 1 == 0 || flags & 2 == 0 {
            return Err("only drawings on a clear, dark ground");
        }
        if flags & 4 != 0 {
            return Err("only whole drinks");
        }
        r.take(4)?; // its frame, which `measure` replaces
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
        let everywhere = [f32::MIN, f32::MIN, f32::MAX, f32::MAX];
        let mut frames = vec![Frame { style: plain, own: Own::default(), layered: false, offset: (0.0, 0.0), clipped: false, within: everywhere, solid: 1.0 }];
        // The page is the bottom one. On an error it's lost, and the next `start` makes another.
        let mut layers = vec![std::mem::replace(&mut self.page, Layer::new(1, 1))];
        loop {
            let op = r.word()?;
            match op {
                0 => break,
                1 | 2 | 5 => {
                    let top = frames.last().unwrap();
                    let (style, own) = style(&mut r, &top.style)?;
                    let offset = (top.offset.0 + own.offset.0, top.offset.1 + own.offset.1);
                    let ts = Transform::from_row(place.scale, 0.0, 0.0, place.scale, offset.0 * place.scale + place.x, offset.1 * place.scale + place.y);
                    let solid = top.solid * own.opacity.unwrap_or(1.0);
                    let layered = measured.is_none() && (own.blend || own.filter.is_some() || own.opacity.is_some());
                    let (mut clipped, mut within) = (top.clipped, top.within);
                    if let Some(c) = own.clip {
                        if clipped { return Err("a clip in a clip") }
                        let Some(Def::Clip(p)) = defs.get(c) else { return Err("not a clip") };
                        if measured.is_some() {
                            within = p.as_ref().and_then(|p| p.bounds().transform(ts)).map_or(NOWHERE, |b| [b.left(), b.top(), b.right(), b.bottom()]);
                        } else {
                            self.set_clip(p.as_ref(), ts, layers[0].width, layers[0].height);
                        }
                        clipped = true;
                    }
                    if layered {
                        let (w, h) = (layers[0].width as u32, layers[0].height as u32);
                        layers.push(self.spare.pop().unwrap_or_else(|| Layer::new(w, h)));
                    }
                    let frame = Frame { style, own, layered, offset, clipped, within, solid };
                    if op == 2 {
                        frames.push(frame);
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
                    if let Some((p, ts)) = shape {
                        if let Some(extent) = measured.as_deref_mut() {
                            grow(extent, &p, ts, &frame);
                        } else {
                            let clip = if frame.clipped { Some(&self.clip[..]) } else { None };
                            shape_in(&mut self.filler, layers.last_mut().unwrap(), &p, ts, &frame.style, &defs, clip)?;
                        }
                    }
                    if frame.layered {
                        self.close(&mut layers, &frame, &defs)?;
                    }
                }
                3 => {
                    let frame = frames.pop().ok_or("unbalanced")?;
                    if frames.is_empty() {
                        return Err("unbalanced");
                    }
                    if frame.layered {
                        self.close(&mut layers, &frame, &defs)?;
                    }
                }
                _ => return Err("unknown element"),
            }
        }
        if layers.len() != 1 {
            return Err("unbalanced");
        }
        self.page = layers.pop().unwrap();
        Ok(())
    }

    fn set_clip(&mut self, p: Option<&Path>, ts: Transform, width: usize, height: usize) {
        self.clip.clear();
        self.clip.resize(width * height, 0);
        if let Some(p) = p {
            let clip = &mut self.clip;
            self.filler.fill(p, ts, width, height, |y, x, cover| {
                clip[y * width + x..][..cover.len()].copy_from_slice(cover);
            });
        }
    }

    fn close(&mut self, layers: &mut Vec<Layer>, frame: &Frame, defs: &[Def]) -> Result<(), Fail> {
        let mut top = layers.pop().ok_or("unbalanced")?;
        let under = layers.last_mut().ok_or("unbalanced")?;
                let grain = match frame.own.filter.map(|f| defs.get(f)) {
            None => None,
            Some(Some(&Def::Grain(a, b))) => Some(self.grain(under.width as u32, under.height as u32, a, b)),
            _ => return Err("unknown filter"),
        };
        let b = top.used;
        if !b.is_empty() {
            under.used.add(b);
            let width = top.width;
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

fn fill_all(layer: &mut Layer, c: [u8; 4]) {
    for p in layer.data.chunks_exact_mut(4) {
        p.copy_from_slice(&c);
    }
}

/// Takes a shape into what the drawing covers, unless it's too faint to see.
fn grow(extent: &mut Extent, p: &Path, ts: Transform, frame: &Frame) {
    let s = &frame.style;
    let filled = s.fill != Ink::None && s.fill_opacity * frame.solid > 0.03;
    let stroked = s.stroke != Ink::None && s.stroke_opacity * frame.solid > 0.03;
    let Some(b) = p.bounds().transform(ts) else { return };
    if !filled && !stroked {
        return;
    }
    let out = if stroked { s.width / 2.0 } else { 0.0 };
    let (c, e) = (frame.within, extent);
    let (l, t) = ((b.left() - out).max(c[0]), (b.top() - out).max(c[1]));
    let (r, b) = ((b.right() + out).min(c[2]), (b.bottom() + out).min(c[3]));
    if l < r && t < b {
        *e = [e[0].min(l), e[1].min(t), e[2].max(r), e[3].max(b)];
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

fn shape_in(filler: &mut Filler, layer: &mut Layer, p: &Path, ts: Transform, s: &Style, defs: &[Def], clip: Option<&[u8]>) -> Result<(), Fail> {
    // Upright whatever `ts` turns: how large a unit is.
    let scale = ts.sx.hypot(ts.ky);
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
        paint_path(filler, layer, p, ts, color, s.fill_opacity, clip);
    }
    if s.stroke != Ink::None && s.stroke_opacity > 0.0 && s.width > 0.0 {
        let Ink::Flat(c) = s.stroke else { return Err("unknown paint") };
        let stroke = Stroke { width: s.width, miter_limit: 4.0, line_cap: s.cap, line_join: s.join, dash: None };
        let dashed = s.dash.as_ref().and_then(|d| p.dash(d, scale));
        if let Some(outline) = PathStroker::new().stroke(dashed.as_ref().unwrap_or(p), &stroke, scale) {
            paint_path(filler, layer, &outline, ts, Tint::Flat(c), s.stroke_opacity, clip);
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

fn paint_path(filler: &mut Filler, layer: &mut Layer, p: &Path, ts: Transform, tint: Tint, opacity: f32, clip: Option<&[u8]>) {
    let alpha = (opacity.min(1.0) * 255.0 + 0.5) as u8;
    let (width, height) = (layer.width, layer.height);
    let Layer { data, used, .. } = layer;
    // Dots and gradients are in the drawing's own units, never turned.
    let step = 1.0 / ts.sx;
    let scale = ts.sx;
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
        let uy = (y as f32 + 0.5 - ts.ty) * step;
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
                    let ux = ((x + i) as f32 + 0.5 - ts.tx) * step;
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
