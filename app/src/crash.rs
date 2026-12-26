//! When the program breaks it says so and leaves a note, instead of being gone without a word.

use crate::texts::{t, T};
use motter_core::{brand, user_data};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::path::PathBuf;

/// Stays on this computer. Nobody gets it unless the listener sends it.
fn path() -> PathBuf {
    user_data::data_dir().join("error.txt")
}

/// The version and the place in the code come first, because they matter most.
fn note(place: &str, what: &str) -> String {
    let what: String = what.chars().take(2000).collect();
    format!("{} {} {} {}\n{place}\n{what}\n", brand::NAME, brand::VERSION, std::env::consts::OS, std::env::consts::ARCH)
}

fn write(place: &str, what: &str) {
    let _ = user_data::write_whole(&path(), note(place, what).as_bytes());
}

/// Runs the window. What breaks in it is written down and told.
pub fn guard(window: impl FnOnce() -> Result<(), String>) {
    let before = std::panic::take_hook();
    std::panic::set_hook(Box::new(move |p| {
        let place = p.location().map_or(String::new(), |l| format!("{}:{}:{}", l.file(), l.line(), l.column()));
        let thread = std::thread::current().name().unwrap_or("?").to_owned();
        write(&format!("{place} ({thread})"), p.payload_as_str().unwrap_or_default());
        before(p);
    }));
    match catch_unwind(AssertUnwindSafe(window)) {
        Ok(Ok(())) => return,
        Ok(Err(e)) => write("window", &e),
        Err(_) => {}
    }
    rfd::MessageDialog::new()
        .set_level(rfd::MessageLevel::Error)
        .set_title(brand::NAME)
        .set_description(format!("{}\n\n{}", t(T::Broken), path().display()))
        .show();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_note_says_where_and_is_short() {
        let n = note("app/src/x.rs:1:2 (main)", &"ї".repeat(5000));
        let lines: Vec<&str> = n.lines().collect();
        assert!(lines[0].contains(brand::VERSION));
        assert_eq!((lines[1], lines[2].chars().count()), ("app/src/x.rs:1:2 (main)", 2000));
    }
}
