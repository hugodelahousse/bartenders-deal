//! Trial for #218: a drink's display list to PNG, with no SVG between them.
pub mod fill;
pub mod noise;
pub mod png;
pub mod scene;

#[cfg(target_arch = "wasm32")]
mod abi {
    use super::*;
    use std::cell::RefCell;

    struct State {
        canvas: scene::Canvas,
        words: Vec<u32>,
        drawing: Option<scene::Drawing>,
        png: Vec<u8>,
        error: &'static str,
    }
    thread_local!(static STATE: RefCell<State> = RefCell::new(State {
        canvas: scene::Canvas::new(), words: vec![], drawing: None, png: vec![], error: "",
    }));

    /// Room for `n` words of display list.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_alloc(n: usize) -> *mut u32 {
        STATE.with_borrow_mut(|s| {
            s.words.resize(n, 0);
            s.words.as_mut_ptr()
        })
    }
    /// `options`: 1 no grain, 2 the grain worked out as SVG does.
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_draw(width: u32, options: u32) -> *const u8 {
        STATE.with_borrow_mut(|s| {
            if let Some(d) = s.drawing.take() {
                s.canvas.recycle(d);
            }
            s.canvas.grain = options & 1 == 0;
            s.canvas.exact = options & 2 != 0;
            match s.canvas.draw(&s.words, width) {
                Ok(d) => {
                    s.drawing = Some(d);
                    s.drawing.as_ref().unwrap().data().as_ptr()
                }
                Err(e) => {
                    s.error = e;
                    std::ptr::null()
                }
            }
        })
    }
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_height() -> usize {
        STATE.with_borrow(|s| s.drawing.as_ref().map_or(0, |d| d.height))
    }
    #[unsafe(no_mangle)]
    pub extern "C" fn raster_png() -> *const u8 {
        STATE.with_borrow_mut(|s| {
            s.png = s.drawing.as_ref().map_or(vec![], |d| png::encode(d.data(), d.width, d.height, d.bounds(), d.ground()));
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
