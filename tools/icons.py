#!/usr/bin/env python3
"""Generate horizon/icons.luau: HorizonUI's icons as SVG markup for zgx's `ui.svg { code = … }`.

Stdlib only. Run from anywhere:

    python3 tools/icons.py [--web <horizon-ui>] [--check]

The names are horizon-native's `HzIcon` cases (HorizonMobile, `ios/Sources/HorizonMobile/Icons/HzIcon.swift`), the
names the components' `icon` props take (`"back"`, `"chevronRight"`, `"send"`), plus `stop`, which the composite
components need. Each is the Lucide outline (ISC) the native case draws, read from the web library's
`node_modules/lucide-react` (`--web`, default `../horizon-ui`), and drawn as the web's `Icon` wrapper draws it
(src/icons/Icon.tsx): the 24-unit viewBox, stroke 1.6 in viewBox units (`absoluteStrokeWidth` off), round caps and
joins, no fill. `--check` fails if horizon/icons.luau is stale.
"""
import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "horizon" / "icons.luau"

# horizon-native HzIcon case -> the Lucide icon it draws (matched path by path against HzIcon.swift's elements).
ICONS = {
    "activity": "activity", "alert": "triangle-alert", "back": "chevron-left", "bell": "bell", "bot": "bot",
    "branch": "git-branch", "check": "check", "checkCircle": "circle-check", "chevronDown": "chevron-down",
    "chevronRight": "chevron-right", "clip": "paperclip", "clock": "clock", "eye": "eye", "file": "file-code",
    "filter": "list-filter", "gear": "settings", "inbox": "inbox", "info": "info", "logs": "file-text",
    "moon": "moon", "more": "ellipsis", "pause": "pause", "plus": "plus", "retry": "rotate-ccw", "rocket": "rocket",
    "run": "loader-circle", "search": "search", "send": "arrow-up", "shield": "shield-alert",
    "shieldCheck": "shield-check", "spark": "sparkle", "terminal": "terminal", "x": "x", "xCircle": "circle-x",
    "alertCircle": "circle-alert", "ban": "ban", "box": "box", "broadcast": "radio", "chat": "message-square",
    "chevronLeft": "chevron-left", "chevronUp": "chevron-up", "copy": "copy", "cornerDownRight": "corner-down-right",
    "cpu": "cpu", "database": "database", "fileCode": "file-code-corner", "globe": "globe", "layers": "layers",
    "maximize": "maximize-2", "minimize": "minimize-2", "minus": "minus", "paperPlane": "send", "play": "play",
    "reply": "reply", "scan": "scan", "sparkles": "sparkles", "wand": "wand-sparkles",
    # Not a mobile case: the composer's stop (web `Icons.Stop`, Lucide square).
    "stop": "square",
    # Navigation (ZgxNavigation.NavBars): HorizonDesktop HzIcon cases for HzSidebar and HzToolbar.
    "panelLeft": "panel-left", "chevronsUpDown": "chevrons-up-down", "test": "flask-conical",
    "pointer": "mouse-pointer-2", "type": "type", "stickyNote": "sticky-note", "image": "image", "link": "link",
    "penLine": "pen-line", "grid": "layout-grid", "layout": "layout-dashboard", "zoomIn": "zoom-in",
    "zoomOut": "zoom-out",
    # end Navigation (NavBars)
    # Display (ZgxDisplay): HorizonDesktop HzIcon cases for HzDeltaPill (arrows), HzStatusPill (success warning
    # error synced circle), HzFileIcon (folder folderOpen; desktop `.file`, Lucide file, is `filePlain` here: the
    # mobile `file` above is file-code) and HzAttachmentChip (close).
    "arrowUp": "arrow-up", "arrowDown": "arrow-down", "success": "circle-check", "warning": "triangle-alert",
    "error": "circle-alert", "synced": "refresh-cw", "circle": "circle", "folder": "folder",
    "folderOpen": "folder-open", "filePlain": "file", "close": "x",
    # end Display
    # Feedback/Data (ZgxFeedbackData): HorizonDesktop HzIcon `.refresh` (web `Icons.Refresh`, Lucide rotate-cw),
    # HzErrorCard's Retry.
    "refresh": "rotate-cw",
    # end Feedback/Data
    # Overlays (ZgxOverlays): HorizonDesktop HzIcon cases the menus and the command palette draw (web Icons.Edit
    # is Lucide pencil, Trash trash-2, MoreVertical ellipsis-vertical, Settings settings).
    "externalLink": "external-link", "edit": "pencil", "trash": "trash-2", "moreVertical": "ellipsis-vertical",
    "hash": "hash", "copyPlus": "copy-plus", "pin": "pin", "share": "share", "settings": "settings",
    # end Overlays
    # Inputs (ZgxInputs): HorizonDesktop HzIcon cases for HzParameterPanel (sliders, undo: web Icons.Sliders is
    # Lucide sliders-horizontal, Undo undo-2) and HzFileDrop (upload).
    "sliders": "sliders-horizontal", "undo": "undo-2", "upload": "upload",
    # end Inputs
    # Shell (ZgxShell): HorizonDesktop HzIcon cases the dock bars, title bar, run control, problems list and
    # editor tabs draw (web Icons.Tree is Lucide list-tree, GitCommit git-commit-horizontal, Build hammer, Debug bug,
    # Rerun rotate-ccw, Help circle-help, WindowMinimize minus, WindowMaximize square, WindowClose x).
    "folderTree": "folder-tree", "gitCommit": "git-commit-horizontal", "tree": "list-tree", "build": "hammer",
    "gitBranch": "git-branch", "debug": "bug", "rerun": "rotate-ccw", "help": "circle-help",
    "lightbulb": "lightbulb", "windowMinimize": "minus", "windowMaximize": "square", "windowClose": "x",
    # end Shell
    # Review (ZgxReview): HorizonDesktop HzIcon cases HzWorkflowGraph's kind chips draw (web Icons.Zap, Tool is
    # Lucide wrench, Flag; GitBranch is `branch` above).
    "zap": "zap", "tool": "wrench", "flag": "flag",
    # end Review
    # Agent (ZgxAgent): HorizonDesktop HzIcon cases the chat and agent components draw: the message actions
    # (thumbsUp, thumbsDown), HzPlanChecklist's header (listChecks), HzToolRun's tool glyphs (fileText; web
    # Icons.Terminal is Lucide square-terminal, `squareTerminal` here: the mobile `terminal` above is terminal) and
    # HzPermissionPrompt's shield (web Icons.Shield, Lucide shield: `shieldPlain`, the mobile `shield` is
    # shield-alert).
    "thumbsUp": "thumbs-up", "thumbsDown": "thumbs-down", "listChecks": "list-checks", "fileText": "file-text",
    "squareTerminal": "square-terminal", "shieldPlain": "shield",
    # end Agent
    # Navigation (ZgxNavigation.NavSteps): HorizonDesktop HzIcon cases HzAccordion's stories draw (web Icons.Palette,
    # Keyboard; Edit is `edit` above).
    "palette": "palette", "keyboard": "keyboard",
    # end Navigation (NavSteps)
    # Web data (ZgxWebData): HzAgentLiveView's Take over (web Icons.User, Lucide user).
    "user": "user",
    # end Web data
    # Web overlays (ZgxWebOverlays): HzContextTray's selection glyph (web Icons.TextCursor, Lucide
    # text-cursor-input; the others it draws are above: hash, globe, fileText, squareTerminal, image, pin, close).
    "textCursor": "text-cursor-input",
    # end Web overlays
    # A2UI (ZgxA2uiCore): the Basic Catalog's Icon names the web renderer draws (horizon-ui
    # packages/a2ui/src/icons.tsx: HorizonUI Icons and Lucide glyphs) that no case above draws (web Icons.Home is
    # Lucide house, Unlock lock-open; the rest are Lucide's own names).
    "arrowLeft": "arrow-left", "arrowRight": "arrow-right", "calendar": "calendar", "phone": "phone",
    "download": "download", "home": "house", "lock": "lock", "unlock": "lock-open", "mail": "mail", "menu": "menu",
    "bellOff": "bell-off", "creditCard": "credit-card", "mapPin": "map-pin", "printer": "printer",
    "rewind": "rewind", "fastForward": "fast-forward", "skipForward": "skip-forward", "skipBack": "skip-back",
    "star": "star", "starHalf": "star-half", "starOff": "star-off", "heart": "heart", "heartOff": "heart-off",
    "eyeOff": "eye-off", "shoppingCart": "shopping-cart", "volume1": "volume-1", "volume2": "volume-2",
    "volumeOff": "volume-off", "volumeX": "volume-x",
    # The rest of the HorizonUI icon set an agent may name in a catalog `icon` prop (horizon-ui src/icons/index.ts,
    # by its names in camelCase: web Icons.Token is Lucide coins, Table table-2, Agent bot-message-square…), so no
    # name draws nothing on zgx that the web draws; horizon/a2ui/render/icon_names.luau maps the names whose glyph
    # is above under another name (Profiler activity, Context layers, File filePlain…).
    "agent": "bot-message-square", "api": "webhook", "arrowUpRight": "arrow-up-right", "at": "at-sign",
    "barChart": "chart-column", "bookmark": "bookmark", "brain": "brain", "breakpoint": "circle-dot",
    "chart": "chart-line", "clipboard": "clipboard", "cloud": "cloud", "collapse": "chevrons-down-up",
    "command": "command", "compass": "compass", "cut": "scissors", "diff": "diff", "drag": "grip-vertical",
    "gitMerge": "git-merge", "gitPullRequest": "git-pull-request", "group": "group", "history": "history",
    "key": "key-round", "list": "list", "locate": "locate-fixed", "logOut": "log-out", "mic": "mic",
    "monitor": "monitor", "offline": "cloud-off", "package": "package", "panelBottom": "panel-bottom",
    "panelRight": "panel-right", "pieChart": "chart-pie", "pinOff": "pin-off", "plug": "plug", "puzzle": "puzzle",
    "redo": "redo-2", "save": "save", "server": "server", "slash": "slash-square", "sortAsc": "arrow-up-narrow-wide",
    "sortDesc": "arrow-down-wide-narrow", "stepInto": "arrow-down-to-dot", "stepOut": "arrow-up-from-dot",
    "stepOver": "redo-dot", "sun": "sun", "table": "table-2", "tag": "tag", "target": "target",
    "thinking": "brain-circuit", "token": "coins", "ungroup": "ungroup", "users": "users",
    # end A2UI
}

# The web Icon wrapper's stroke (src/icons/Icon.tsx `strokeWidth = 1.6`).
STROKE_WIDTH = re.compile(r"strokeWidth = ([\d.]+)")
ELEMENT = re.compile(r'\[\s*"(\w+)",\s*\{([^}]*)\}\s*\]')
ATTR = re.compile(r'(\w+):\s*"([^"]*)"')


def elements(lucide: Path, name: str) -> list[str]:
    source = (lucide / "dist/esm/icons" / f"{name}.mjs").read_text()
    while (alias := re.search(r"export \{ default \} from '\./([\w-]+)\.mjs'", source)) and "node:" not in source:
        source = (lucide / "dist/esm/icons" / f"{alias.group(1)}.mjs").read_text()
    node = source[source.index("node:"):]
    node = node[:node.index("};")]
    out = []
    for kind, attrs in ELEMENT.findall(node):
        pairs = [(k, v) for k, v in ATTR.findall(attrs) if k != "key"]
        out.append(f"<{kind} " + " ".join(f'{k}="{v}"' for k, v in pairs) + "/>")
    assert out, f"lucide {name}: no elements"
    return out


def build(web: Path) -> str:
    lucide = web / "node_modules/lucide-react"
    version = json.loads((lucide / "package.json").read_text())["version"]
    stroke = STROKE_WIDTH.search((web / "src/icons/Icon.tsx").read_text()).group(1)
    head = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" '
            f'stroke-width="{stroke}" stroke-linecap="round" stroke-linejoin="round">')
    names = sorted(ICONS)
    L = [f"-- Generated by tools/icons.py from lucide-react {version} (ISC) in horizon-ui's node_modules. Do not edit.",
         "--",
         "-- HorizonUI's icons by horizon-native's HzIcon names, as SVG markup drawn the way the web's Icon",
         f"-- wrapper draws them (24-unit viewBox, stroke {stroke}, round caps and joins):",
         "--",
         "--   icons.svg(\"chevronRight\", { size = 14, tint = \"$horizon.color.fg_muted\" })",
         "--",
         "-- `size` defaults to the web Icon's 16 (a literal there too); `tint` to \"currentColor\", the text",
         "-- colour around it (a button's, hover included). `icons.code[name]` is the markup.",
         "",
         "export type Name =",
         *[f'\t{"|" if i else " "} "{n}"' for i, n in enumerate(names)],
         "",
         "local code: { [Name]: string } = {"]
    for n in names:
        svg = head + "".join(elements(lucide, ICONS[n])) + "</svg>"
        L.append(f'\t{n} = [==[{svg}]==],')
    L += ["}",
          "",
          "local M = {}",
          "",
          "M.code = code",
          "",
          "-- The web Icon's default edge (Icon.tsx `size = 16`).",
          "M.SIZE = 16",
          "",
          "-- Icon `name` as a node: `props` are ui.svg's (`size` sets w and h; `tint`, `label`, …).",
          "function M.svg(name: Name, props: { [string]: any }?): Node",
          "\tlocal markup = code[name]",
          "\tassert(markup, `icons: no icon \"{name}\"`)",
          "\tlocal p: { [string]: any } = if props then table.clone(props) else {}",
          "\tlocal size = p.size or M.SIZE",
          "\tp.size = nil",
          "\tp.code = markup",
          "\tp.w = p.w or size",
          "\tp.h = p.h or size",
          "\tp.shrink = p.shrink or 0",
          "\tif p.tint == nil then",
          "\t\tp.tint = \"currentColor\"",
          "\tend",
          "\treturn ui.svg(p)",
          "end",
          "",
          "return M",
          ""]
    return "\n".join(L)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--web", type=Path, default=ROOT.parent / "horizon-ui", help="horizon-ui checkout")
    parser.add_argument("--check", action="store_true", help="fail if horizon/icons.luau is stale")
    args = parser.parse_args()
    text = build(args.web.resolve())
    if args.check:
        if not OUT.exists() or OUT.read_text() != text:
            print("horizon/icons.luau is stale: run python3 tools/icons.py", file=sys.stderr)
            return 1
        print("icons up to date")
        return 0
    OUT.write_text(text)
    print(f"wrote {OUT.relative_to(ROOT)} ({len(ICONS)} icons)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
