#!/usr/bin/env python3
"""Measure table cell padding from PDF paint geometry.

Judgment distance: cell glyph 外枠 to visible rule edge.
PDF content-stream coordinates are layout/trim coordinates after the bleed cm.
MediaBox and pdftotext boxes are not used for the gap.
"""
from __future__ import annotations

import argparse
import json
import re
import zlib
from pathlib import Path

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
STREAM_RE = re.compile(rb"stream\r?\n(.*?)\r?\nendstream", re.S)
TM_TJ_RE = re.compile(
    r"1 0 0 1 ([\d.\-]+) ([\d.\-]+) Tm\s+(?:<([0-9A-Fa-f]+)>\s*Tj|\[(.*?)\]\s*TJ)",
    re.S,
)
FONT_TF_RE = re.compile(r"/(F[A-Za-z0-9]+)\s+([\d.\-]+)\s+Tf")
RULE_RE = re.compile(
    r"([\d.\-]+) w\n([\d.\-]+) ([\d.\-]+) m ([\d.\-]+) ([\d.\-]+) l S"
)
CM_RE = re.compile(r"q 1 0 0 1 ([\d.\-]+) ([\d.\-]+) cm")
BFCHAR_RE = re.compile(r"<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>")
MEDIABOX_RE = re.compile(
    rb"/MediaBox\s*\[\s*([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s*\]"
)
TRIMBOX_RE = re.compile(
    rb"/TrimBox\s*\[\s*([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s*\]"
)

FONT_FILES = {
    "FjpSerif": ROOT / "fonts" / "NotoSerifJP-Regular.otf",
    "FjpSans": ROOT / "fonts" / "NotoSansJP-Regular.otf",
    "FlatinRoman": ROOT / "fonts" / "lmroman10-regular.otf",
    "FlatinItalic": ROOT / "fonts" / "lmroman10-italic.otf",
    "FlatinBold": ROOT / "fonts" / "lmroman10-bold.otf",
    "Fmono": ROOT / "fonts" / "lmmono10-regular.otf",
    "Fmath": ROOT / "fonts" / "latinmodern-math.otf",
}


def decode_stream_data(data: bytes) -> bytes:
    try:
        return zlib.decompress(data)
    except zlib.error:
        return data


def pdf_objects(raw: bytes) -> dict[int, bytes]:
    objects: dict[int, bytes] = {}
    for match in re.finditer(rb"(\d+) 0 obj\n(.*?)\nendobj", raw, re.S):
        objects[int(match.group(1))] = match.group(2)
    return objects


def object_stream(obj: bytes) -> bytes | None:
    match = re.search(rb"stream\r?\n(.*?)\r?\nendstream", obj, re.S)
    if not match:
        return None
    return decode_stream_data(match.group(1))


def parse_cmap(text: str) -> dict[int, str]:
    mapping: dict[int, str] = {}
    for block in re.findall(r"beginbfchar(.*?)endbfchar", text, re.S):
        for src, dst in BFCHAR_RE.findall(block):
            if not (1 <= len(src) <= 4 and 1 <= len(dst) <= 8):
                continue
            mapping[int(src, 16)] = chr(int(dst[:4], 16))
    for block in re.findall(r"beginbfrange(.*?)endbfrange", text, re.S):
        for start, end, dest in re.findall(
            r"<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>",
            block,
        ):
            if len(start) > 4:
                continue
            s, e, d = int(start, 16), int(end, 16), int(dest[:4], 16)
            for i, cid in enumerate(range(s, e + 1)):
                mapping[cid] = chr(d + i)
    return mapping


def font_cmaps(raw: bytes) -> dict[str, dict[int, str]]:
    objects = pdf_objects(raw)
    to_unicode: dict[int, dict[int, str]] = {}
    for num, obj in objects.items():
        stream = object_stream(obj)
        if stream and b"begincmap" in stream:
            to_unicode[num] = parse_cmap(stream.decode("latin1", "replace"))
    fonts: dict[str, dict[int, str]] = {}
    for obj in objects.values():
        if b"/Font" not in obj:
            continue
        for name, ref in re.findall(rb"/(F[A-Za-z0-9]+)\s+(\d+)\s+0\s+R", obj):
            font_obj = objects.get(int(ref), b"")
            uni = re.search(rb"/ToUnicode\s+(\d+)\s+0\s+R", font_obj)
            if uni:
                fonts[name.decode("ascii")] = to_unicode.get(int(uni.group(1)), {})
    return fonts


def decode_cids(hexstr: str, cmap: dict[int, str]) -> list[str]:
    step = 4 if len(hexstr) % 4 == 0 else 2
    chars = []
    for i in range(0, len(hexstr), step):
        cid = int(hexstr[i : i + step], 16)
        chars.append(cmap.get(cid, "?"))
    return chars


class Face:
    def __init__(self, path: Path) -> None:
        self.font = TTFont(str(path))
        self.upm = self.font["head"].unitsPerEm
        self.cmap = self.font.getBestCmap() or {}
        self.glyph_set = self.font.getGlyphSet()
        os2 = self.font["OS/2"]
        self.typo_asc = os2.sTypoAscender
        self.typo_desc = os2.sTypoDescender

    def glyph_name(self, ch: str) -> str | None:
        return self.cmap.get(ord(ch))

    def advance(self, ch: str, size: float) -> float:
        name = self.glyph_name(ch)
        if not name:
            return size
        return float(self.glyph_set[name].width) * size / self.upm

    def ink_box(self, ch: str, x: float, y: float, size: float):
        name = self.glyph_name(ch)
        if not name:
            return None
        g = self.glyph_set[name]
        bounds = getattr(g, "bounds", None)
        if bounds is None:
            from fontTools.pens.boundsPen import BoundsPen

            pen = BoundsPen(self.glyph_set)
            g.draw(pen)
            bounds = pen.bounds
        if not bounds:
            return None
        x0, y0, x1, y1 = bounds
        s = size / self.upm
        return (x + x0 * s, y + y0 * s, x + x1 * s, y + y1 * s)

    def em_box(self, ch: str, x: float, y: float, size: float, role: str):
        adv = self.advance(ch, size)
        top = y + self.typo_asc * size / self.upm
        bot = y + self.typo_desc * size / self.upm
        if role in {"FjpSerif", "FjpSans"}:
            return (x, bot, x + size, top)
        return (x, bot, x + adv, top)


FACES = {role: Face(path) for role, path in FONT_FILES.items() if path.is_file()}


def page_content_streams(pdf: Path) -> tuple[list[str], dict]:
    raw = pdf.read_bytes()
    streams = []
    for match in STREAM_RE.finditer(raw):
        text = decode_stream_data(match.group(1)).decode("latin1", "replace")
        if "BT" in text and "Tm" in text and CM_RE.search(text):
            streams.append(text)
    media = MEDIABOX_RE.search(raw)
    trim = TRIMBOX_RE.search(raw)
    boxes = {
        "media": [float(media.group(i)) for i in range(1, 5)] if media else None,
        "trim": [float(trim.group(i)) for i in range(1, 5)] if trim else None,
    }
    return streams, boxes


def parse_page(text: str, cmaps: dict[str, dict[int, str]]) -> dict:
    cm = CM_RE.search(text)
    bleed = (float(cm.group(1)), float(cm.group(2))) if cm else (0.0, 0.0)
    glyphs: list[dict] = []
    pos = 0
    current_size = 10.0
    current_font = next(iter(cmaps), "")
    while True:
        tf = FONT_TF_RE.search(text, pos)
        tm = TM_TJ_RE.search(text, pos)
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
            chars = decode_cids(tm.group(3), cmap)
        else:
            chars = []
            for hexstr, _number in re.findall(r"<([0-9A-Fa-f]+)>|(-?[\d.]+)", tm.group(4) or ""):
                if hexstr:
                    chars.extend(decode_cids(hexstr, cmap))
        face = FACES.get(current_font)
        cx = x
        for ch in chars:
            rec = {"text": ch, "x": cx, "y": y, "size": current_size, "role": current_font}
            if face:
                rec["advance"] = face.advance(ch, current_size)
                rec["em"] = face.em_box(ch, cx, y, current_size, current_font)
                rec["ink"] = face.ink_box(ch, cx, y, current_size)
                cx += rec["advance"]
            else:
                rec["advance"] = current_size
                rec["em"] = (cx, y, cx + current_size, y + current_size)
                rec["ink"] = None
                cx += current_size
            glyphs.append(rec)
        pos = tm.end()
    rules = []
    for m in RULE_RE.finditer(text):
        thickness = float(m.group(1))
        x1, y1, x2, y2 = map(float, m.group(2, 3, 4, 5))
        rules.append(
            {
                "thickness": thickness,
                "x1": x1,
                "y1": y1,
                "x2": x2,
                "y2": y2,
                "horizontal": abs(y1 - y2) < 0.05,
                "vertical": abs(x1 - x2) < 0.05,
            }
        )
    return {"bleed_cm": bleed, "glyphs": glyphs, "rules": rules}


def union_boxes(boxes):
    boxes = [b for b in boxes if b]
    if not boxes:
        return None
    return (
        min(b[0] for b in boxes),
        min(b[1] for b in boxes),
        max(b[2] for b in boxes),
        max(b[3] for b in boxes),
    )


def table_rules(page: dict) -> list[list[dict]]:
    hrs = [
        r
        for r in page["rules"]
        if r["horizontal"] and (r["x2"] - r["x1"]) > 40 and abs(r["thickness"] - 0.6) < 0.05
    ]
    groups: dict[tuple[float, float], list[dict]] = {}
    for r in hrs:
        key = (round(r["x1"], 1), round(r["x2"], 1))
        groups.setdefault(key, []).append(r)
    tables = []
    for rules in groups.values():
        if len(rules) >= 1:
            tables.append(sorted(rules, key=lambda r: -r["y1"]))
    tables.sort(key=lambda rs: -rs[0]["y1"])
    return tables


def cell_starts(glyphs: list[dict]) -> list[float]:
    if not glyphs:
        return []
    ordered = sorted(glyphs, key=lambda g: (round(g["y"], 2), g["x"]))
    starts: list[float] = []
    prev = None
    for g in ordered:
        if prev is None or abs(g["y"] - prev["y"]) > 1.6 or g["x"] - (prev["x"] + prev.get("advance", prev["size"])) > 6:
            starts.append(g["x"])
        prev = g
    # unique starts across rows
    uniq: list[float] = []
    for sx in sorted(starts):
        if not uniq or sx - uniq[-1] > 6:
            uniq.append(sx)
        else:
            uniq[-1] = min(uniq[-1], sx)
    return uniq


def infer_columns(x0: float, x1: float, glyphs: list[dict], pad_guess: float) -> list[float]:
    starts = cell_starts(glyphs)
    width = x1 - x0
    pitches = [b - a for a, b in zip(starts, starts[1:]) if b - a > 8]
    if pitches:
        pitch = min(pitches)
        n = max(len(starts), int(round(width / pitch)))
    elif starts:
        n = max(1, len(starts))
    else:
        n = 1
    return [x0 + width * i / n for i in range(n + 1)]


def measure_one_table(page: dict, rules: list[dict], dump_glyphs: list[dict] | None) -> dict:
    x0 = min(r["x1"] for r in rules)
    x1 = max(r["x2"] for r in rules)
    thickness = rules[0]["thickness"]
    rule_ys = [r["y1"] for r in rules]
    y_hi = max(rule_ys) + 30
    y_lo = min(rule_ys) - 8
    glyphs = [
        g
        for g in page["glyphs"]
        if x0 - 1 <= g["x"] <= x1 + 1 and y_lo <= g["y"] <= y_hi and 8.4 <= g["size"] <= 9.4
    ]
    # Prefer dump sizes when matching layout glyphs exist.
    if dump_glyphs:
        for g in glyphs:
            match = next(
                (
                    d
                    for d in dump_glyphs
                    if d["text"] == g["text"] and abs(d["x"] - g["x"]) < 0.05 and abs(d["y"] - g["y"]) < 0.05
                ),
                None,
            )
            if match:
                face = FACES.get(g["role"])
                size = match["size"]
                g["size_dump"] = size
                if face:
                    g["em"] = face.em_box(g["text"], g["x"], g["y"], size, g["role"])
                    g["ink"] = face.ink_box(g["text"], g["x"], g["y"], size)
                    g["advance"] = face.advance(g["text"], size)
    pad_guess = (glyphs[0]["x"] - x0) if glyphs else 2.4
    col_x = infer_columns(x0, x1, glyphs, pad_guess)
    baselines = sorted({round(g["y"], 2) for g in glyphs}, reverse=True)
    rows = []
    for y in baselines:
        row_glyphs = [g for g in glyphs if abs(g["y"] - y) < 1.6]
        above = [ry for ry in rule_ys if ry > y + 0.5]
        below = [ry for ry in rule_ys if ry < y - 0.5]
        nearest_above = min(above) if above else None
        nearest_below = max(below) if below else None
        cells = []
        for ci in range(len(col_x) - 1):
            left, right = col_x[ci], col_x[ci + 1]
            cell_glyphs = [g for g in row_glyphs if left - 0.5 <= g["x"] < right - 0.5]
            em = union_boxes([g["em"] for g in cell_glyphs])
            ink = union_boxes([g.get("ink") for g in cell_glyphs])
            text = "".join(g["text"] for g in cell_glyphs)
            rec = {
                "col": ci,
                "text": text,
                "empty": not cell_glyphs,
                "em": em,
                "ink": ink,
                "rule_above": nearest_above,
                "rule_below": nearest_below,
            }
            if em:
                rec["left_gap"] = em[0] - left
                rec["right_gap"] = right - em[2]
                if rec["rule_above"] is not None:
                    rec["top_gap"] = (rec["rule_above"] - thickness / 2) - em[3]
                else:
                    rec["top_gap"] = None
                if rec["rule_below"] is not None:
                    rec["bottom_gap"] = em[1] - (rec["rule_below"] + thickness / 2)
                else:
                    rec["bottom_gap"] = None
            if ink and em:
                rec["ink_overflow_em"] = {
                    "left": round(em[0] - ink[0], 4),
                    "bottom": round(em[1] - ink[1], 4),
                    "right": round(ink[2] - em[2], 4),
                    "top": round(ink[3] - em[3], 4),
                }
                if rec["rule_above"] is not None:
                    rec["ink_top_gap"] = (rec["rule_above"] - thickness / 2) - ink[3]
                if rec["rule_below"] is not None:
                    rec["ink_bottom_gap"] = ink[1] - (rec["rule_below"] + thickness / 2)
                rec["ink_left_gap"] = ink[0] - left
                rec["ink_right_gap"] = right - ink[2]
            cells.append(rec)
        rows.append({"baseline": y, "cells": cells, "rule_above": nearest_above, "rule_below": nearest_below})
    header_top_rule = False
    if rows:
        header_top_rule = rows[0]["rule_above"] is not None
    heights = []
    for a, b in zip(rows, rows[1:]):
        heights.append(a["baseline"] - b["baseline"])
    cell_size = glyphs[0].get("size_dump", glyphs[0]["size"]) if glyphs else None
    return {
        "x0": x0,
        "x1": x1,
        "width": x1 - x0,
        "col_x": col_x,
        "thickness": thickness,
        "rule_ys": rule_ys,
        "header_has_top_rule": header_top_rule,
        "row_count": len(rows),
        "baseline_deltas": heights,
        "cell_size": cell_size,
        "table_top_estimate": (rows[0]["baseline"] + (glyphs[0].get("size_dump", glyphs[0]["size"]) if glyphs else 0) + pad_guess) if rows else None,
        "rows": rows,
        "pad_guess_from_left": pad_guess,
    }


def load_dump(path: Path | None) -> list[list[dict]]:
    if not path:
        return []
    data = json.loads(path.read_text(encoding="utf-8"))
    return [page["glyphs"] for page in data["pages"]]


def measure_pdf(pdf: Path, dump: Path | None = None) -> dict:
    raw = pdf.read_bytes()
    cmaps = font_cmaps(raw)
    streams, boxes = page_content_streams(pdf)
    dump_pages = load_dump(dump)
    tables = []
    pages_meta = []
    for i, text in enumerate(streams):
        page = parse_page(text, cmaps)
        pages_meta.append(
            {
                "page": i + 1,
                "glyph_count": len(page["glyphs"]),
                "rule_count": len(page["rules"]),
                "bleed_cm": page["bleed_cm"],
            }
        )
        dump_glyphs = dump_pages[i] if i < len(dump_pages) else None
        for rules in table_rules(page):
            tables.append({"page": i + 1, **measure_one_table(page, rules, dump_glyphs)})
    overfull = None
    if dump:
        overfull = json.loads(dump.read_text(encoding="utf-8")).get("overfullBoxes")
    return {
        "pdf": str(pdf),
        "boxes": boxes,
        "pages": pages_meta,
        "tables": tables,
        "overfullBoxes": overfull,
    }


def flatten_cells(result: dict) -> list[dict]:
    rows = []
    for ti, table in enumerate(result["tables"]):
        for ri, row in enumerate(table["rows"]):
            for cell in row["cells"]:
                rows.append(
                    {
                        "table": ti,
                        "page": table["page"],
                        "row": ri,
                        "col": cell["col"],
                        "text": cell["text"],
                        "empty": cell["empty"],
                        "top": cell.get("top_gap"),
                        "bottom": cell.get("bottom_gap"),
                        "left": cell.get("left_gap"),
                        "right": cell.get("right_gap"),
                        "ink_top": cell.get("ink_top_gap"),
                        "ink_bottom": cell.get("ink_bottom_gap"),
                        "ink_overflow_em": cell.get("ink_overflow_em"),
                        "header_top_rule": table["header_has_top_rule"],
                    }
                )
    return rows


# PDF Tf writes size to 0.01 pt. Keep the floor just under half a table em.
GAP_EPS = 0.05


def judge_pdf(pdf: Path, dump: Path | None = None) -> dict:
    measured = measure_pdf(pdf, dump)
    failures: list[str] = []
    cells = flatten_cells(measured)
    if not measured["tables"]:
        failures.append("no table rules found")
    header_notes = []
    ink_notes = []
    for table in measured["tables"]:
        header_notes.append(
            {
                "page": table["page"],
                "header_has_top_rule": table["header_has_top_rule"],
            }
        )
        cell_size = table["cell_size"] or 0.0
        floor = cell_size * 0.5 - GAP_EPS
        for ri, row in enumerate(table["rows"]):
            for cell in row["cells"]:
                if cell["empty"]:
                    continue
                label = f"p{table['page']} r{ri}c{cell['col']} {cell['text']!r}"
                for side in ("left", "right"):
                    gap = cell.get(f"{side}_gap")
                    if gap is None or gap + 1e-9 < floor:
                        failures.append(f"{label} {side} gap {gap} < {floor:.3f}")
                if cell.get("rule_above") is not None:
                    gap = cell.get("top_gap")
                    if gap is None or gap + 1e-9 < floor:
                        failures.append(f"{label} top gap {gap} < {floor:.3f}")
                if cell.get("rule_below") is not None:
                    gap = cell.get("bottom_gap")
                    if gap is None or gap + 1e-9 < floor:
                        failures.append(f"{label} bottom gap {gap} < {floor:.3f}")
                if cell.get("ink_overflow_em"):
                    ink_notes.append(
                        {
                            "cell": label,
                            "ink_overflow_em": cell["ink_overflow_em"],
                            "ink_top_gap": cell.get("ink_top_gap"),
                            "ink_bottom_gap": cell.get("ink_bottom_gap"),
                        }
                    )
    return {
        "ok": not failures,
        "failures": failures,
        "header_top_rule": header_notes,
        "ink": ink_notes,
        "cells": cells,
        "measured": measured,
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("pdf")
    ap.add_argument("--dump", default="")
    ap.add_argument("--out", default="")
    ap.add_argument("--judge", action="store_true")
    args = ap.parse_args()
    dump = Path(args.dump) if args.dump else None
    if args.judge:
        judged = judge_pdf(Path(args.pdf), dump)
        if args.out:
            Path(args.out).write_text(json.dumps(judged, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print("ok" if judged["ok"] else "FAIL", "table-cell-pad", f"failures={len(judged['failures'])}")
        for note in judged["header_top_rule"]:
            print("header_top_rule", note)
        for fail in judged["failures"][:20]:
            print(" ", fail)
        return 0 if judged["ok"] else 1
    result = measure_pdf(Path(args.pdf), dump)
    payload = {"summary_cells": flatten_cells(result), **result}
    text = json.dumps(payload, ensure_ascii=False, indent=2)
    if args.out:
        Path(args.out).write_text(text + "\n", encoding="utf-8")
    print("pdf", result["pdf"])
    print("boxes", result["boxes"])
    print("overfull", result["overfullBoxes"])
    for ti, table in enumerate(result["tables"]):
        print(
            f"table {ti} page {table['page']} x={table['x0']:.2f}-{table['x1']:.2f} "
            f"cols={len(table['col_x'])-1} rules={table['rule_ys']} "
            f"header_top_rule={table['header_has_top_rule']} "
            f"deltas={['%.3f'%d for d in table['baseline_deltas']]} "
            f"cell={table['cell_size']}"
        )
        for ri, row in enumerate(table["rows"]):
            for cell in row["cells"]:
                if cell["empty"]:
                    print(f"  r{ri}c{cell['col']} EMPTY")
                    continue
                def fmt(v):
                    return "none" if v is None else f"{v:.3f}"
                print(
                    f"  r{ri}c{cell['col']} {cell['text']!r} "
                    f"T{fmt(cell.get('top_gap'))} B{fmt(cell.get('bottom_gap'))} "
                    f"L{fmt(cell.get('left_gap'))} R{fmt(cell.get('right_gap'))} "
                    f"inkT{fmt(cell.get('ink_top_gap'))} inkB{fmt(cell.get('ink_bottom_gap'))} "
                    f"ov={cell.get('ink_overflow_em')}"
                )
    return 0 if result["tables"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
