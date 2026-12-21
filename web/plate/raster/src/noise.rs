//! The riso grain: SVG's feTurbulence (fractalNoise), its first channel only, since the grain is
//! that channel as an alpha.
const SIZE: usize = 256;

pub struct Noise {
    lattice: [usize; SIZE * 2 + 2],
    gradient: [[f32; 2]; SIZE * 2 + 2],
}

fn random(seed: i32) -> i32 {
    let r = 16807 * (seed % 127_773) - 2836 * (seed / 127_773);
    if r <= 0 { r + 2_147_483_647 } else { r }
}

impl Noise {
    pub fn new(seed: i32) -> Self {
        let mut n = Noise { lattice: [0; SIZE * 2 + 2], gradient: [[0.0; 2]; SIZE * 2 + 2] };
        let mut seed = seed.max(1);
        for channel in 0..4 {
            for i in 0..SIZE {
                n.lattice[i] = i;
                let mut g = [0f64; 2];
                for v in &mut g {
                    seed = random(seed);
                    *v = ((seed % 512) - 256) as f64 / 256.0;
                }
                let len = (g[0] * g[0] + g[1] * g[1]).sqrt();
                if channel == 0 {
                    n.gradient[i] = [(g[0] / len) as f32, (g[1] / len) as f32];
                }
            }
        }
        for i in (1..SIZE).rev() {
            seed = random(seed);
            n.lattice.swap(i, seed as usize % SIZE);
        }
        for i in 0..SIZE + 2 {
            n.lattice[SIZE + i] = n.lattice[i];
            n.gradient[SIZE + i] = n.gradient[i];
        }
        n
    }

    fn noise2(&self, x: f32, y: f32) -> f32 {
        let (tx, ty) = (x + 4096.0, y + 4096.0);
        let (ix, iy) = (tx as usize, ty as usize);
        let (rx, ry) = (tx - ix as f32, ty - iy as f32);
        let (bx0, bx1) = (ix & 255, (ix + 1) & 255);
        let (by0, by1) = (iy & 255, (iy + 1) & 255);
        let (i, j) = (self.lattice[bx0], self.lattice[bx1]);
        let g = |a: usize, x: f32, y: f32| {
            let q = self.gradient[self.lattice[a]];
            x * q[0] + y * q[1]
        };
        let curve = |t: f32| t * t * (3.0 - 2.0 * t);
        let (sx, sy) = (curve(rx), curve(ry));
        let lerp = |t: f32, a: f32, b: f32| a + t * (b - a);
        let a = lerp(sx, g(i + by0, rx, ry), g(j + by0, rx - 1.0, ry));
        let b = lerp(sx, g(i + by1, rx, ry - 1.0), g(j + by1, rx - 1.0, ry - 1.0));
        lerp(sy, a, b)
    }

    /// 0 to 1, about 0.5 on average.
    pub fn fractal(&self, x: f32, y: f32, frequency: f32, octaves: u32) -> f32 {
        let (mut x, mut y, mut sum, mut k) = (x * frequency, y * frequency, 0.0, 1.0);
        for _ in 0..octaves {
            sum += self.noise2(x, y) * k;
            x *= 2.0;
            y *= 2.0;
            k *= 0.5;
        }
        (sum + 1.0) / 2.0
    }
}
