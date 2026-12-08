//! The library's rules (CONTRACT.md, Rules), checked on the whole gallery:
//! every story, each in Horizon's dark and light themes side by side.
//!
//! - The design lint finds nothing: the gallery runs with
//!   `ui.theme.strict("error")`, so a hard-coded colour, spacing, radius,
//!   type or shadow fails it; no warning of any kind is left either.
//! - Idle costs nothing: once settled no frame is wanted and no script runs
//!   over 30 frames.
//! - A host reload moves no node, asks for nothing (no fetch) and leaves it
//!   idle (Zeron's `apps/zgx/tests/reload.rs`).
//! - No colour or size is typed into `horizon/`: a number other than 0 and
//!   1 needs an `hz-literal` comment saying why (CONTRACT.md, Rules 3).
//!
//! ```sh
//! cargo test --manifest-path harness/Cargo.toml --test rules
//! ```

use std::{cell::RefCell, path::Path, rc::Rc};

use horizon_zgx_harness::{gallery, repo};
use zgx_script::{
    Response, ScriptHost,
    driver::{TreeOptions, tree_lines, tree_lines_text},
    testing::TestApp,
};

/// The gallery as the host mounts it, every story showing, with the URLs
/// scripts fetch noted in `fetched` (none should be).
fn mount(fetched: &Rc<RefCell<Vec<String>>>) -> TestApp {
    let script = gallery();
    let fetched = fetched.clone();
    let app = TestApp::new(move |runtime| {
        // Agent: Review. Reduced motion, as the shots and the web references (harness/src/lib.rs `host`).
        zgx::theme::Themes::of(runtime).override_reduced_motion(Some(true));
        let host = ScriptHost::new(runtime, &script).package("horizon", repo().join("horizon"));
        host.fetcher(move |request| {
            fetched.borrow_mut().push(request.url);
            async { Ok(Response::default()) }
        });
        host
    });
    app.ui.scene.borrow_mut().resize(1200., 900.);
    app.frames(1);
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
    assert!(!app.clock.wants_frame(), "{when}: the gallery still asks for frames once settled");
    let calls = app.calls();
    app.frames(30);
    assert_eq!(app.calls(), calls, "{when}: the gallery runs script while idle");
    assert!(!app.clock.wants_frame(), "{when}: the gallery asks for frames while idle");
}

/// Every node's place and size, a line each with its depth, in tree order
/// (its number left out: a reload builds new nodes).
fn boxes(app: &TestApp) -> Vec<(usize, String)> {
    let options = TreeOptions { budget: 1_000_000, all: true, ..Default::default() };
    let (lines, hidden) = tree_lines(&app.ui, &app.handle, None, &options);
    assert_eq!(hidden, 0, "the tree was cut short");
    tree_lines_text(&lines, hidden)
        .lines()
        .map(|line| {
            let depth = line.len() - line.trim_start().len();
            let line = line.trim_start();
            let text = match line.find(' ') {
                Some(at) if line.starts_with('@') => line[at + 1..].to_owned(),
                _ => line.to_owned(),
            };
            (depth, text)
        })
        .collect()
}

/// Line `i` with the lines holding it, for saying which node.
fn place(lines: &[(usize, String)], i: usize) -> String {
    let mut out = vec![lines[i].1.clone()];
    let mut depth = lines[i].0;
    for (d, text) in lines[..i].iter().rev() {
        if *d < depth {
            out.push(text.clone());
            depth = *d;
        }
    }
    out.join("  <  ")
}

fn warnings(app: &TestApp) -> Vec<String> {
    app.host.warnings()
}

#[test]
fn the_design_lint_finds_nothing() {
    let fetched = Rc::default();
    let app = mount(&fetched);
    app.frames(30);
    assert_eq!(app.error(), None, "the gallery failed (with strict(\"error\"), a design lint finding fails it)");
    let found = warnings(&app);
    assert!(found.is_empty(), "{} warnings:\n{}", found.len(), found.join("\n"));
}

#[test]
fn idle_costs_nothing() {
    let fetched = Rc::default();
    let app = mount(&fetched);
    assert_eq!(app.error(), None);
    assert_idle(&app, "mounted");
}

#[test]
fn a_reload_moves_and_fetches_nothing() {
    let fetched: Rc<RefCell<Vec<String>>> = Rc::default();
    let app = mount(&fetched);
    assert_eq!(app.error(), None);
    assert_idle(&app, "before the reload");
    let before = boxes(&app);
    assert!(before.len() > 500, "the gallery's tree is too small to be every story: {} nodes", before.len());

    app.host.reload().expect("the reload failed");
    // At once, then as an animation would run.
    let mut moved = Vec::new();
    for (frame, n) in [(1, 1), (3, 2), (10, 7), (60, 50)] {
        app.frames(n);
        let now = boxes(&app);
        if now.len() != before.len() {
            moved.push(format!("frame {frame}: {} nodes → {}", before.len(), now.len()));
        } else {
            for i in (0..now.len()).filter(|&i| now[i] != before[i]) {
                moved.push(format!("frame {frame}: {}  →  {}   ({})", before[i].1, now[i].1, place(&now, i)));
            }
        }
    }
    assert_eq!(app.error(), None, "the reload failed");
    assert!(moved.is_empty(), "a reload moved the gallery: {moved:#?}");
    assert!(fetched.borrow().is_empty(), "the gallery fetched: {:?}", fetched.borrow());
    let found = warnings(&app);
    assert!(found.is_empty(), "the reload warned:\n{}", found.join("\n"));
    assert_idle(&app, "after the reload");
}

// ---- No typed-in colours or sizes in horizon/ ----

/// The marker a number other than 0 and 1 needs (CONTRACT.md, Rules 3): on
/// its line, or on a comment line of its own above it, which then covers
/// the lines below up to the next blank one.
const MARKER: &str = "hz-literal:";

/// A Luau source with its comments and strings blanked out (lines kept),
/// the comments' text by line, and the strings' text with their lines.
struct Parts {
    code: Vec<String>,
    comments: Vec<String>,
    strings: Vec<(usize, String)>,
}

/// `[[`, `[=[`…: the level of the long bracket opening at `at`, if one does.
fn long_bracket(chars: &[char], at: usize) -> Option<usize> {
    if chars.get(at) != Some(&'[') {
        return None;
    }
    let mut level = 0;
    while chars.get(at + 1 + level) == Some(&'=') {
        level += 1;
    }
    (chars.get(at + 1 + level) == Some(&'[')).then_some(level)
}

/// Where the long bracket of `level` that `from` is inside closes (the index
/// after it), or the end.
fn long_close(chars: &[char], from: usize, level: usize) -> usize {
    let mut i = from;
    while i < chars.len() {
        if chars[i] == ']' && (1..=level).all(|k| chars.get(i + k) == Some(&'=')) && chars.get(i + level + 1) == Some(&']') {
            return i + level + 2;
        }
        i += 1;
    }
    chars.len()
}

/// Blanks `chars[from..to]` into `code` (newlines kept), its text going to
/// `comments` if given.
fn blank(chars: &[char], from: usize, to: usize, line: &mut usize, code: &mut [String], mut comments: Option<&mut [String]>) {
    for &c in &chars[from..to] {
        if c == '\n' {
            *line += 1;
        } else {
            code[*line].push(' ');
            if let Some(comments) = comments.as_deref_mut() {
                comments[*line].push(c);
            }
        }
    }
}

fn split(source: &str) -> Parts {
    let chars: Vec<char> = source.chars().collect();
    let lines = source.lines().count() + 1;
    let mut code = vec![String::new(); lines];
    let mut comments = vec![String::new(); lines];
    let mut strings = Vec::new();
    let (mut i, mut line) = (0, 0);
    // Backtick strings' `{…}` parts are code: how deep in braces each open
    // backtick string is.
    let mut templates: Vec<usize> = Vec::new();
    while i < chars.len() {
        let c = chars[i];
        if templates.last() == Some(&0) {
            // Inside a template's text.
            let start = i;
            let mut text = String::new();
            while i < chars.len() && chars[i] != '`' && chars[i] != '{' {
                if chars[i] == '\\' {
                    i += 1;
                }
                i += 1;
            }
            let end = i.min(chars.len());
            text.extend(&chars[start..end]);
            strings.push((line, text));
            blank(&chars, start, end, &mut line, &mut code, None);
            if i < chars.len() {
                if chars[i] == '`' {
                    templates.pop();
                } else {
                    *templates.last_mut().unwrap() += 1;
                }
                code[line].push(' ');
                i += 1;
            }
            continue;
        }
        if c == '-' && chars.get(i + 1) == Some(&'-') {
            let end = match long_bracket(&chars, i + 2) {
                Some(level) => long_close(&chars, i + 2 + level + 2, level),
                None => (i..chars.len()).find(|&j| chars[j] == '\n').unwrap_or(chars.len()),
            };
            blank(&chars, i, end, &mut line, &mut code, Some(&mut comments));
            i = end;
            continue;
        }
        if let Some(level) = long_bracket(&chars, i) {
            let end = long_close(&chars, i + level + 2, level);
            strings.push((line, chars[i..end].iter().collect()));
            blank(&chars, i, end, &mut line, &mut code, None);
            i = end;
            continue;
        }
        if c == '"' || c == '\'' {
            let mut j = i + 1;
            while j < chars.len() && chars[j] != c && chars[j] != '\n' {
                if chars[j] == '\\' {
                    j += 1;
                }
                j += 1;
            }
            let end = (j + 1).min(chars.len());
            strings.push((line, chars[i + 1..j.min(chars.len())].iter().collect()));
            blank(&chars, i, end, &mut line, &mut code, None);
            i = end;
            continue;
        }
        if c == '`' {
            templates.push(0);
            code[line].push(' ');
            i += 1;
            continue;
        }
        if let Some(depth) = templates.last_mut() {
            if c == '{' {
                *depth += 1;
            } else if c == '}' {
                *depth -= 1;
                if *depth == 0 {
                    code[line].push(' ');
                    i += 1;
                    continue;
                }
            }
        }
        if c == '\n' {
            line += 1;
        } else {
            code[line].push(c);
        }
        i += 1;
    }
    Parts { code, comments, strings }
}

/// The numeric literals on a line of code (strings and comments blanked).
fn numbers(code: &str) -> Vec<String> {
    let chars: Vec<char> = code.chars().collect();
    let mut out = Vec::new();
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        let after_word = i > 0 && (chars[i - 1].is_alphanumeric() || chars[i - 1] == '_');
        let starts = c.is_ascii_digit() || (c == '.' && chars.get(i + 1).is_some_and(|d| d.is_ascii_digit()) && !(i > 0 && chars[i - 1] == '.'));
        if after_word || !starts {
            // Skip a whole word (an identifier holding digits).
            if c.is_alphanumeric() || c == '_' {
                while i < chars.len() && (chars[i].is_alphanumeric() || chars[i] == '_') {
                    i += 1;
                }
            } else {
                i += 1;
            }
            continue;
        }
        let start = i;
        if c == '0' && matches!(chars.get(i + 1), Some('x' | 'X' | 'b' | 'B')) {
            i += 2;
            while i < chars.len() && (chars[i].is_ascii_hexdigit() || chars[i] == '_') {
                i += 1;
            }
        } else {
            while i < chars.len() && (chars[i].is_ascii_digit() || chars[i] == '_' || chars[i] == '.') {
                i += 1;
            }
            if i < chars.len() && matches!(chars[i], 'e' | 'E') {
                i += 1;
                if i < chars.len() && matches!(chars[i], '+' | '-') {
                    i += 1;
                }
                while i < chars.len() && chars[i].is_ascii_digit() {
                    i += 1;
                }
            }
        }
        out.push(chars[start..i].iter().collect());
    }
    out
}

/// 0 and 1 (none, all, first, a hairline) need no reason.
fn plain(literal: &str) -> bool {
    matches!(literal.replace('_', "").parse::<f64>(), Ok(v) if v == 0. || v == 1.)
}

/// A string that is a colour: `#rgb[a]`, `#rrggbb[aa]`, `rgb(…)`, `hsl(…)`
/// or a named one zgx reads (`transparent` is no colour: it names none).
fn colour(text: &str) -> bool {
    let t = text.trim().to_ascii_lowercase();
    if let Some(hex) = t.strip_prefix('#') {
        return matches!(hex.len(), 3 | 4 | 6 | 8) && hex.chars().all(|c| c.is_ascii_hexdigit());
    }
    ["rgb(", "rgba(", "hsl(", "hsla("].iter().any(|p| t.starts_with(p)) || t == "black" || t == "white"
}

/// The library's sources that aren't generated (their first line says so).
fn sources(dir: &Path) -> Vec<std::path::PathBuf> {
    let mut out = Vec::new();
    let mut dirs = vec![dir.to_path_buf()];
    while let Some(dir) = dirs.pop() {
        for entry in std::fs::read_dir(&dir).expect("horizon/ reads").flatten() {
            let path = entry.path();
            if path.is_dir() {
                dirs.push(path);
            } else if path.extension().is_some_and(|e| e == "luau") {
                let text = std::fs::read_to_string(&path).expect("a source reads");
                if !text.lines().next().is_some_and(|l| l.starts_with("-- Generated by")) {
                    out.push(path);
                }
            }
        }
    }
    out.sort();
    out
}

fn findings(path: &Path, source: &str) -> Vec<String> {
    let parts = split(source);
    let raw: Vec<&str> = source.lines().collect();
    let name = path.strip_prefix(repo()).unwrap_or(path).display().to_string();
    let mut out = Vec::new();
    // The A2UI and OpenUI protocol cores (horizon/a2ui/*.luau, not render/; horizon/openui/*.luau) draw nothing: their
    // numbers are protocol limits, code points and indices (CONTRACT.md, Rules 3). Their colours are still checked.
    let core = {
        let rel = path.strip_prefix(repo()).unwrap_or(path);
        rel.parent().is_some_and(|dir| dir.ends_with("horizon/a2ui") || dir.ends_with("horizon/openui"))
    };
    // Whether each line is covered by a marker on a comment line above it.
    let mut covered = false;
    for (n, code) in parts.code.iter().enumerate() {
        let text = raw.get(n).copied().unwrap_or("");
        if text.trim().is_empty() {
            covered = false;
            continue;
        }
        let marked = parts.comments[n].contains(MARKER);
        if marked && code.trim().is_empty() {
            covered = true;
        }
        for literal in numbers(code) {
            if !core && !plain(&literal) && !marked && !covered {
                out.push(format!("{name}:{}: `{literal}`: a token, or an `{MARKER} <why>` comment", n + 1));
            }
        }
    }
    for (n, text) in &parts.strings {
        if colour(text) {
            out.push(format!("{name}:{}: \"{text}\": a colour is a `$horizon.color.*` token", n + 1));
        }
    }
    out
}

#[test]
fn the_library_types_in_no_colour_or_size() {
    let files = sources(&repo().join("horizon"));
    assert!(files.len() > 20, "horizon/'s sources weren't found: {files:?}");
    assert!(!files.iter().any(|f| f.ends_with("tokens.luau") || f.ends_with("icons.luau")), "generated files are skipped");
    let mut all = Vec::new();
    for file in &files {
        all.extend(findings(file, &std::fs::read_to_string(file).unwrap()));
    }
    assert!(all.is_empty(), "{} typed-in values in horizon/:\n{}", all.len(), all.join("\n"));
}

#[test]
fn the_literal_check_sees_what_it_should() {
    let path = repo().join("horizon/x.luau");
    let f = |src: &str| findings(&path, src);
    // Caught: a size, a colour, a number in a template's code.
    assert_eq!(f("local a = { w = 24 }\n").len(), 1);
    assert_eq!(f("local a = { bg = \"#1d1d22\" }\n").len(), 1);
    assert_eq!(f("local a = `{x * 2}px`\n").len(), 1);
    assert_eq!(f("local a = { bg = \"rgba(0, 0, 0, 0.5)\" }\n").len(), 1);
    // Let through: 0 and 1, identifiers, strings, comments, markers.
    assert!(f("local a = { grow = 1, w = 0, x = ai_2 + t[1] }\n").is_empty());
    assert!(f("local a = \"size 24\" -- 24 here\nlocal b = [[48]]\n--[[ 96 ]]\n").is_empty());
    assert!(f("local a = `$horizon.space.{n}`\n").is_empty());
    assert!(f("local a = 0.97 -- hz-literal: web's press scale\n").is_empty());
    assert!(f("-- hz-literal: icon edges\nlocal a = 14\nlocal b = 16\n\nlocal c = 2\n").len() == 1);
    assert!(f("local a = \"transparent\"\n").is_empty());
}
