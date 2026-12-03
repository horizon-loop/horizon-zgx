"""Web data step (ZgxWebData): free sizes and times of HzChangeTable, HzFilteredTable, HzMinimap, HzAgentLiveView and
HzScrollArea (`horizon.change_table.*`, `.filter.*`, `.minimap.*`, `.live_view.*`, `.scroll_area.*`), each read from
the web component that defines it (Tailwind spacing is 4 points a step). Imported by generate.py."""
import re


def web_data_metrics(web):
    comp = web / "src/components"

    def find(rel, pattern, scale=1):
        m = re.search(pattern, (comp / rel).read_text())
        assert m, f"{rel}: no match for {pattern}"
        return float(m.group(1)) * scale

    def px(rel, cls):
        """A Tailwind `*-px` class (one pixel) that `rel` uses."""
        assert cls in (comp / rel).read_text(), f"{rel}: no {cls}"
        return 1.0

    change = "data/ChangeTable.tsx"
    filtered = "data/FilteredTable.tsx"
    minimap = "shell/Minimap.tsx"
    live = "ai/AgentLiveView.tsx"
    scroll = "foundations/ScrollArea.tsx"
    return {
        "change_table": {
            # The header row's `h-8`; a row's change marker, `w-0.5`.
            "header": find(change, r'"grid h-([\d.]+) items-center bg-hz-panel', 4),
            "marker": find(change, r'"absolute inset-y-0 left-0 w-([\d.]+)"', 4),
        },
        "filter": {
            # A filter chip's `h-6`; its remove button's `size-4` and the cross in it, `size-3`.
            "chip": find(filtered, r'"inline-flex h-([\d.]+) items-center', 4),
            "remove": find(filtered, r'"flex size-([\d.]+) items-center justify-center rounded-full', 4),
            "glyph": find(filtered, r'<Icons\.Close aria-hidden="true" className="size-([\d.]+)"', 4),
        },
        "minimap": {
            # The overview's `w-16`; a line's bar, `h-0.5`, and the `mb-px` under it; Minimap.tsx's CHAR (points a
            # character) and PITCH (a line's bar and its gap).
            "width": find(minimap, r'"w-([\d.]+) shrink-0 overflow-hidden', 4),
            "bar": find(minimap, r'mb-px flex h-([\d.]+) overflow-hidden', 4),
            "gap": px(minimap, "relative mb-px flex"),
            "char": find(minimap, r"const CHAR = ([\d.]+);"),
            "pitch": find(minimap, r"const PITCH = ([\d.]+);"),
        },
        "live_view": {
            # The log column (`grid-cols-[minmax(0,1fr)_15rem]`, 16 a rem) and its list's `max-h-64`; the mock
            # browser's `min-h-60`, its bar's `h-8`, the three lights' `size-2.5`, the address pill's `h-5`; the
            # cursor's `size-3.5` and its `ring-2`.
            "log": find(live, r"grid-cols-\[minmax\(0,1fr\)_([\d.]+)rem\]", 16),
            "log_max": find(live, r"flex max-h-([\d.]+) flex-1 flex-col gap-2 overflow-y-auto", 4),
            "frame_min": find(live, r"flex h-full min-h-([\d.]+) flex-col", 4),
            "bar": find(live, r'"hz-hairline-b flex h-([\d.]+) shrink-0 items-center', 4),
            "light": find(live, r'"size-([\d.]+) rounded-full bg-hz-line-strong"', 4),
            "address": find(live, r'"mx-auto flex h-([\d.]+) w-3/5', 4),
            "cursor": find(live, r"z-10 size-([\d.]+) -translate-x-1/2", 4),
            "cursor_ring": find(live, r"rounded-full ring-(\d+) ring-hz-surface"),
        },
        "scroll_area": {
            # A scrollbar's strip (`w-2.5`), the padding round its thumb (`p-0.5`) and its fade (`duration-150`).
            "strip": find(scroll, r'"w-([\d.]+) flex-col"', 4),
            "pad": find(scroll, r"select-none p-([\d.]+) opacity-0", 4),
            "fade": find(scroll, r"transition-opacity duration-(\d+)"),
        },
    }
