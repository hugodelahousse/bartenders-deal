//! Drinks and lettering to PNG, for the website's pictures. `../pictures.ts` lays them out.
pub mod fill;
pub mod noise;
pub mod png;
pub mod scene;
pub mod text;

/// The module's functions. Drawings and text come in through `raster_alloc`'s words; those that
/// can fail return 0 and leave the reason for `raster_error`.
#[cfg(target_arch = "wasm32")]
mod abi {
    use super::*;
    use std::cell::RefCell;

    struct State {
        canvas: scene::Canvas,
        words: Vec<u32>,
        extent: [f32; 4],
        png: Vec<u8>,
        error: &'static str,
    }
    thread_local!(static STATE: RefCell<State> = RefCell::new(State {
        canvas: scene::Canvas::new(), words: vec![], extent: [0.0; 4], png: vec![], error: "",
    }));

    fn done(r: Result<(), &'static str>, error: &mut &'static str) -> bool {
        *error = r.err().unwrap_or_default();
        r.is_ok()
    }

    /// Room for `n` words.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_alloc(n: usize) -> *mut u32 {
        STATE.with_borrow_mut(|s| {
            s.words.resize(n, 0);
            s.words.as_mut_ptr()
        })
    }
    /// A new page, clear or black.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_start(width: u32, height: u32, grain: f32, clear: bool) -> bool {
        STATE.with_borrow_mut(|s| done(s.canvas.start(width, height, grain, clear), &mut s.error))
    }
    /// Left, top, right and bottom of the drawing in the words, as four floats.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_measure() -> *const f32 {
        STATE.with_borrow_mut(|s| match s.canvas.measure(&s.words) {
            Ok(e) => {
                s.extent = e;
                s.extent.as_ptr()
            }
            Err(e) => {
                s.error = e;
                std::ptr::null()
            }
        })
    }
    /// Draws the words on the page.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_draw(scale: f32, x: f32, y: f32) -> bool {
        STATE.with_borrow_mut(|s| done(s.canvas.draw(&s.words, scene::Place { scale, x, y }), &mut s.error))
    }
    /// How wide the words are as text (code points), in ems. Negative when the face can't write it.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_text_width(face: usize) -> f32 {
        STATE.with_borrow(|s| text::FACES[face].width(&s.words).unwrap_or(-1.0))
    }
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_cap_height(face: usize) -> f32 {
        text::FACES[face].cap()
    }
    /// Writes them from `x` on the baseline `y`.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_text(face: usize, size: f32, x: f32, y: f32, rgb: u32) -> bool {
        let color = [(rgb >> 16) as u8, (rgb >> 8) as u8, rgb as u8];
        STATE.with_borrow_mut(|s| s.canvas.text(&text::FACES[face], &s.words, size, x, y, color))
    }
    /// The page as a PNG, `raster_length` bytes.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_png() -> *const u8 {
        STATE.with_borrow_mut(|s| {
            s.png = s.canvas.png();
            s.png.as_ptr()
        })
    }
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_length() -> usize {
        STATE.with_borrow(|s| s.png.len())
    }
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_error() -> *const u8 {
        STATE.with_borrow(|s| s.error.as_ptr())
    }
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_error_length() -> usize {
        STATE.with_borrow(|s| s.error.len())
    }
}
