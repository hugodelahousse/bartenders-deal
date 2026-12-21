//! A PNG writer for these drawings: 256 colours or fewer, no filter, and Huffman codes with runs
//! only. Grain has no repeats worth searching for, and flat ground is one long run.

/// 5 bits a colour and 3 of alpha: enough to pick a palette from.
#[inline(always)]
fn bin(p: u32) -> usize {
    (p >> 14 & 0x38000 | (p & 0xF8) << 7 | p >> 6 & 0x3E0 | p >> 19 & 0x1F) as usize
}
const BINS: usize = 1 << 18;

#[derive(Clone, Copy)]
struct Tally {
    n: u32,
    sum: [u32; 4],
}

struct Box_ {
    from: usize,
    to: usize,
    spread: u64,
    axis: usize,
}

/// How much a difference in each channel shows. Alpha only does off a black page, and less there.
const WEIGHT: [f64; 4] = [1.0, 1.0, 1.0, 0.25];

fn measure(bins: &[(u32, Tally)], from: usize, to: usize) -> Box_ {
    let (mut n, mut sum, mut square) = (0f64, [0f64; 4], [0f64; 4]);
    for (_, t) in &bins[from..to] {
        let k = t.n as f64;
        n += k;
        for c in 0..4 {
            let v = t.sum[c] as f64;
            sum[c] += v;
            square[c] += v * v / k;
        }
    }
    let spread = [0, 1, 2, 3].map(|c| (square[c] - sum[c] * sum[c] / n).max(0.0) * WEIGHT[c]);
    let axis = (0..4).max_by(|a, b| spread[*a].total_cmp(&spread[*b])).unwrap();
    Box_ { from, to, spread: if to - from > 1 { spread[axis] as u64 } else { 0 }, axis }
}

/// Splits the colours in use, widest first, into at most `most` averages. Fills `index` (one
/// entry per tally) with each one's place in the palette.
fn palette(tallies: &[Tally], index: &mut [u8], most: usize) -> Vec<[u8; 4]> {
    let mut bins: Vec<(u32, Tally)> = tallies.iter().enumerate().map(|(i, t)| (i as u32, *t)).collect();
    let end = bins.len();
    let mut boxes = vec![measure(&bins, 0, end)];
    while boxes.len() < most {
        let (i, widest) = boxes.iter().enumerate().max_by_key(|(_, b)| b.spread).unwrap();
        if widest.spread == 0 {
            break;
        }
        let Box_ { from, to, axis, .. } = *widest;
        let (mut n, mut sum) = (0u64, 0u64);
        for (_, t) in &bins[from..to] {
            n += t.n as u64;
            sum += t.sum[axis] as u64;
        }
        // Parted at the mean, without sorting.
        let (mut a, mut b) = (from, to);
        while a < b {
            let t = &bins[a].1;
            if t.sum[axis] as u64 * n <= sum * t.n as u64 { a += 1 } else { b -= 1; bins.swap(a, b) }
        }
        if a == from || a == to {
            boxes[i].spread = 0;
            continue;
        }
        boxes[i] = measure(&bins, from, a);
        boxes.push(measure(&bins, a, to));
    }
    boxes.iter().enumerate().map(|(i, b)| {
        let (mut n, mut sum) = (0u64, [0u64; 4]);
        for (bin, t) in &bins[b.from..b.to] {
            index[*bin as usize] = i as u8;
            n += t.n as u64;
            for c in 0..4 { sum[c] += t.sum[c] as u64 }
        }
        sum.map(|s| ((s + n / 2) / n) as u8)
    }).collect()
}

/// `rgba` has its alpha multiplied in, and is plain `ground` outside `bounds` (x0, y0, x1, y1).
pub fn encode(rgba: &[u8], width: usize, height: usize, bounds: [usize; 4], ground: [u8; 4]) -> Vec<u8> {
    let [x0, y0, x1, y1] = bounds;
    let n = width * height;
    // Only the bins in use have a tally. The first is the ground's, weighed so heavily that its own
    // colour stays exact.
    let mut tallies = vec![Tally { n: 1 << 20, sum: ground.map(|c| (c as u32) << 20) }];
    let mut places = vec![u32::MAX; BINS];
    let mut bins: Vec<u32> = Vec::with_capacity((x1 - x0) * (y1 - y0));
    let behind = u32::from_le_bytes(ground);
    places[bin(behind)] = 0;
    let rows = || rgba.chunks_exact(width * 4).take(y1).skip(y0).map(|r| &r[x0 * 4..x1 * 4]);
    for row in rows() {
        for p in row.chunks_exact(4) {
            let p = u32::from_le_bytes(p.try_into().unwrap());
            if p == behind {
                bins.push(0);
                continue;
            }
            let place = &mut places[bin(p)];
            if *place == u32::MAX {
                *place = tallies.len() as u32;
                tallies.push(Tally { n: 0, sum: [0; 4] });
            }
            bins.push(*place);
            let t = &mut tallies[*place as usize];
            t.n += 1;
            t.sum[0] += p & 255;
            t.sum[1] += p >> 8 & 255;
            t.sum[2] += p >> 16 & 255;
            t.sum[3] += p >> 24;
        }
    }
    let mut index = vec![0u8; tallies.len()];
    let mut colors = palette(&tallies, &mut index, 256);
    // The ground is colour 0, so empty rows are all zeros, filter byte included.
    let at = index[0];
    colors.swap(0, at as usize);
    for i in &mut index {
        if *i == at { *i = 0 } else if *i == 0 { *i = at }
    }
    let mut raw = vec![0u8; (width + 1) * (y1 - y0)];
    if x1 > x0 {
        for (line, bins) in raw.chunks_exact_mut(width + 1).zip(bins.chunks_exact(x1 - x0)) {
            for (v, b) in line[1 + x0..].iter_mut().zip(bins) {
                *v = index[*b as usize];
            }
        }
    }
    let (above, below) = (y0 * (width + 1), (height - y1) * (width + 1));
    let mut out = Vec::with_capacity(n / 6 + 2048);
    out.extend_from_slice(b"\x89PNG\r\n\x1a\n");
    let mut head = Vec::new();
    head.extend_from_slice(&(width as u32).to_be_bytes());
    head.extend_from_slice(&(height as u32).to_be_bytes());
    head.extend_from_slice(&[8, 3, 0, 0, 0]);
    chunk(&mut out, b"IHDR", |o| o.extend_from_slice(&head));
    chunk(&mut out, b"PLTE", |o| o.extend(colors.iter().flat_map(plain)));
    if ground[3] != 255 {
        chunk(&mut out, b"tRNS", |o| o.extend(colors.iter().map(|c| c[3])));
    }
    chunk(&mut out, b"IDAT", |o| {
        o.extend_from_slice(&[0x78, 0x01]);
        deflate(above, &raw, below, o);
        o.extend_from_slice(&adler(above, &raw, below).to_be_bytes());
    });
    chunk(&mut out, b"IEND", |_| {});
    out
}

/// The colour without its alpha multiplied in, as PNG has it.
fn plain(c: &[u8; 4]) -> [u8; 3] {
    let a = c[3].max(1) as u32;
    [0, 1, 2].map(|i| ((c[i] as u32 * 255 + a / 2) / a).min(255) as u8)
}

fn chunk(out: &mut Vec<u8>, name: &[u8; 4], write: impl FnOnce(&mut Vec<u8>)) {
    let start = out.len();
    out.extend_from_slice(&[0; 4]);
    out.extend_from_slice(name);
    write(out);
    let n = (out.len() - start - 8) as u32;
    out[start..start + 4].copy_from_slice(&n.to_be_bytes());
    let c = crc(&out[start + 4..]);
    out.extend_from_slice(&c.to_be_bytes());
}

const CRC: [[u32; 256]; 8] = {
    let mut t = [[0u32; 256]; 8];
    let mut i = 0;
    while i < 256 {
        let mut c = i as u32;
        let mut k = 0;
        while k < 8 {
            c = if c & 1 != 0 { 0xEDB8_8320 ^ (c >> 1) } else { c >> 1 };
            k += 1;
        }
        t[0][i] = c;
        i += 1;
    }
    let mut k = 1;
    while k < 8 {
        let mut i = 0;
        while i < 256 {
            t[k][i] = (t[k - 1][i] >> 8) ^ t[0][(t[k - 1][i] & 255) as usize];
            i += 1;
        }
        k += 1;
    }
    t
};

fn crc(data: &[u8]) -> u32 {
    let mut c = !0u32;
    let mut eights = data.chunks_exact(8);
    for b in &mut eights {
        let a = c ^ u32::from_le_bytes([b[0], b[1], b[2], b[3]]);
        c = CRC[7][(a & 255) as usize] ^ CRC[6][(a >> 8 & 255) as usize] ^ CRC[5][(a >> 16 & 255) as usize] ^ CRC[4][(a >> 24) as usize]
            ^ CRC[3][b[4] as usize] ^ CRC[2][b[5] as usize] ^ CRC[1][b[6] as usize] ^ CRC[0][b[7] as usize];
    }
    for b in eights.remainder() {
        c = CRC[0][((c ^ *b as u32) & 255) as usize] ^ (c >> 8);
    }
    !c
}

/// Of `above` zeros, `data` and `below` zeros.
fn adler(above: usize, data: &[u8], below: usize) -> u32 {
    let (mut a, mut b) = (1u32, (above % 65521) as u32);
    for part in data.chunks(5552) {
        // In blocks of 32: the sum, and the sum weighted by place, both of which vectorise.
        let mut blocks = part.chunks_exact(32);
        for block in &mut blocks {
            let (mut s, mut w) = (0u32, 0u32);
            for (i, v) in block.iter().enumerate() {
                s += *v as u32;
                w += *v as u32 * (32 - i as u32);
            }
            b += 32 * a + w;
            a += s;
        }
        for v in blocks.remainder() {
            a += *v as u32;
            b += a;
        }
        a %= 65521;
        b %= 65521;
    }
    b = ((b as u64 + a as u64 * below as u64) % 65521) as u32;
    b << 16 | a
}

struct Bits<'a> {
    out: &'a mut Vec<u8>,
    held: u64,
    n: u32,
}

impl Bits<'_> {
    #[inline(always)]
    fn put(&mut self, v: u32, n: u32) {
        self.held |= (v as u64) << self.n;
        self.n += n;
        if self.n >= 32 {
            self.out.extend_from_slice(&(self.held as u32).to_le_bytes());
            self.held >>= 32;
            self.n -= 32;
        }
    }
    fn end(self) {
        let bytes = self.n.div_ceil(8) as usize;
        self.out.extend_from_slice(&self.held.to_le_bytes()[..bytes]);
    }
}

/// Code lengths no longer than `limit`.
fn lengths(counts: &[u32], limit: u8) -> Vec<u8> {
    let mut len = vec![0u8; counts.len()];
    let mut counts = counts.to_vec();
    loop {
        // (weight, node); parents point up.
        let mut leaves: Vec<(u32, usize)> = counts.iter().enumerate().filter(|(_, c)| **c > 0).map(|(i, c)| (*c, i)).collect();
        if leaves.len() < 2 {
            for (_, i) in leaves { len[i] = 1 }
            return len;
        }
        leaves.sort_unstable();
        let n = leaves.len();
        let mut weight: Vec<u32> = leaves.iter().map(|l| l.0).collect();
        let mut parent = vec![0usize; 2 * n - 1];
        let (mut a, mut b) = (0, n);
        for next in n..2 * n - 1 {
            let mut w = 0;
            for _ in 0..2 {
                let k = if a < n && (b >= next || weight[a] <= weight[b]) { a += 1; a - 1 } else { b += 1; b - 1 };
                parent[k] = next;
                w += weight[k];
            }
            weight.push(w);
        }
        let mut depth = vec![0u8; 2 * n - 1];
        for k in (0..2 * n - 2).rev() { depth[k] = depth[parent[k]] + 1 }
        if depth[..n].iter().all(|d| *d <= limit) {
            for (k, l) in leaves.iter().enumerate() { len[l.1] = depth[k] }
            return len;
        }
        for c in &mut counts { if *c > 0 { *c = *c / 2 + 1 } }
    }
}

fn codes(len: &[u8]) -> Vec<u16> {
    let mut next = [0u16; 16];
    let mut count = [0u16; 16];
    for l in len { count[*l as usize] += 1 }
    count[0] = 0;
    for i in 1..16 { next[i] = (next[i - 1] + count[i - 1]) << 1 }
    len.iter().map(|l| {
        if *l == 0 { return 0 }
        let c = next[*l as usize];
        next[*l as usize] += 1;
        c.reverse_bits() >> (16 - *l)
    }).collect()
}

/// (symbol, extra bits, their value) of a run length, 3 to 258.
fn run_symbol(n: usize) -> (usize, u32, u32) {
    const BASE: [u16; 29] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
    let i = BASE.partition_point(|b| *b as usize <= n) - 1;
    let extra = if i < 8 || i == 28 { 0 } else { (i as u32 - 4) / 4 };
    (257 + i, extra, n as u32 - BASE[i] as u32)
}

/// One block of `above` zeros, `data` and `below` zeros. Runs repeat the byte before.
fn deflate(above: usize, data: &[u8], below: usize, out: &mut Vec<u8>) {
    // A literal is itself; a run is 256 | its length << 16.
    let mut tokens: Vec<u32> = Vec::with_capacity(data.len() / 2 + 8192);
    let mut counts = [0u32; 286];
    let mut emit = |v: u8, mut n: usize| {
        let mut literal = |tokens: &mut Vec<u32>| {
            tokens.push(v as u32);
            counts[v as usize] += 1;
        };
        if n < 4 {
            for _ in 0..n { literal(&mut tokens) }
            return;
        }
        literal(&mut tokens);
        n -= 1;
        while n >= 3 {
            // Never leave a tail of 1 or 2.
            let k = if n > 258 && n < 261 { 255 } else { n.min(258) };
            tokens.push(256 | (k as u32) << 16);
            counts[run_symbol(k).0] += 1;
            n -= k;
        }
    };
    if above > 0 { emit(0, above) }
    let mut i = 0;
    while i < data.len() {
        let v = data[i];
        let mut n = 1;
        if data.get(i + 1) == Some(&v) {
            let same = [v; 32];
            while data[i + n..].starts_with(&same) { n += 32 }
            n += data[i + n..].iter().take_while(|b| **b == v).count();
        }
        emit(v, n);
        i += n;
    }
    if below > 0 { emit(0, below) }
    counts[256] = 1;
    let len = lengths(&counts, 15);
    let code = codes(&len);
    let mut b = Bits { out, held: 0, n: 0 };
    b.put(1, 1);
    b.put(2, 2);
    // Lengths of both alphabets, written plainly with a code of their own.
    let mut all = len.clone();
    all.push(1);
    let mut own = [0u32; 19];
    for l in &all { own[*l as usize] += 1 }
    let own_len = lengths(&own, 7);
    let own_code = codes(&own_len);
    const ORDER: [usize; 19] = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];
    b.put(286 - 257, 5);
    b.put(0, 5);
    b.put(19 - 4, 4);
    for o in ORDER { b.put(own_len[o] as u32, 3) }
    for l in &all { b.put(own_code[*l as usize] as u32, own_len[*l as usize] as u32) }
    for t in tokens {
        let s = (t & 0xFFFF) as usize;
        if s < 256 {
            b.put(code[s] as u32, len[s] as u32);
        } else {
            let (s, extra, v) = run_symbol((t >> 16) as usize);
            b.put(code[s] as u32, len[s] as u32);
            b.put(v, extra);
            b.put(0, 1);
        }
    }
    b.put(code[256] as u32, len[256] as u32);
    b.end();
}
