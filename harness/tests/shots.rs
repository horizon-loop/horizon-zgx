//! Every gallery story in both themes, written as PNGs for tools/compare.py.
//!
//! ```sh
//! cargo test --manifest-path harness/Cargo.toml --test shots
//! ```
//!
//! `HZ_SHOTS_OUT`: where the pictures go (default `<repo>/shots/zgx`).
//! `HZ_SHOTS_FILTER`: only the stories whose ids hold this text, a
//! comma-separated list of them (`depth,button`).
//! `HZ_SHOTS_SCALE`: pixels a point (default 2, as the references).
//! `HZ_SHOTS_GLASS`: set, the stories with the glass prototype on
//! (`horizon.glass`); give them an `HZ_SHOTS_OUT` of their own.
//! `HZ_SHOTS_SIZE`: `small` or `large`, the stories at that UI size
//! (`HzTheme.scale`); give them an `HZ_SHOTS_OUT` of their own.

use std::path::PathBuf;

use horizon_zgx_harness::{Shot, repo, stories, take};

#[test]
fn shots() {
    let out = std::env::var_os("HZ_SHOTS_OUT").map(PathBuf::from).unwrap_or_else(|| repo().join("shots").join("zgx"));
    let scale: f32 = std::env::var("HZ_SHOTS_SCALE").ok().and_then(|s| s.parse().ok()).unwrap_or(2.);
    let filter: Vec<String> = std::env::var("HZ_SHOTS_FILTER")
        .unwrap_or_default()
        .split(',')
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .collect();
    let ids = stories().expect("the gallery lists its stories");
    assert!(!ids.is_empty(), "the gallery has no stories");
    let chosen: Vec<&String> = ids.iter().filter(|id| filter.is_empty() || filter.iter().any(|f| id.contains(f.as_str()))).collect();
    assert!(!chosen.is_empty(), "no story matches HZ_SHOTS_FILTER={filter:?} (stories: {ids:?})");
    let mut failed = Vec::new();
    for id in chosen {
        for theme in ["dark", "light"] {
            match take(&Shot { story: id, theme, scale }, &out) {
                Ok(path) => println!("shots: {}", path.display()),
                Err(error) => {
                    println!("shots: FAILED {error}");
                    failed.push(error);
                }
            }
        }
    }
    assert!(failed.is_empty(), "{failed:#?}");
}
