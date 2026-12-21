//! Trial for #218: the renderer's SVG to PNG with resvg, as a WebAssembly module.
use resvg::{tiny_skia, usvg};

/// Draws `svg` at `width` pixels wide, on `ground` when it's given (0xRRGGBB).
pub fn pixels(svg: &str, width: u32, ground: Option<u32>) -> Option<tiny_skia::Pixmap> {
    let tree = usvg::Tree::from_str(svg, &usvg::Options::default(), &resolvers()).ok()?;
    let scale = width as f32 / tree.size().width();
    let mut map = tiny_skia::Pixmap::new(width, (tree.size().height() * scale).round() as u32)?;
    if let Some(c) = ground {
        map.fill(tiny_skia::Color::from_rgba8((c >> 16) as u8, (c >> 8) as u8, c as u8, 255));
    }
    resvg::render(&tree, tiny_skia::Transform::from_scale(scale, scale), &mut map.as_mut());
    Some(map)
}

pub fn encode(map: &tiny_skia::Pixmap, opaque: bool) -> Vec<u8> {
    let mut out = Vec::new();
    let mut enc = png::Encoder::new(&mut out, map.width(), map.height());
    enc.set_depth(png::BitDepth::Eight);
    enc.set_deflate_compression(png::DeflateCompression::Level(2));
    enc.set_filter(png::Filter::Sub);
    let data: Vec<u8> = if opaque {
        enc.set_color(png::ColorType::Rgb);
        map.data().chunks_exact(4).flat_map(|p| [p[0], p[1], p[2]]).collect()
    } else {
        enc.set_color(png::ColorType::Rgba);
        map.pixels().iter().flat_map(|p| {
            let c = p.demultiply();
            [c.red(), c.green(), c.blue(), c.alpha()]
        }).collect()
    };
    let mut w = enc.write_header().unwrap();
    w.write_image_data(&data).unwrap();
    w.finish().unwrap();
    out
}

#[cfg(feature = "text")]
fn resolvers() -> usvg::Resolvers<'static> {
    use std::sync::LazyLock;
    static FONTS: LazyLock<usvg::FontdbResolver> = LazyLock::new(|| {
        usvg::FontdbResolver::new(|| {
            let mut db = usvg::fontdb::Database::new();
            for f in [
                include_bytes!("../fonts/mono.ttf").as_slice(),
                include_bytes!("../fonts/serif.ttf").as_slice(),
                include_bytes!("../fonts/condensed.ttf").as_slice(),
            ] {
                db.load_font_data(f.to_vec());
            }
            db
        })
    });
    usvg::Resolvers { font: &*FONTS, ..Default::default() }
}

#[cfg(not(feature = "text"))]
fn resolvers() -> usvg::Resolvers<'static> {
    usvg::Resolvers::default()
}

#[cfg(target_arch = "wasm32")]
mod abi {
    use super::*;
    use std::cell::RefCell;

    #[derive(Default)]
    struct State {
        map: Option<tiny_skia::Pixmap>,
        png: Vec<u8>,
    }
    thread_local!(static STATE: RefCell<State> = RefCell::default());

    #[unsafe(no_mangle)]
    pub extern "C" fn raster_alloc(n: usize) -> *mut u8 {
        Box::leak(vec![0u8; n].into_boxed_slice()).as_mut_ptr()
    }
    /// Takes the SVG written at `p` (from `raster_alloc`) and draws it. `ground` below 0: transparent.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_draw(p: *mut u8, n: usize, width: u32, ground: i32) -> u32 {
        let bytes = unsafe { Box::from_raw(std::ptr::slice_from_raw_parts_mut(p, n)) };
        STATE.with_borrow_mut(|s| {
            s.map = std::str::from_utf8(&bytes).ok()
                .and_then(|t| pixels(t, width, u32::try_from(ground).ok()));
            s.map.is_some() as u32
        })
    }
    /// Reads the SVG without drawing it, for js/profile.mjs.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_parse(p: *mut u8, n: usize) -> u32 {
        let bytes = unsafe { Box::from_raw(std::ptr::slice_from_raw_parts_mut(p, n)) };
        let text = std::str::from_utf8(&bytes).unwrap_or_default();
        usvg::Tree::from_str(text, &usvg::Options::default(), &resolvers()).is_ok() as u32
    }
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_png(opaque: u32) -> *const u8 {
        STATE.with_borrow_mut(|s| {
            s.png = s.map.as_ref().map(|m| encode(m, opaque != 0)).unwrap_or_default();
            s.png.as_ptr()
        })
    }
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_length() -> usize {
        STATE.with_borrow(|s| s.png.len())
    }
}
