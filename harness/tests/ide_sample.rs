//! The IDE sample (`samples/ide`) at rest. Its scripted agent keeps one
//! timer while it works and none once it is done: after Apollo has answered
//! a prompt (the surface streamed, its live updates over) and answered the
//! surface's action, no frame is wanted and no script runs, as the rules
//! ask of every gallery story.
//!
//! ```sh
//! cargo test --manifest-path harness/Cargo.toml --test ide_sample
//! ```

use horizon_zgx_harness::repo;
use zgx_script::{ScriptHost, testing::TestApp};

fn mount() -> TestApp {
    let script = repo().join("samples/ide/app.luau");
    let app = TestApp::new(move |runtime| {
        ScriptHost::new(runtime, &script).package("horizon", repo().join("horizon"))
    });
    // zgx.json's window.
    app.ui.scene.borrow_mut().resize(1440., 900.);
    app.frames(2);
    app
}

/// Frames until nothing more is asked for (at most `limit`).
fn settle(app: &TestApp, limit: usize) {
    for _ in 0..limit {
        if !app.clock.wants_frame() {
            return;
        }
        app.frame();
    }
}

/// Idle: no frame wanted, no script run over 30 frames.
fn assert_idle(app: &TestApp, when: &str) {
    settle(app, 600);
    assert!(!app.clock.wants_frame(), "{when}: the IDE still asks for frames once settled");
    let calls = app.calls();
    app.frames(30);
    assert_eq!(app.calls(), calls, "{when}: the IDE runs script while idle");
    assert!(!app.clock.wants_frame(), "{when}: the IDE asks for frames while idle");
}

#[test]
fn the_ide_is_idle_once_apollo_has_answered() {
    let mut app = mount();
    assert_eq!(app.error(), None);
    assert_idle(&app, "mounted");

    // A prompt: Apollo thinks, answers, streams the surface, keeps it live
    // for seven ticks (about ten seconds of frames at 60 a second).
    app.click("\"Ship the checkout fix to production.\"");
    app.frames(60 * 14);
    assert!(app.find("role:button \"Allow once\"").is_some(), "the surface streamed:\n{}", app.tree());
    assert_idle(&app, "after the answer");

    // The surface's action: Apollo answers it, then rests again.
    app.click("role:button \"Allow once\"");
    app.frames(60 * 6);
    assert!(
        app.texts().iter().any(|t| t.contains("Rolling out")),
        "Apollo answered the action:\n{}",
        app.tree()
    );
    assert_idle(&app, "after answering the action");
    assert_eq!(app.error(), None);
}
