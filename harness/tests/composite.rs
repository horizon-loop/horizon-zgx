//! The toast stack costs nothing once it is empty: a toast shown, timed out
//! on the test's clock and faded, then no frame wanted and no script run.
//!
//! ```sh
//! cargo test --manifest-path harness/Cargo.toml --test composite
//! ```

use horizon_zgx_harness::repo;
use zgx_script::{ScriptHost, testing::TestApp};

fn fixture() -> TestApp {
    let script = repo().join("tests").join("fixtures").join("composite.luau");
    TestApp::new(|runtime| ScriptHost::new(runtime, &script).package("horizon", repo().join("horizon")))
}

/// Frames until nothing more is asked for (at most `limit`).
fn settle_frames(app: &TestApp, limit: usize) {
    for _ in 0..limit {
        if !app.clock.wants_frame() {
            return;
        }
        app.frame();
    }
}

#[test]
fn an_empty_toast_stack_is_idle() {
    let mut app = fixture();
    app.frames(10);
    assert_eq!(app.error(), None);
    settle_frames(&app, 120);
    assert!(!app.clock.wants_frame(), "the fixture at rest asks for frames");

    app.click("#show-fast >> role:button");
    assert!(app.find("\"Saved\"").is_some(), "the toast shows");
    // Its second (`duration = 1000`), its fade (horizon.duration.1), and
    // some to spare: 90 frames.
    app.frames(90);
    assert!(app.find("\"Saved\"").is_none(), "the toast is gone after its time");

    settle_frames(&app, 120);
    assert!(!app.clock.wants_frame(), "an empty stack asks for frames");
    let calls = app.calls();
    app.frames(30);
    assert_eq!(app.calls(), calls, "an empty stack runs script while idle");
    assert!(!app.clock.wants_frame());
}
