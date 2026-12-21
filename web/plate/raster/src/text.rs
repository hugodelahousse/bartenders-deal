//! The site's two typefaces, from the outlines `fonts.py` writes.
use tiny_skia_path::{Path, PathBuilder};

pub struct Face(&'static [u8]);

pub const FACES: [Face; 2] = [Face(include_bytes!("condensed.bin")), Face(include_bytes!("mono.bin"))];

impl Face {
    fn u16(&self, at: usize) -> u16 {
        u16::from_le_bytes([self.0[at], self.0[at + 1]])
    }
    fn i16(&self, at: usize) -> f32 {
        self.u16(at) as i16 as f32
    }
    pub fn units(&self) -> f32 {
        self.u16(0) as f32
    }
    /// The height of a capital, in ems.
    pub fn cap(&self) -> f32 {
        self.u16(2) as f32 / self.units()
    }
    fn glyphs(&self) -> usize {
        self.u16(4) as usize
    }
    fn pairs(&self) -> usize {
        self.u16(6) as usize
    }

    /// Where an entry of 8 bytes is in a sorted table.
    fn find(&self, table: usize, n: usize, key: impl Fn(usize) -> u32, want: u32) -> Option<usize> {
        let (mut a, mut b) = (0, n);
        while a < b {
            let m = (a + b) / 2;
            match key(table + m * 8).cmp(&want) {
                std::cmp::Ordering::Equal => return Some(table + m * 8),
                std::cmp::Ordering::Less => a = m + 1,
                std::cmp::Ordering::Greater => b = m,
            }
        }
        None
    }
    fn glyph(&self, c: u32) -> Option<usize> {
        self.find(12, self.glyphs(), |i| self.u16(i) as u32, c)
    }
    fn kerning(&self, a: u32, b: u32) -> f32 {
        let key = |i| (self.u16(i) as u32) << 16 | self.u16(i + 2) as u32;
        self.find(12 + self.glyphs() * 8, self.pairs(), key, a << 16 | b).map_or(0.0, |i| self.i16(i + 4))
    }

    /// Calls `each` with every glyph and where it starts, in the font's units, and returns where
    /// the text ends. None when a character isn't in the font.
    fn set(&self, text: &[u32], mut each: impl FnMut(usize, f32)) -> Option<f32> {
        let mut x = 0.0;
        for (i, c) in text.iter().enumerate() {
            let g = self.glyph(*c)?;
            each(g, x);
            x += self.u16(g + 2) as f32;
            if let Some(next) = text.get(i + 1) {
                x += self.kerning(*c, *next);
            }
        }
        Some(x)
    }

    /// In ems.
    pub fn width(&self, text: &[u32]) -> Option<f32> {
        self.set(text, |_, _| ()).map(|w| w / self.units())
    }

    /// The text's outline, in the font's units, y down, from its baseline.
    pub fn outline(&self, text: &[u32]) -> Option<Path> {
        let words = 12 + (self.glyphs() + self.pairs()) * 8;
        let mut p = PathBuilder::new();
        self.set(text, |g, x| {
            let first = u32::from_le_bytes(self.0[g + 4..g + 8].try_into().unwrap()) as usize;
            let mut at = words + first * 2;
            let point = |at: &mut usize| {
                let v = (x + self.i16(*at), -self.i16(*at + 2));
                *at += 4;
                v
            };
            loop {
                let op = self.u16(at);
                at += 2;
                match op {
                    1 => {
                        let (x, y) = point(&mut at);
                        p.move_to(x, y);
                    }
                    2 => {
                        let (x, y) = point(&mut at);
                        p.line_to(x, y);
                    }
                    3 => {
                        let (cx, cy) = point(&mut at);
                        let (x, y) = point(&mut at);
                        p.quad_to(cx, cy, x, y);
                    }
                    _ => break,
                }
            }
        })?;
        p.finish()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sets_what_it_has_and_refuses_the_rest() {
        let text = |s: &str| s.chars().map(|c| c as u32).collect::<Vec<_>>();
        for face in &FACES {
            assert!((0.6..0.9).contains(&face.cap()));
            for s in ["PIÑA COLADA", "½ OZ", "Crème de mûre, Śliwowica"] {
                assert!(face.width(&text(s)).unwrap() > 1.0);
                let b = face.outline(&text(s)).unwrap().bounds();
                assert!(b.right() <= (face.width(&text(s)).unwrap() + 0.1) * face.units());
            }
            assert_eq!(face.width(&text("ラム")), None);
            assert_eq!(face.width(&[0x1F34B]), None);
            assert_eq!(face.width(&[]), Some(0.0));
        }
        // Kerned: narrower together than apart.
        let w = |s| FACES[0].width(&text(s)).unwrap();
        assert!(w("AV") < w("A") + w("V"));
    }
}
