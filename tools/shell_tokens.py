"""Shell step of tools/generate.py (ZgxShell): sizes of the IDE shell (HzAppFrame, HzTitleBar, HzSplitPane,
HzDockBar/Panel, HzEditorTabs, HzPathBar, HzStatusBar, HzSettingsLayout, HzCodeEditor, HzTerminal) and HzGroove that
no shared token holds (`horizon.groove.*`, `horizon.shell.*`), each read from the web component; spacing on the
`space` scale is used as `space.*`. Also the title bar's traffic lights, `horizon.color.traffic_1`-`3` (TitleBar.tsx
LIGHTS: fixed hues, the same in both schemes), added to each scheme's colours.

Kept in its own file (generate.py imports it) as the other steps' metrics are in generate.py itself.
"""
import re


def shell_metrics(gen, d, web, tw_class, name):
    comp = web / "src/components"

    def read(rel):
        return (comp / rel).read_text()

    def grab(source, pattern, group=0):
        m = re.search(pattern, source)
        assert m, f"no match for {pattern}"
        return m.group(group)

    def px(text, prefix):
        """`text-[9px]` → 9, `h-[1.15em]` → 1.15 (arbitrary values only)."""
        m = re.findall(rf"(?<![\w-]){re.escape(prefix)}-\[([\d.]+)(?:px|em)\]", text)
        assert len(m) == 1, f"expected one {prefix}-[…] in {text!r}, found {m}"
        return float(m[0])

    title, groove, chip = read("shell/TitleBar.tsx"), read("foundations/Groove.tsx"), read("shell/chip.ts")
    lights = [c.replace("_", " ") for c in
              re.findall(r"bg-\[(oklch\([^)]*\))\]", grab(title, r"const LIGHTS = \[(.*?)\] as const;", 1))]
    assert len(lights) == 3, f"TitleBar.tsx LIGHTS: {lights}"
    for t in d["colors"]:
        for i, c in enumerate(lights, 1):
            d["colors"][t][f"traffic-{i}"] = (c, gen.css_color(c, {}))
    bar = grab(title, r'"flex h-[\d.]+ shrink-0 select-none[^"]*"')
    light = grab(title, r'"size-[\d.]+ rounded-full"')
    mark = grab(title, r'"flex size-[\d.]+ shrink-0 items-center justify-center rounded-hz-chip bg-hz-cat-2[^"]*"')
    chip_cls = grab(chip, r'"inline-flex h-[\d.]+ items-center[^"]*"')
    dock = read("shell/DockBar.tsx")
    dock_bar, dock_button = grab(dock, r'"flex w-[\d.]+ shrink-0 flex-col[^"]*"'), grab(dock, r'const BUTTON = "[^"]*"')
    dock_count = grab(dock, r'"absolute -right-[\d.]+ -top-[\d.]+ h-[\d.]+ min-w-[\d.]+ px-[\d.]+"')
    counter = grab(read("data/Counter.tsx"), r'"inline-flex h-[\d.]+ min-w-[\d.]+ shrink-0[^"]*"')
    panel = grab(read("shell/DockPanel.tsx"), r'"flex h-[\d.]+ shrink-0 items-center gap-1 pl-[\d.]+ pr-[\d.]+"')
    tabs = read("shell/EditorTabs.tsx")
    strip, tab = grab(tabs, r'"flex h-[\d.]+ shrink-0 items-center gap-1 px-[\d.]+"'), grab(tabs, r'const TAB = "[^"]*"')
    slot = grab(tabs, r'const SLOT = "[^"]*"')
    path = read("shell/PathBar.tsx")
    status = read("shell/StatusBar.tsx")
    status_bar = grab(status, r'"flex h-\[[\d.]+px\] shrink-0 items-center[^"]*"')
    item = grab(status, r'const ITEM = "[^"]*"')
    settings = read("shell/SettingsLayout.tsx")
    editor = read("shell/CodeEditor.tsx")
    sizes = grab(editor, r"(?s)const SIZE = \{(.*?)\} as const;", 1)
    lines = {name(step): tw_class(f"leading-{lead}", "leading")
             for step, lead in re.findall(r'\d+: "text-hz-(\w+) leading-(\[[\d.]+px\]|[\d.]+)"', sizes)}
    assert len(lines) == 3, f"CodeEditor.tsx SIZE: {lines}"
    cols = re.search(r"grid-cols-\[(\d+)px_(\d+)px_(\d+)px_1fr\]", editor)
    code_row = grab(editor, r'"relative pl-[\d.]+ pr-[\d.]+"')
    ghost = grab(editor, r'"inline-flex h-[\d.]+ shrink-0 items-center rounded-full bg-hz-key[^"]*"')
    caret = grab(editor, r"h-\[[\d.]+em\] w-[\d.]+")
    term = grab(read("shell/Terminal.tsx"), r'"flex min-h-[\d.]+ gap-2 whitespace-pre-wrap break-words leading-[\d.]+"')
    split = read("foundations/SplitPane.tsx")
    frame = read("shell/AppFrame.tsx")

    def frame_size(change, label):
        start = float(grab(frame, rf"defaultValue: (\d+), onChange: {change}", 1))
        lo, hi = re.search(rf'min=\{{(\d+)\}} max=\{{(\d+)\}} aria-label="{label}"', frame).groups()
        return {"default": start, "min": float(lo), "max": float(hi)}

    return {
        # Groove.tsx: a vertical groove's `h-4.5`; the title bar's `<Groove className="h-4">`.
        "groove": {"length": tw_class(grab(groove, r'"block h-[\d.]+ w-px[^"]*"'), "h"),
                   "short": tw_class(grab(title, r'<Groove className="h-[\d.]+"'), "h")},
        "shell": {
            # TitleBar.tsx: the bar's `h-11`, the traffic lights' `size-3`, the project monogram's `size-4.5`
            # in `text-[9px]`.
            "titlebar": {"h": tw_class(bar, "h"), "light": tw_class(light, "size"),
                         "mark": tw_class(mark, "size"), "mark_text": px(mark, "text")},
            # chip.ts CHIP: `h-7`, its icons `[&_svg]:size-3.5`.
            "chip": {"h": tw_class(chip_cls, "h"), "icon": tw_class(chip_cls, "[&_svg]:size")},
            # Counter.tsx: `h-4 min-w-4`, `text-[10px]`; the dock bar's badge, `h-3.5 min-w-3.5` set `-right-0.5
            # -top-0.5`.
            "counter": {"h": tw_class(counter, "h"), "text": px(counter, "text"),
                        "dock": tw_class(dock_count, "h"), "dock_offset": tw_class(dock_count, "-right")},
            # DockBar.tsx: the bar's `w-11`; BUTTON `size-8`, its icon `[&_svg]:size-4`.
            "dock": {"w": tw_class(dock_bar, "w"), "button": float(grab(dock_button, r"grid size-([\d.]+)", 1)) * 4,
                     "icon": tw_class(dock_button, "[&_svg]:size")},
            # DockPanel.tsx: the header's `h-10 pl-3.5`.
            "dock_panel": {"header": tw_class(panel, "h"), "pl": tw_class(panel, "pl")},
            # EditorTabs.tsx: the strip's `h-10`; TAB `h-[30px] gap-[7px] pr-7`, its icon `[&_svg]:size-3.5`;
            # SLOT `size-4`; the close glyph's `size-3`; the scroller's 20 px end fades.
            "editor_tabs": {"h": tw_class(strip, "h"), "tab": tw_class(tab, "h"), "gap": tw_class(tab, "gap"),
                            "pr": tw_class(tab, "pr"), "icon": tw_class(tab, "[&_svg]:size"),
                            "slot": tw_class(slot, "size"),
                            "close": tw_class(grab(tabs, r'<Icons\.Close className="size-[\d.]+"'), "size"),
                            "fade": float(grab(tabs, r"scrollLeft > 1 \? (\d+) : 0", 1))},
            # PathBar.tsx: `h-7`; its chevrons' `size-3`.
            "path_bar": {"h": tw_class(grab(path, r'"flex h-[\d.]+ shrink-0 items-center border-y'), "h"),
                         "chevron": tw_class(grab(path, r'className="size-[\d.]+ shrink-0 text-hz-fg-subtle"'),
                                             "size")},
            # StatusBar.tsx: `h-[30px]`; ITEM `h-[22px]`, its icon `[&_svg]:size-3`; the progress bar's `w-30`.
            "status_bar": {"h": tw_class(status_bar, "h"), "item": tw_class(item, "h"),
                           "icon": tw_class(item, "[&_svg]:size"),
                           "progress": tw_class(grab(status, r'className="w-[\d.]+"'), "w")},
            # SettingsLayout.tsx: the aside's `w-60`, the header's `h-12`, the footer's `h-14`.
            "settings": {
                "aside": tw_class(grab(settings, r'"flex w-[\d.]+ shrink-0 flex-col bg-hz-panel"'), "w"),
                "header": tw_class(grab(settings, r'"flex h-[\d.]+ shrink-0 items-center gap-2\.5 px-6"'), "h"),
                "footer": tw_class(grab(settings, r'"hz-hairline-t flex h-[\d.]+ shrink-0'), "h"),
            },
            # CodeEditor.tsx: SIZE's line heights by type step; the gutter's `grid-cols-[16px_34px_3px_1fr]`
            # (breakpoint, number, marker); a code row's `pl-3.5 pr-4`; the breakpoint dot's `size-[9px]`; the
            # ghost chip's `h-5` and `ml-2.5`; the caret's `h-[1.15em] w-0.5` (its height in ems).
            "editor": {"line": lines,
                       "breakpoint": float(cols.group(1)), "number": float(cols.group(2)),
                       "marker": float(cols.group(3)),
                       "pl": tw_class(code_row, "pl"), "pr": tw_class(code_row, "pr"),
                       "dot": px(grab(editor, r"size-\[[\d.]+px\] rounded-full"), "size"),
                       "chip": tw_class(ghost, "h"), "chip_ml": tw_class(grab(editor, r'"ml-[\d.]+"'), "ml"),
                       "caret_w": tw_class(caret, "w"), "caret_em": px(caret, "h")},
            # Terminal.tsx: a line's `min-h-4 leading-5`.
            "terminal": {"line": tw_class(term, "leading"), "min_h": tw_class(term, "min-h")},
            # SplitPane.tsx: the bare divider's `w-1.5` and its line's `w-0.5`; an arrow key's 16 px step.
            "split": {"gap": tw_class(grab(split, r'"w-[\d.]+ cursor-col-resize"'), "w"),
                      "line": tw_class(grab(split, r"inset-y-0 left-1/2 w-[\d.]+"), "w"),
                      "step": float(grab(split, r"current \+ (\d+) \* sign", 1))},
            # AppFrame.tsx: each panel's default size and its divider's `min`/`max`; the frame's `minHeight`.
            "frame": {"left": frame_size("onLeftWidthChange", "Resize left panel"),
                      "right": frame_size("onRightWidthChange", "Resize right panel"),
                      "bottom": frame_size("onBottomHeightChange", "Resize bottom panel"),
                      "min_h": float(grab(frame, r"minHeight: (\d+)", 1))},
        },
    }
