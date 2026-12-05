//! The glass prototype as zgx draws it: in the IDE sample (glass on), the
//! run configurations' menu is a panel zgx shows in a popup window, its
//! fill translucent (what puts AppKit's material behind it on macOS,
//! `popup_window.rs` `Material::of`) and its backdrop blurred; turned off,
//! opaque and unblurred.
//!
//! ```sh
//! cargo test --manifest-path harness/Cargo.toml --test glass
//! ```

use horizon_zgx_harness::repo;
use zgx::scene::NodeKind;
use zgx_script::{ScriptHost, Value, testing::TestApp};

/// The open menu's panel (zgx's popover node): its fill's alpha and its
/// backdrop blur.
fn menu_panel(app: &mut TestApp) -> (u8, f32) {
    let node = app.target("role:dialog \"Menu\"").expect("the menu's panel");
    let scene = app.ui.scene.borrow();
    let (NodeKind::Quad(quad) | NodeKind::Panel { quad, .. }) = scene.kind(node) else {
        panic!("the menu's panel paints no box");
    };
    (quad.fill.3, scene.effects(node).blur_radius)
}

#[test]
fn the_ides_menu_is_glass_and_solid_when_off() {
    let script = repo().join("samples/ide/app.luau");
    let mut app = TestApp::new(move |runtime| ScriptHost::new(runtime, &script).package("horizon", repo().join("horizon")));
    app.ui.scene.borrow_mut().resize(1440., 900.);
    app.frames(2);
    assert_eq!(app.error(), None);

    app.click("role:button \"InvoiceServiceTest, configuration\"");
    app.frames(5);
    let (alpha, blur) = menu_panel(&mut app);
    // horizon.glass.tray: 50% dark, 60% light.
    assert!(alpha == 128 || alpha == 153, "glass on: the menu's fill alpha is {alpha}");
    assert_eq!(blur, 6., "glass on: the menu blurs what is behind it (horizon.blur.panel)");

    // Tuned at run time (HzTheme.glass_alpha, the IDE's glass controls): the
    // open menu follows, and `false` goes back to the generated values.
    app.host.set_state("horizon.glass.alpha_popup", Value::Num(0.3)).expect("the popups' alpha");
    app.host.set_state("horizon.glass.blur", Value::Num(8.)).expect("the blur");
    app.frames(2);
    assert_eq!(menu_panel(&mut app), (77, 8.), "tuned: the menu's fill alpha and blur");
    app.host.set_state("horizon.glass.alpha_popup", Value::Bool(false)).expect("the popups' alpha");
    app.host.set_state("horizon.glass.blur", Value::Bool(false)).expect("the blur");
    app.frames(2);
    assert_eq!(menu_panel(&mut app), (alpha, blur), "untuned: the generated alpha and blur again");

    app.host.set_state("horizon.glass", Value::Bool(false)).expect("the glass switch");
    app.frames(2);
    assert_eq!(menu_panel(&mut app), (255, 0.), "glass off: the menu is opaque and unblurred");
}
