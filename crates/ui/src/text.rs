//! Fonts, and texts turned into places of glyphs. What was laid out once is kept while it is seen.

use cosmic_text::{Align as TextAlign, Attrs, Buffer, CacheKey, Ellipsize, EllipsizeHeightLimit, Family, FeatureTag, FontFeatures, FontSystem, Metrics, Shaping, Style, SwashCache, Weight, Wrap};
use std::collections::HashMap;
use std::hash::{DefaultHasher, Hash, Hasher};
use std::rc::Rc;

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Font {
    pub size: f32,
    pub weight: u16,
    pub slanted: bool,
    /// Height of a line, as a multiple of the size.
    pub leading: f32,
}

impl Font {
    const fn new(size: f32, weight: u16) -> Self {
        Self { size, weight, slanted: false, leading: 1.35 }
    }
    pub const fn regular(size: f32) -> Self {
        Self::new(size, 400)
    }
    pub const fn medium(size: f32) -> Self {
        Self::new(size, 600)
    }
    pub const fn bold(size: f32) -> Self {
        Self::new(size, 700)
    }
    /// For the name of the program and the banner.
    pub const fn title(size: f32) -> Self {
        Self { size, weight: 900, slanted: true, leading: 1.1 }
    }
    pub const fn leading(self, leading: f32) -> Self {
        Self { leading, ..self }
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub enum Align {
    #[default]
    Left,
    Center,
    Right,
}

pub(crate) struct Glyph {
    pub key: CacheKey,
    pub x: i32,
    pub y: i32,
    /// The piece of the text it belongs to.
    pub from: usize,
    pub line: usize,
}

/// Sizes are in pixels.
#[derive(Default)]
pub struct Layout {
    pub width: f32,
    pub height: f32,
    pub(crate) glyphs: Vec<Glyph>,
    /// For every place between letters: the byte and how far right it is. Only of the first line.
    pub(crate) carets: Vec<(usize, f32)>,
}

pub struct Texts {
    pub(crate) fonts: FontSystem,
    pub(crate) shapes: SwashCache,
    buffer: Buffer,
    cache: HashMap<u64, (Rc<Layout>, u64)>,
    frame: u64,
    /// Of the system, for the heavy slanted titles: our own font has no slanted letters.
    titles: String,
}

/// The font of the program, the same on every system. Its license is beside it.
const OWN: &[u8] = include_bytes!("../fonts/Onest.ttf");
const OWN_NAME: &str = "Onest";
/// It sits a little high in its line. So much lower, as a part of the size, it is in the middle
/// beside an icon.
const LOWER: f32 = 0.045;

/// The files of Windows that hold what our own font lacks. Reading all fonts would take longer
/// and more memory.
#[cfg(windows)]
const FILES: [&str; 25] = [
    "segoeui.ttf", "seguisb.ttf", "segoeuib.ttf", "seguibl.ttf", "seguibli.ttf", "segoeuii.ttf", "seguiemj.ttf", "seguisym.ttf", "msyh.ttc", "msyhbd.ttc", "msjh.ttc",
    "msjhbd.ttc", "YuGothM.ttc", "YuGothB.ttc", "malgun.ttf", "malgunbd.ttf", "LeelawUI.ttf", "LeelaUIb.ttf", "Nirmala.ttf", "NirmalaB.ttf", "Nirmala.ttc", "ebrima.ttf", "gadugi.ttf", "mmrtext.ttf",
    "simsun.ttc",
];

/// Also the name of the font for the titles.
fn fonts() -> (FontSystem, String) {
    #[cfg(windows)]
    {
        let folder = std::path::Path::new(&std::env::var_os("WINDIR").unwrap_or_else(|| "C:\\Windows".into())).join("Fonts");
        let mut db = cosmic_text::fontdb::Database::new();
        for file in FILES {
            let _ = db.load_font_file(folder.join(file));
        }
        if db.faces().any(|f| f.families.iter().any(|n| n.0 == "Segoe UI")) {
            db.load_font_data(OWN.to_vec());
            db.set_sans_serif_family(OWN_NAME);
            return (FontSystem::new_with_locale_and_db("en-US".into(), db), "Segoe UI".into());
        }
    }
    let mut system = FontSystem::new();
    let known = ["SF Pro Text", "SF Pro", ".SF NS", "System Font", "Helvetica Neue"];
    let family = known.iter().find(|k| system.db().faces().any(|f| f.families.iter().any(|n| n.0 == **k)));
    let family = family.map_or_else(|| system.db().family_name(&Family::SansSerif).to_owned(), |k| (*k).to_owned());
    system.db_mut().load_font_data(OWN.to_vec());
    (system, family)
}

impl Default for Texts {
    fn default() -> Self {
        let (mut fonts, titles) = fonts();
        let buffer = Buffer::new(&mut fonts, Metrics::new(14., 19.));
        Self { fonts, shapes: SwashCache::new(), buffer, cache: HashMap::new(), frame: 0, titles }
    }
}

impl Texts {
    /// `size` of the font and `width` in pixels. With `lines` 0 there is no limit.
    pub fn layout(&mut self, text: &str, font: Font, width: Option<f32>, lines: usize, align: Align) -> Rc<Layout> {
        let mut hasher = DefaultHasher::new();
        (text, font.size.to_bits(), font.weight, font.slanted, font.leading.to_bits(), width.map(f32::to_bits), lines, align).hash(&mut hasher);
        let key = hasher.finish();
        if let Some((layout, seen)) = self.cache.get_mut(&key) {
            *seen = self.frame;
            return layout.clone();
        }
        let layout = Rc::new(self.shape(text, font, width, lines, align));
        self.cache.insert(key, (layout.clone(), self.frame));
        layout
    }

    fn shape(&mut self, text: &str, font: Font, width: Option<f32>, lines: usize, align: Align) -> Layout {
        let line = (font.size * font.leading).round().max(1.);
        let buffer = &mut self.buffer;
        buffer.set_metrics(Metrics::new(font.size.max(1.), line));
        buffer.set_size(width.map(|w| w.max(1.)), None);
        buffer.set_wrap(if lines == 1 { Wrap::None } else { Wrap::WordOrGlyph });
        buffer.set_ellipsize(match (width, lines) {
            (Some(_), 1..) => Ellipsize::End(EllipsizeHeightLimit::Lines(lines)),
            _ => Ellipsize::None,
        });
        let style = if font.slanted { Style::Italic } else { Style::Normal };
        let family = if font.slanted { &self.titles } else { OWN_NAME };
        let mut attrs = Attrs::new().family(Family::Name(family)).weight(Weight(font.weight)).style(style);
        // Times and percents: all digits are equally wide, so that they don't tremble while they run.
        if text.contains([':', '%']) && !text.contains(char::is_alphabetic) {
            let mut features = FontFeatures::new();
            features.enable(FeatureTag::new(b"tnum"));
            attrs = attrs.font_features(features);
        }
        let lower = if font.slanted { 0. } else { font.size * LOWER };
        let align = match align {
            Align::Left => Some(TextAlign::Left),
            Align::Center => Some(TextAlign::Center),
            Align::Right => Some(TextAlign::Right),
        };
        // One line stays one line, whatever is in the text.
        let flat;
        let text = if lines == 1 && text.contains(['\n', '\r', '\t']) {
            flat = text.replace(['\n', '\r', '\t'], " ");
            &flat
        } else {
            text
        };
        buffer.set_text(text, &attrs, Shaping::Advanced, align.filter(|_| width.is_some()));
        buffer.shape_until_scroll(&mut self.fonts, false);
        let mut out = Layout::default();
        let limit = if lines == 0 { usize::MAX } else { lines };
        for (i, run) in buffer.layout_runs().enumerate().take(limit) {
            out.width = out.width.max(run.line_w);
            out.height = out.height.max(run.line_top + run.line_height);
            // A line that was wrapped may begin with the space it was wrapped at.
            let space = run.glyphs.first().filter(|g| i > 0 && align == Some(TextAlign::Left) && run.text.get(g.start..g.end) == Some(" ")).map_or(0., |g| g.w);
            for g in run.glyphs {
                let p = g.physical((-space, (run.line_y + lower).round()), 1.);
                out.glyphs.push(Glyph { key: p.cache_key, x: p.x, y: p.y, from: g.start, line: i });
                if i == 0 {
                    out.carets.push((if run.rtl { g.end } else { g.start }, g.x));
                }
            }
            if i == 0 {
                let end = run.glyphs.last().map_or(0., |g| g.x + g.w);
                out.carets.push((if run.rtl { 0 } else { text.len() }, end));
            }
        }
        out.height = out.height.max(line);
        out.width = out.width.ceil();
        out
    }

    /// Forgets what was not seen for a while.
    pub(crate) fn end_frame(&mut self) {
        self.frame += 1;
        if self.cache.len() > 1500 {
            let frame = self.frame;
            self.cache.retain(|_, (_, seen)| frame - *seen < 60);
        }
    }

    pub(crate) fn forget(&mut self) {
        self.cache.clear();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn our_own_font_has_the_letters_of_all_our_languages() {
        let mut t = Texts::default();
        let own = t.fonts.db().faces().find(|f| f.families.iter().any(|n| n.0 == OWN_NAME)).expect("the font is inside").id;
        for text in ["Їжак ґанок єдність щодня", "Съешь ещё этих булок", "Zażółć gęślą jaźń", "Größe Übung", "¿Mañana, corazón?", "0123456789:.,%-–—…·«»„“”’"] {
            for font in [Font::regular(14.), Font::medium(14.), Font::bold(20.)] {
                let l = t.layout(text, font, None, 1, Align::Left);
                assert!(l.glyphs.iter().all(|g| g.key.font_id == own && g.key.glyph_id != 0), "{text}");
            }
        }
        // What it lacks comes from the system.
        let l = t.layout("夜 ♥", Font::regular(14.), None, 1, Align::Left);
        assert!(l.glyphs.iter().any(|g| g.key.font_id != own));
        // The digits of a time that runs.
        let mut width = |text| t.layout(text, Font::regular(12.), None, 1, Align::Left).carets.last().unwrap().1;
        assert_eq!(width("1:11"), width("2:08"));
    }

    #[test]
    fn long_texts_end_in_time() {
        let mut t = Texts::default();
        let f = Font::regular(14.);
        let long = "Пока не рассвело and a very long title of a song that never ends";
        let free = t.layout(long, f, None, 1, Align::Left);
        let cut = t.layout(long, f, Some(120.), 1, Align::Left);
        assert!(free.width > 300. && cut.width <= 121., "{} {}", free.width, cut.width);
        assert!(cut.glyphs.len() < free.glyphs.len());
        let two = t.layout(long, f, Some(120.), 2, Align::Left);
        assert!(two.height > cut.height * 1.9 && two.height < cut.height * 2.1, "{}", two.height);
        assert!(t.layout(long, f, Some(120.), 0, Align::Left).height > two.height);
        assert_eq!(t.layout("a\nb", f, None, 1, Align::Left).height, cut.height);
        assert_eq!(free.carets.first().unwrap().0, 0);
        assert_eq!(free.carets.last().unwrap().0, long.len());
        assert!(t.layout("", f, None, 1, Align::Left).height > 10.);
        assert!(t.layout("Bold", Font::bold(14.), None, 1, Align::Left).width > t.layout("Bold", f, None, 1, Align::Left).width);
    }
}
