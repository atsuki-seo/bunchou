#!/usr/bin/env python3
"""Measure language:en PDF paint positions for LATINREQ freeze work.

Reads PDF content-stream Tm positions. pdftotext is not used.
Characterization records current output. Compliance uses frozen oracles.
"""
from __future__ import annotations

import argparse
import json
import os
import statistics
import subprocess
import sys
from pathlib import Path

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import measure_jlreq as mj  # noqa: E402

BIN = ROOT / ".build" / "release" / "bunchou"
STYLE = ROOT / "examples" / "styles"
LATIN_FONT = ROOT / "fonts" / "lmroman10-regular.otf"
CLASS_JSON = STYLE / "article-2col-tight.json"
MM = 72.0 / 25.4

DEFAULT_MANUSCRIPTS = [
    ROOT / "examples" / "english-paper-sample.bch",
    ROOT / "examples" / "coverage-western.bch",
    ROOT / "fixtures" / "latinreq" / "widow-probe.bch",
    ROOT / "fixtures" / "latinreq" / "orphan-probe.bch",
    ROOT / "fixtures" / "latinreq" / "punct-probe.bch",
]


def column_bounds(class_json: dict) -> list[tuple[float, float]]:
    page_w = float(class_json["pageWidthPt"])
    margin_l = float(class_json["marginLeftMM"]) * MM
    margin_r = float(class_json["marginRightMM"]) * MM
    cols = max(1, int(class_json.get("defaultColumns", 1)))
    gap = float(class_json.get("columnGapMM", 0)) * MM
    content_w = page_w - margin_l - margin_r
    col_w = (content_w - gap * (cols - 1)) / cols
    bounds = []
    for c in range(cols):
        left = margin_l + c * (col_w + gap)
        bounds.append((left, left + col_w))
    return bounds


def typeset(manuscript: Path, pdf: Path, env: dict[str, str] | None = None) -> None:
    if not BIN.is_file():
        subprocess.check_call(["swift", "build", "-c", "release"], cwd=ROOT)
    run_env = os.environ.copy()
    if env:
        run_env.update(env)
    subprocess.check_call(
        [str(BIN), "--style-path", str(STYLE), str(manuscript), "-o", str(pdf)],
        cwd=ROOT,
        env=run_env,
    )


def line_text(line: list[dict]) -> str:
    return "".join(g["text"] for g in line)


BUNCHOU_FONT_MARKERS = (
    "/FlatinRoman",
    "/FlatinItalic",
    "/FlatinBold",
    "/FjpSerif",
    "/FjpSans",
    "/Fmath",
    "/Fmono",
)


def glyphs_from_pdf(pdf: Path, font: TTFont) -> tuple[list[dict], dict]:
    """PDF paint positions. Skip embedded figure streams that are not Bunchou pages."""
    raw = pdf.read_bytes()
    streams = mj.decode_streams(pdf)
    cmaps = mj.font_cmaps(raw)
    glyphs: list[dict] = []
    page = 0
    for text in streams:
        if "BT" not in text:
            continue
        if not any(marker in text for marker in BUNCHOU_FONT_MARKERS):
            continue
        page += 1
        pos = 0
        current_size = 10.0
        current_font = next(iter(cmaps), "")
        while True:
            tf = mj.FONT_TF_RE.search(text, pos)
            tm = mj.TM_TJ_RE.search(text, pos)
            if tm is None:
                break
            if tf is not None and tf.start() < tm.start():
                current_font = tf.group(1)
                current_size = float(tf.group(2))
                pos = tf.end()
                continue
            cmap = cmaps.get(current_font, {})
            x = float(tm.group(1))
            y = float(tm.group(2))
            if tm.group(3):
                chars = mj.decode_cids(tm.group(3), cmap)
                ch = "".join(chars) if chars else "?"
                glyphs.append({"page": page, "text": ch, "x": x, "y": y, "size": current_size})
            else:
                cx = x
                for kind, value in mj.parse_tj_body(tm.group(4) or ""):
                    if kind == "kern":
                        cx += -float(value) * current_size / 1000.0
                        continue
                    for ch in mj.decode_cids(str(value), cmap):
                        glyphs.append({"page": page, "text": ch, "x": cx, "y": y, "size": current_size})
                        cx += mj.font_advance(font, ch, current_size)
            pos = tm.end()
    blob = raw + b"\n".join(mj.pdf_objects(raw).values())
    media = mj.MEDIABOX_RE.search(blob)
    trim = mj.TRIMBOX_RE.search(blob)
    boxes = {
        "media": [float(media.group(i)) for i in range(1, 5)] if media else None,
        "trim": [float(trim.group(i)) for i in range(1, 5)] if trim else None,
    }
    return glyphs, boxes


def body_glyphs(glyphs: list[dict], body_size: float) -> list[dict]:
    return [
        g
        for g in glyphs
        if abs(g["size"] - body_size) <= 0.4 and g["text"] != ""
    ]


def assign_column(x: float, bounds: list[tuple[float, float]]) -> int:
    for i, (left, right) in enumerate(bounds):
        if left - 2 <= x <= right + 8:
            return i
    return 0 if x < bounds[0][1] else len(bounds) - 1


LATIN_TT: TTFont | None = None


def group_lines(glyphs: list[dict], bounds: list[tuple[float, float]]) -> list[dict]:
    buckets: dict[tuple[int, int, float], list[dict]] = {}
    for g in glyphs:
        col = assign_column(g["x"], bounds)
        key = (g.get("page", 1), col, round(g["y"], 1))
        buckets.setdefault(key, []).append(g)
    lines = []
    for (page, col, y), items in buckets.items():
        ordered = sorted(items, key=lambda g: g["x"])
        left, right = bounds[col]
        ink = [g for g in ordered if g["text"] != " "]
        last = ink[-1] if ink else ordered[-1]
        first = ink[0] if ink else ordered[0]
        last_right = last["x"] + mj.font_advance(LATIN_TT, last["text"][:1] or "n", last["size"])
        spaces = []
        for i, g in enumerate(ordered):
            if g["text"] != " ":
                continue
            if i + 1 >= len(ordered):
                continue
            width = ordered[i + 1]["x"] - g["x"]
            if width > 0.05:
                spaces.append(round(width, 3))
        text = line_text(ordered)
        lines.append(
            {
                "page": page,
                "column": col,
                "y": y,
                "text": text,
                "first_x": round(first["x"], 3),
                "last_x": round(last["x"], 3),
                "last_right": round(last_right, 3),
                "column_left": round(left, 3),
                "column_right": round(right, 3),
                "overfull_pt": round(max(0.0, last_right - right), 3),
                "shortfall_pt": round(max(0.0, right - last_right), 3),
                "space_widths": spaces,
                "hyphen_end": text.rstrip().endswith("-"),
                "glyph_count": len(ordered),
            }
        )
    lines.sort(key=lambda row: (row["page"], row["column"], -row["y"]))
    return lines


def summarize(lines: list[dict]) -> dict:
    spaces = [w for line in lines for w in line["space_widths"]]
    hyphen_lines = [line for line in lines if line["hyphen_end"]]
    overfull = [line for line in lines if line["overfull_pt"] > 0.75]
    by_col: dict[tuple[int, int], list[dict]] = {}
    for line in lines:
        by_col.setdefault((line["page"], line["column"]), []).append(line)
    edges = []
    for key, col_lines in sorted(by_col.items()):
        ordered = sorted(col_lines, key=lambda row: -row["y"])
        edges.append(
            {
                "page": key[0],
                "column": key[1],
                "first_line": ordered[0]["text"],
                "last_line": ordered[-1]["text"],
                "first_y": ordered[0]["y"],
                "last_y": ordered[-1]["y"],
                "line_count": len(ordered),
            }
        )
    consecutive_hyphen = 0
    max_consecutive = 0
    prev_key = None
    for line in lines:
        key = (line["page"], line["column"])
        if prev_key != key:
            consecutive_hyphen = 0
            prev_key = key
        if line["hyphen_end"]:
            consecutive_hyphen += 1
            max_consecutive = max(max_consecutive, consecutive_hyphen)
        else:
            consecutive_hyphen = 0
    return {
        "line_count": len(lines),
        "space_count": len(spaces),
        "space_min": min(spaces) if spaces else None,
        "space_max": max(spaces) if spaces else None,
        "space_median": statistics.median(spaces) if spaces else None,
        "space_stdev": statistics.pstdev(spaces) if len(spaces) > 1 else 0.0,
        "space_unique": sorted({round(w, 2) for w in spaces}),
        "hyphen_line_count": len(hyphen_lines),
        "hyphen_ends": [
            {"page": h["page"], "column": h["column"], "y": h["y"], "text": h["text"]}
            for h in hyphen_lines
        ],
        "max_consecutive_hyphen_lines": max_consecutive,
        "overfull_line_count": len(overfull),
        "overfull": [
            {"page": o["page"], "column": o["column"], "overfull_pt": o["overfull_pt"], "text": o["text"]}
            for o in overfull
        ],
        "column_edges": edges,
    }


def bang_gaps(lines: list[dict], glyphs: list[dict]) -> list[dict]:
    rows = []
    ordered = sorted(glyphs, key=lambda g: (g.get("page", 1), -g["y"], g["x"]))
    for i, g in enumerate(ordered):
        if g["text"] not in {"!", "?"} or i == 0:
            continue
        prev = ordered[i - 1]
        if prev.get("page") != g.get("page") or abs(prev["y"] - g["y"]) > 0.4:
            continue
        gap = g["x"] - prev["x"]
        rows.append({"prev": prev["text"], "mark": g["text"], "gap_pt": round(gap, 3), "page": g.get("page", 1)})
    return rows


def measure_pdf(pdf: Path, body_size: float, bounds: list[tuple[float, float]]) -> dict:
    global LATIN_TT
    font = TTFont(str(LATIN_FONT))
    LATIN_TT = font
    glyphs, boxes = glyphs_from_pdf(pdf, font)
    body = body_glyphs(glyphs, body_size)
    lines = group_lines(body, bounds)
    summary = summarize(lines)
    summary["bang_gaps"] = bang_gaps(lines, body)
    return {
        "pdf": str(pdf),
        "glyph_count": len(glyphs),
        "body_glyph_count": len(body),
        "boxes": boxes,
        "summary": summary,
        "lines": lines,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=ROOT / ".audit" / "latinreq-baseline")
    parser.add_argument("--skip-build", action="store_true")
    parser.add_argument("--manuscript", action="append", type=Path)
    parser.add_argument("--env", action="append", default=[], help="KEY=VALUE for typeset")
    args = parser.parse_args()
    out = args.out
    out.mkdir(parents=True, exist_ok=True)
    if not args.skip_build and not BIN.is_file():
        subprocess.check_call(["swift", "build", "-c", "release"], cwd=ROOT)
    class_json = json.loads(CLASS_JSON.read_text(encoding="utf-8"))
    bounds = column_bounds(class_json)
    body_size = float(class_json["body"]["fontSize"])
    env = {}
    for item in args.env:
        key, _, value = item.partition("=")
        env[key] = value
    manuscripts = args.manuscript or DEFAULT_MANUSCRIPTS
    report = {
        "class": "article-2col-tight",
        "body_size": body_size,
        "column_bounds": bounds,
        "env": env,
        "manuscripts": {},
    }
    for manuscript in manuscripts:
        pdf = out / (manuscript.stem + ".pdf")
        typeset(manuscript, pdf, env=env or None)
        report["manuscripts"][manuscript.name] = measure_pdf(pdf, body_size, bounds)
        summary = report["manuscripts"][manuscript.name]["summary"]
        print(
            f"{manuscript.name}: lines={summary['line_count']} "
            f"space_med={summary['space_median']} space_stdev={summary['space_stdev']:.3f} "
            f"hyphen={summary['hyphen_line_count']} overfull={summary['overfull_line_count']}"
        )
    (out / "measure.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {out / 'measure.json'}")


if __name__ == "__main__":
    main()
