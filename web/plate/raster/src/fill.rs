//! Fills a path with anti-aliasing: four lines per pixel row, exact across. Only flat colours and
//! small shapes matter here, so there's no pixel pipeline: a row of coverage, then one blend.
use tiny_skia_path::{Path, PathSegment, Point, Transform};

const LINES: f32 = 4.0;

struct Edge {
    from: i32,
    to: i32,
    /// 16 fractional bits, at the current line, and its step per line.
    x: i64,
    step: i64,
    wind: i32,
}

#[derive(Default)]
pub struct Filler {
    edges: Vec<Edge>,
    active: Vec<usize>,
    /// Changes in coverage along a row, summed up to give the coverage.
    row: Vec<i16>,
    cover: Vec<u8>,
}

impl Filler {
    fn line(&mut self, a: Point, b: Point, height: f32) {
        let (a, b, wind) = if a.y <= b.y { (a, b, 1) } else { (b, a, -1) };
        let (ya, yb) = (a.y * LINES, b.y * LINES);
        // Lines are sampled at their middle.
        let from = (ya - 0.5).ceil().max(0.0);
        let to = (yb - 0.5).ceil().min(height * LINES);
        if from >= to {
            return;
        }
        let slope = (b.x - a.x) / (yb - ya);
        let x = a.x + (from + 0.5 - ya) * slope;
        self.edges.push(Edge {
            from: from as i32,
            to: to as i32,
            x: (x * 65536.0) as i64,
            step: (slope * 65536.0) as i64,
            wind,
        });
    }

    fn flatten(&mut self, path: &Path, ts: Transform, height: f32) {
        self.edges.clear();
        let map = |p: Point| Point::from_xy(p.x * ts.sx + p.y * ts.kx + ts.tx, p.x * ts.ky + p.y * ts.sy + ts.ty);
        let (mut start, mut at) = (Point::zero(), Point::zero());
        let steps = |a: Point, b: Point, c: Point| {
            let bend = (a.x - 2.0 * b.x + c.x).abs() + (a.y - 2.0 * b.y + c.y).abs();
            (bend * 1.5).sqrt().ceil().clamp(1.0, 64.0)
        };
        for s in path.segments() {
            match s {
                PathSegment::MoveTo(p) => {
                    self.line(at, start, height);
                    at = map(p);
                    start = at;
                }
                PathSegment::LineTo(p) => {
                    let p = map(p);
                    self.line(at, p, height);
                    at = p;
                }
                PathSegment::QuadTo(b, c) => {
                    let (a, b, c) = (at, map(b), map(c));
                    let n = steps(a, b, c);
                    for i in 1..=n as i32 {
                        let t = i as f32 / n;
                        let u = 1.0 - t;
                        let f = |a: f32, b: f32, c: f32| a * u * u + 2.0 * b * u * t + c * t * t;
                        let p = Point::from_xy(f(a.x, b.x, c.x), f(a.y, b.y, c.y));
                        self.line(at, p, height);
                        at = p;
                    }
                }
                PathSegment::CubicTo(b, c, d) => {
                    let (a, b, c, d) = (at, map(b), map(c), map(d));
                    let n = (steps(a, b, c).max(steps(b, c, d)) * 1.5).ceil();
                    for i in 1..=n as i32 {
                        let t = i as f32 / n;
                        let u = 1.0 - t;
                        let f = |a: f32, b: f32, c: f32, d: f32| a * u * u * u + 3.0 * b * u * u * t + 3.0 * c * u * t * t + d * t * t * t;
                        let p = Point::from_xy(f(a.x, b.x, c.x, d.x), f(a.y, b.y, c.y, d.y));
                        self.line(at, p, height);
                        at = p;
                    }
                }
                PathSegment::Close => {
                    self.line(at, start, height);
                    at = start;
                }
            }
        }
        self.line(at, start, height);
    }

    /// Calls `paint(y, x, coverage)` for the stretches of each row that have any.
    pub fn fill(&mut self, path: &Path, ts: Transform, width: usize, height: usize, mut paint: impl FnMut(usize, usize, &[u8])) {
        self.flatten(path, ts, height as f32);
        if self.edges.is_empty() {
            return;
        }
        self.edges.sort_unstable_by_key(|e| e.from);
        self.row.resize(width + 34, 0);
        self.cover.resize(width + 34, 0);
        self.active.clear();
        let limit = (width as i64) << 16;
        let mut next = 0;
        let mut line = self.edges[0].from;
        let (mut left, mut right) = (width, 0usize);
        while next < self.edges.len() || !self.active.is_empty() {
            if self.active.is_empty() && self.edges[next].from > line {
                if (self.edges[next].from >> 2) != line >> 2 && left < right {
                    self.finish(line >> 2, left, right, width, &mut paint);
                    (left, right) = (width, 0);
                }
                line = self.edges[next].from;
            }
            while next < self.edges.len() && self.edges[next].from <= line {
                self.active.push(next);
                next += 1;
            }
            // Nearly sorted from the line before.
            for i in 1..self.active.len() {
                let mut j = i;
                while j > 0 && self.edges[self.active[j - 1]].x > self.edges[self.active[j]].x {
                    self.active.swap(j - 1, j);
                    j -= 1;
                }
            }
            let (mut wind, mut from) = (0, 0);
            for &i in &self.active {
                let e = &mut self.edges[i];
                if wind == 0 {
                    from = e.x;
                }
                wind += e.wind;
                if wind == 0 {
                    let (a, b) = (from.clamp(0, limit), e.x.clamp(0, limit));
                    if a < b {
                        let (ia, ib) = ((a >> 16) as usize, (b >> 16) as usize);
                        let (fa, fb) = (((a >> 10) & 63) as i16, ((b >> 10) & 63) as i16);
                        self.row[ia] += 64 - fa;
                        self.row[ia + 1] += fa;
                        self.row[ib] -= 64 - fb;
                        self.row[ib + 1] -= fb;
                        left = left.min(ia);
                        right = right.max(ib + 1);
                    }
                }
                e.x += e.step;
            }
            line += 1;
            let edges = &self.edges;
            self.active.retain(|&i| edges[i].to > line);
            if line & 3 == 0 || (self.active.is_empty() && next == self.edges.len()) {
                if left < right {
                    self.finish((line - 1) >> 2, left, right, width, &mut paint);
                }
                (left, right) = (width, 0);
            }
        }
    }

    fn finish(&mut self, y: i32, left: usize, right: usize, width: usize, paint: &mut impl FnMut(usize, usize, &[u8])) {
        let end = right.min(width);
        let mut sum = 0i16;
        let mut x = left;
        let mut start = None;
        while x < end {
            let n = 16.min(end - x);
            let flat = self.row[x..x + 16].iter().fold(0, |a, b| a | *b) == 0;
            if flat && sum == 0 {
                if let Some(s) = start.take() {
                    paint(y as usize, s, &self.cover[s..x]);
                }
                x += n;
                continue;
            }
            start.get_or_insert(x);
            if flat {
                self.cover[x..x + 16].fill(sum.min(255) as u8);
            } else {
                for (r, c) in self.row[x..x + n].iter().zip(&mut self.cover[x..x + n]) {
                    sum += r;
                    *c = sum.clamp(0, 255) as u8;
                }
            }
            x += n;
        }
        if let Some(s) = start {
            paint(y as usize, s, &self.cover[s..end]);
        }
        self.row[left..right + 1].fill(0);
    }
}
