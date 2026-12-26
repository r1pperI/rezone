//! Films of songs are shown on Windows only so far.

use motter_ui::Image;

/// For tests that must not run beside each other.
#[cfg(test)]
pub static ALONE: std::sync::Mutex<()> = std::sync::Mutex::new(());

pub struct Video;

impl Video {
    pub fn start(_: Vec<u8>, _: impl Fn() + Send + 'static) -> Option<Self> {
        None
    }

    pub fn frame(&self) -> Option<Image> {
        None
    }

    pub fn look(&self, _: bool) {}
}