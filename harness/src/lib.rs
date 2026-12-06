//! The gallery drawn offscreen: each story mounted headless with zgx's
//! `TestApp` and drawn by zgx's own GPU renderer into a texture, read back
//! and written as a PNG. No window opens, so nothing needs Screen Recording.
//!
//! The gallery (`gallery/gallery.luau`) shows one story alone when the
//! shared state `horizon.gallery.story` names it, in the theme
//! `horizon.gallery.theme` names (`dark` or `light`), in a node with the
//! id `story`. The harness sets both before mounting and crops to that node.

use std::path::{Path, PathBuf};
use std::sync::Arc;

use zgx_gpu::{GpuRenderer, text::FontData};
use zgx_script::{ScriptHost, Value, testing::TestApp};

/// The repository's root (the harness sits in `harness/`).
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).parent().expect("harness/ has a parent").to_path_buf()
}

/// The gallery's entry script.
pub fn gallery() -> PathBuf {
    repo().join("gallery").join("gallery.luau")
}

/// The fonts a host gives the library: Inter and JetBrains Mono (Horizon's
/// desktop families, `horizon.font.*` by default) and Geist and Geist Mono
/// (`HzTheme.setup { fonts = "geist" }`, Zeron's). All OFL; see NOTICE.
/// The library never loads fonts itself.
pub fn fonts() -> Vec<FontData> {
    [
        &include_bytes!("../fonts/Inter-Regular.ttf")[..],
        include_bytes!("../fonts/Inter-Medium.ttf"),
        include_bytes!("../fonts/Inter-SemiBold.ttf"),
        include_bytes!("../fonts/Inter-Bold.ttf"),
        include_bytes!("../fonts/JetBrainsMono-Regular.ttf"),
        include_bytes!("../fonts/JetBrainsMono-Medium.ttf"),
        include_bytes!("../fonts/Geist-Regular.ttf"),
        include_bytes!("../fonts/Geist-Medium.ttf"),
        include_bytes!("../fonts/Geist-SemiBold.ttf"),
        include_bytes!("../fonts/Geist-Bold.ttf"),
        include_bytes!("../fonts/GeistMono-Regular.ttf"),
        include_bytes!("../fonts/GeistMono-Medium.ttf"),
    ]
    .into_iter()
    .map(|bytes| FontData::new(Arc::<[u8]>::from(bytes)).expect("a bundled font parses"))
    .collect()
}

/// A host for `script`, as Apollo gives one: the library as the `horizon`
/// package (so `@horizon/…` resolves outside the script's directory).
fn host(runtime: &zgx::reactive::Runtime, script: &Path) -> ScriptHost {
    // Agent: Review. Reduced motion, as the web references are shot: nothing loops (flowing edges, spinners).
    zgx::theme::Themes::of(runtime).override_reduced_motion(Some(true));
    ScriptHost::new(runtime, script).package("horizon", repo().join("horizon"))
}

/// The gallery's story ids, in order, as it publishes them in
/// `horizon.gallery.stories`.
pub fn stories() -> Result<Vec<String>, String> {
    let script = gallery();
    let app = TestApp::try_new(|runtime| {
        let host = host(runtime, &script);
        host.shared("horizon.gallery.story", Value::Str("".into()));
        host
    })?;
    app.frames(1);
    if let Some(error) = app.error() {
        return Err(format!("gallery: {error}"));
    }
    let list = app.host.shared("horizon.gallery.stories", Value::Nil).signal().get();
    match list {
        Value::List(items) => Ok(items
            .iter()
            .filter_map(|v| match v {
                Value::Str(s) => Some(s.to_string()),
                _ => None,
            })
            .collect()),
        other => Err(format!("horizon.gallery.stories is not a list: {}", other.to_json())),
    }
}

/// One picture: `story` in `theme`, `scale` pixels a point.
pub struct Shot<'a> {
    pub story: &'a str,
    pub theme: &'a str,
    pub scale: f32,
}

/// The window the story is mounted in: room enough for any story (the
/// tallest, `a2ui-review-finding`, is 1030), which the picture is then
/// cropped to.
const VIEW: (f32, f32) = (1200., 1200.);

/// The locale A2UI's DateTimeInput formats in (the shared `horizon.a2ui.locale`), as tools/render-references.mjs
/// pins Chromium.
const LOCALE: &str = "de-DE";

/// Text drawn as the web references draw it: Horizon's root sets
/// `-webkit-font-smoothing: antialiased`, so Chromium on macOS doesn't
/// thicken glyph strokes. zgx's Core Text glyphs follow macOS's font
/// smoothing (`AppleFontSmoothing`, thickened unless it is 0) and take no
/// per-text setting, so the harness registers `AppleFontSmoothing = 0` as a
/// default for its own process (NSUserDefaults' registration domain: never
/// written to disk, and a value the user set still wins). Elsewhere zgx
/// draws with swash, which never thickens.
#[cfg(target_os = "macos")]
fn antialiased_text() {
    use std::ffi::{c_char, c_void};
    type Id = *mut c_void;
    #[link(name = "CoreFoundation", kind = "framework")]
    unsafe extern "C" {
        static kCFTypeDictionaryKeyCallBacks: u8;
        static kCFTypeDictionaryValueCallBacks: u8;
        fn CFStringCreateWithBytes(alloc: Id, bytes: *const u8, len: isize, encoding: u32, bom: bool) -> Id;
        fn CFNumberCreate(alloc: Id, kind: isize, value: *const c_void) -> Id;
        fn CFDictionaryCreate(alloc: Id, keys: *const Id, values: *const Id, n: isize, kcb: *const u8, vcb: *const u8) -> Id;
        fn CFRelease(object: Id);
    }
    #[link(name = "Foundation", kind = "framework")]
    unsafe extern "C" {}
    #[link(name = "objc")]
    unsafe extern "C" {
        fn objc_getClass(name: *const c_char) -> Id;
        fn sel_registerName(name: *const c_char) -> Id;
        fn objc_msgSend();
    }
    static ONCE: std::sync::Once = std::sync::Once::new();
    ONCE.call_once(|| {
        const UTF8: u32 = 0x0800_0100;
        const SINT32: isize = 3;
        let key = b"AppleFontSmoothing";
        let off: i32 = 0;
        // SAFETY: CoreFoundation objects made, handed to NSUserDefaults (which
        // copies them) and released here; each message send takes and returns
        // object pointers, called through `objc_msgSend` cast to that shape.
        unsafe {
            let k = CFStringCreateWithBytes(std::ptr::null_mut(), key.as_ptr(), key.len() as isize, UTF8, false);
            let v = CFNumberCreate(std::ptr::null_mut(), SINT32, (&raw const off).cast());
            let dict = CFDictionaryCreate(
                std::ptr::null_mut(),
                &k,
                &v,
                1,
                &kCFTypeDictionaryKeyCallBacks,
                &kCFTypeDictionaryValueCallBacks,
            );
            let send0: unsafe extern "C" fn(Id, Id) -> Id = std::mem::transmute(objc_msgSend as unsafe extern "C" fn());
            let send1: unsafe extern "C" fn(Id, Id, Id) -> Id = std::mem::transmute(objc_msgSend as unsafe extern "C" fn());
            let defaults = send0(objc_getClass(c"NSUserDefaults".as_ptr()), sel_registerName(c"standardUserDefaults".as_ptr()));
            send1(defaults, sel_registerName(c"registerDefaults:".as_ptr()), dict);
            CFRelease(dict);
            CFRelease(v);
            CFRelease(k);
        }
    });
}

#[cfg(not(target_os = "macos"))]
fn antialiased_text() {}

/// Draws `shot` and writes `<out>/<story>-<theme>.png`.
pub fn take(shot: &Shot, out: &Path) -> Result<PathBuf, String> {
    antialiased_text();
    let name = format!("{}-{}", shot.story, shot.theme);
    let script = gallery();
    let app = TestApp::try_new(|runtime| {
        let host = host(runtime, &script);
        host.shared("horizon.gallery.story", Value::Str(shot.story.into()));
        // The web references' locale (tools/render-references.mjs `LOCALE`).
        host.shared("horizon.a2ui.locale", Value::Str(LOCALE.into()));
        host.shared("horizon.gallery.theme", Value::Str(shot.theme.into()));
        // The glass prototype (`HZ_SHOTS_GLASS`, shots.rs): its switch on.
        if std::env::var_os("HZ_SHOTS_GLASS").is_some() {
            host.shared("horizon.glass", Value::Bool(true));
        }
        // The UI size (`HZ_SHOTS_SIZE`, shots.rs): `small`, `regular` or `large`.
        if let Ok(size) = std::env::var("HZ_SHOTS_SIZE") {
            host.shared("horizon.gallery.scale", Value::Str(size.as_str().into()));
        }
        host.shared("zgx.window.size", zgx_script::window_size_value(VIEW.0, VIEW.1));
        host
    })
    .map_err(|e| format!("{name}: {e}"))?;
    let (w, h) = VIEW;
    let scale = shot.scale;
    app.ui.scene.borrow_mut().resize(w, h);
    let (pw, ph) = ((w * scale).round() as u32, (h * scale).round() as u32);
    let mut gpu = GpuRenderer::new(pw, ph).map_err(|e| format!("GPU: {e:?}"))?;
    gpu.set_scale_factor(scale);
    for font in fonts() {
        font.install(&mut gpu.text_system().borrow_mut());
    }
    gpu.install_text(&mut app.ui.scene.borrow_mut());
    app.ui.refresh_text_geometry();
    // Long enough for anything that settles (nothing should animate).
    app.frames(10);
    app.settle();
    app.frames(10);
    if let Some(error) = app.error() {
        return Err(format!("{name}: script error: {error}"));
    }
    app.ui.prepare_frame();
    let _ = app.ui.scene.borrow_mut().flush();
    // Everything, not only what changed: the texture starts empty.
    let all = [zgx::scene::Rect { x: 0., y: 0., width: w, height: h }];
    gpu.render(&app.ui.scene.borrow(), &all).map_err(|e| format!("render: {e:?}"))?;
    let mut rgba = gpu.readback().map_err(|e| format!("readback: {e:?}"))?;
    // Opaque: what's transparent laid on black (the story paints its own
    // background, so nothing should be).
    for px in rgba.chunks_exact_mut(4) {
        px[3] = 255;
    }
    let mut app = app;
    let node = app.target("#story").map_err(|e| format!("{name}: #story: {e}"))?;
    let b = app.ui.scene.borrow().bounds(node);
    let x0 = ((b.x * scale).max(0.)).round() as u32;
    let y0 = ((b.y * scale).max(0.)).round() as u32;
    let cw = ((b.width * scale).round() as u32).min(pw - x0);
    let ch = ((b.height * scale).round() as u32).min(ph - y0);
    if cw == 0 || ch == 0 {
        return Err(format!("{name}: #story has no size"));
    }
    let mut cropped = Vec::with_capacity((cw * ch * 4) as usize);
    for row in y0..y0 + ch {
        let start = ((row * pw + x0) * 4) as usize;
        cropped.extend_from_slice(&rgba[start..start + (cw * 4) as usize]);
    }
    std::fs::create_dir_all(out).map_err(|e| e.to_string())?;
    let path = out.join(format!("{name}.png"));
    let file = std::fs::File::create(&path).map_err(|e| e.to_string())?;
    let mut encoder = png::Encoder::new(std::io::BufWriter::new(file), cw, ch);
    encoder.set_color(png::ColorType::Rgba);
    encoder.set_depth(png::BitDepth::Eight);
    let mut writer = encoder.write_header().map_err(|e| e.to_string())?;
    writer.write_image_data(&cropped).map_err(|e| e.to_string())?;
    Ok(path)
}
