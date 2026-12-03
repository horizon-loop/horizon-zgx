"""Web overlays step of tools/generate.py (ZgxWebOverlays): free sizes and times of HzConfirmPopover, HzHoverCard,
HzSelectionToolbar, HzContextTray, HzLoader and HzSkeleton that no shared token holds (`horizon.confirm_popover.*`,
`.hover_card.*`, `.selection_toolbar.*`, `.context_tray.*`, `.loader.*`, `.skeleton.*`), each read from the web
source that defines it. Spacing on the `space` scale is used as `space.*` and not repeated here; HzCollapsible needs
nothing of its own (its row is `size.control_lg`).

Kept in its own file (generate.py imports it), as the Shell step's.
"""
import re


def web_overlays_metrics(web, tw_class):
    comp = web / "src/components"
    styles = web / "src/styles"

    def find(path, pattern, scale=1.0):
        m = re.search(pattern, path.read_text())
        assert m, f"{path.name}: no match for {pattern}"
        return float(m.group(1)) * scale

    loader = comp / "feedback/Loader.tsx"
    bar = re.search(r'"(h-[\d.]+ w-\[\d+px\] rounded-full hz-animate-wave)', loader.read_text())
    assert bar, "Loader.tsx: no wave bar"
    tray = comp / "ai/ContextTray.tsx"
    return {
        # ConfirmPopover.tsx: the content's `w-[280px]`.
        "confirm_popover": {"width": find(comp / "feedback/ConfirmPopover.tsx", r"w-\[(\d+)px\] p-3")},
        # HoverCard.tsx: the content's `w-[300px]`, `openDelay = 400`.
        "hover_card": {"width": find(comp / "overlays/HoverCard.tsx", r"w-\[(\d+)px\] p-4"),
                       "delay": find(comp / "overlays/HoverCard.tsx", r"openDelay = (\d+)")},
        # SelectionToolbar.tsx: the tray's `h-12`, the Describe edits button's `h-8`.
        "selection_toolbar": {"h": find(comp / "ai/SelectionToolbar.tsx", r"hz-animate-pop-in flex h-(\d+)", 4),
                              "item": find(comp / "ai/SelectionToolbar.tsx", r'"flex h-(\d+) shrink-0', 4)},
        # ContextTray.tsx: a card's `w-[200px]`, an action's `size-5` (its glyph `[&_svg]:size-3.5`), the label's
        # room for the actions (`pr-11`).
        "context_tray": {"card": find(tray, r"w-\[(\d+)px\] flex-col"),
                         "action": find(tray, r"grid size-([\d.]+) place-items-center", 4),
                         "glyph": find(tray, r"\[&_svg\]:size-([\d.]+)\"", 4),
                         "reveal": find(tray, r"group-hover/ctx:pr-(\d+)", 4)},
        # Loader.tsx: wave bars `h-3.5 w-[3px]` `gap-[3px]` (0, 120, 240, 360 ms apart), dots `size-1.5` (160 ms
        # apart), the orbit's `size-[18px]`, the arc's 18 box; motion.css: `hz-animate-wave` 0.9 s,
        # `hz-animate-pulse-dot` 1.4 s, `hz-animate-spin` 0.8 s, `hz-shimmer-text` 2.2 s; utilities.css
        # `hz-ai-shimmer` 2.4 s.
        "loader": {"bar_w": find(loader, r"h-[\d.]+ w-\[(\d+)px\] rounded-full"),
                   "bar_h": tw_class(bar.group(1), "h"),
                   "bar_gap": find(loader, r"items-center gap-\[(\d+)px\]"),
                   "bar_delay": find(loader, r'BAR_DELAY = \["0ms", "(\d+)ms"'),
                   "dot": find(loader, r'"size-([\d.]+) rounded-full hz-animate-pulse-dot', 4),
                   "dot_delay": find(loader, r'DOT_DELAY = \["0ms", "(\d+)ms"'),
                   "orbit": find(loader, r"size-\[(\d+)px\] rounded-full ring-1"),
                   "arc": find(loader, r'<svg width="(\d+)"'),
                   "wave_ms": find(styles / "motion.css", r"hz-animate-wave \{ animation: hz-wave ([\d.]+)s", 1000),
                   "dots_ms": find(styles / "motion.css", r"hz-animate-pulse-dot \{ animation: hz-pulse-dot ([\d.]+)s",
                                   1000),
                   "spin_ms": find(styles / "motion.css", r"hz-animate-spin \{ animation: hz-spin ([\d.]+)s", 1000),
                   "shimmer_ms": find(styles / "motion.css", r"hz-shimmer-text \{[^}]*?hz-ai-shimmer ([\d.]+)s", 1000),
                   "ai_shimmer_ms": find(styles / "utilities.css", r"hz-ai-shimmer \{[^}]*?hz-ai-shimmer ([\d.]+)s",
                                         1000)},
        # Skeleton.tsx: a line's `h-2.5`; motion.css `hz-animate-skeleton` 1.8 s.
        "skeleton": {"line": find(comp / "feedback/Skeleton.tsx", r'height === undefined && "h-([\d.]+)"', 4),
                     "sweep_ms": find(styles / "motion.css", r"hz-skeleton ([\d.]+)s ease-in-out", 1000)},
    }
