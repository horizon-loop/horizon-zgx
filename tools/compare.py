#!/usr/bin/env python3
"""Score the zgx gallery shots against the web references and write report sheets.

Usage: python3 tools/compare.py [--zgx <dir>] [--out <dir>] [--gpui <dir>] [--kitchensink <bin>] [<story-id>...]

Pairs `<zgx>/<story-id>-<theme>.png` (`--zgx`, default shots/zgx, written by `cargo test --manifest-path
harness/Cargo.toml --test shots`) with the web references in docs/reference (manifest.json, 2x; regenerate with
tools/render-references.mjs). The metric is horizon-native's `tools/compare.py`: the zgx shot is resized to the
reference's size and the score is the share of pixels whose largest channel difference exceeds 24/255. The bar is
horizon-native's for stories, 3%. Each line notes both sizes when they differ (shoot each story at its manifest
CSS size).

Sheets (default shots/sheets/<story-id>-<theme>.sheet.png): web | zgx | diff (red: over 24/255) | horizon-gpui,
the last the kitchensink story the manifest names for it (`gpui`), shown for comparison and never scored; grey
where there is none. GPUI shots are read from `--gpui` (default shots/gpui, `<story-id>-<theme>.png`);
`--kitchensink <bin>` takes them first, with horizon-gpui's `kitchensink shot <Component/Story> <out> --theme <t>
--width <w> --height <h>` at the reference's CSS size (build it in horizon-gpui with `cargo build --release -p
kitchensink`).

Exit status 1 when a story is over the bar and docs/Gaps.md's "Stories over the bar" table has no row for it (its id
in backticks in the first cell), or a shot is missing. Scores are a guide: fonts rasterise differently per renderer
(2-6% is anti-aliasing and text metrics); above ~12% is usually a real layout or colour difference. Always open the
sheet. Needs Pillow.
"""
import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
REF = ROOT / "docs/reference"
GAPS = ROOT / "docs/Gaps.md"
BAR = 0.03
GAP = 20
LABEL = 40
GREY = (128, 128, 128)


def score(ref, shot):
    """horizon-native's metric: (share of pixels over 24/255, the shot at the reference's size, the diff mask)."""
    shot = shot.convert("RGB").resize(ref.size, Image.LANCZOS)
    diff = ImageChops.difference(ref.convert("RGB"), shot)
    mask = diff.convert("L").point(lambda v: 255 if v > 24 else 0)
    return mask.histogram()[255] / (ref.width * ref.height), shot, mask


def fit(image, size):
    """`image` scaled to fit `size` (aspect kept), centred on grey."""
    panel = Image.new("RGB", size, GREY)
    scale = min(size[0] / image.width, size[1] / image.height)
    scaled = image.convert("RGB").resize((max(1, round(image.width * scale)), max(1, round(image.height * scale))),
                                         Image.LANCZOS)
    panel.paste(scaled, ((size[0] - scaled.width) // 2, (size[1] - scaled.height) // 2))
    return panel


def write_sheet(path, ref, shot, mask, gpui, captions):
    w, h = ref.size
    red = Image.merge("RGB", (mask, mask.point(lambda v: 0), mask.point(lambda v: 0)))
    panels = [ref.convert("RGB"), shot, red, fit(gpui, ref.size) if gpui else Image.new("RGB", ref.size, GREY)]
    sheet = Image.new("RGB", (w * 4 + GAP * 3, h + LABEL), GREY)
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.load_default(size=24)
    except TypeError:  # Pillow < 10.1: the small bitmap font
        font = ImageFont.load_default()
    for i, (panel, caption) in enumerate(zip(panels, captions)):
        x = i * (w + GAP)
        sheet.paste(panel, (x, LABEL))
        draw.text((x + 8, 8), caption, fill=(255, 255, 255), font=font)
    sheet.save(path)


def gaps_named():
    """Story ids docs/Gaps.md accepts over the bar: the first cell of each row of its "Stories over the bar" table."""
    if not GAPS.exists():
        return set()
    section = GAPS.read_text().partition("## Stories over the bar")[2]
    return set(re.findall(r"^\|\s*`([a-z0-9-]+)`\s*\|", section, re.M))


def shoot_gpui(kitchensink, target, theme, css, out):
    out.parent.mkdir(parents=True, exist_ok=True)
    cmd = [str(kitchensink), "shot", target, str(out), "--theme", theme,
           "--width", str(css["width"]), "--height", str(css["height"])]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print(f"gpui shot failed: {' '.join(cmd)}\n{r.stderr.strip()}", file=sys.stderr)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--zgx", type=Path, default=ROOT / "shots/zgx", help="zgx shots (<id>-<theme>.png)")
    parser.add_argument("stories", nargs="*", help="only these story ids")
    parser.add_argument("--out", type=Path, default=ROOT / "shots/sheets", help="where the sheets go")
    parser.add_argument("--gpui", type=Path, default=ROOT / "shots/gpui", help="horizon-gpui shots (<id>-<theme>.png)")
    parser.add_argument("--kitchensink", type=Path, help="horizon-gpui's kitchensink binary: shoot the GPUI shots first")
    args = parser.parse_args()
    manifest = json.loads((REF / "manifest.json").read_text())
    unknown = [s for s in args.stories if s not in manifest["stories"]]
    if unknown:
        sys.exit(f"unknown story id(s): {', '.join(unknown)}")
    args.out.mkdir(parents=True, exist_ok=True)
    accepted = gaps_named()
    over = missing = failing = 0
    for story_id, entry in manifest["stories"].items():
        if args.stories and story_id not in args.stories:
            continue
        for theme in manifest["themes"]:
            stem = f"{story_id}-{theme}"
            ref = Image.open(REF / entry["files"][theme])
            gpui_path = args.gpui / f"{stem}.png"
            if entry.get("gpui") and args.kitchensink:
                shoot_gpui(args.kitchensink, entry["gpui"], theme, entry["css"], gpui_path)
            zgx_path = args.zgx / f"{stem}.png"
            if not zgx_path.exists():
                print(f"missing         {stem}")
                missing += 1
                continue
            raw = Image.open(zgx_path)
            s, shot, mask = score(ref, raw)
            gpui = Image.open(gpui_path) if entry.get("gpui") and gpui_path.exists() else None
            captions = ["web (reference)", f"zgx  {s * 100:.2f}%", "diff > 24/255",
                        f"horizon-gpui {entry['gpui']}" if gpui else "horizon-gpui: none"]
            write_sheet(args.out / f"{stem}.sheet.png", ref, shot, mask, gpui, captions)
            note = "" if raw.size == ref.size else f"  (zgx {raw.width}x{raw.height}, reference {ref.width}x{ref.height})"
            if s > BAR:
                over += 1
                state = "gap " if story_id in accepted else "over"
                failing += story_id not in accepted
            else:
                state = "ok  "
            print(f"{s * 100:6.2f}% {state}  {stem}{note}")
    print(f"{over} over the {BAR:.0%} bar ({over - failing} listed in docs/Gaps.md), {missing} missing; "
          f"sheets in {args.out}")
    sys.exit(1 if failing or missing else 0)


if __name__ == "__main__":
    main()
