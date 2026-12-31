#!/usr/bin/env python3
"""Measure Bunchou PDF glyph geometry against JLREQ table cells and jlreq.cls.

The oracle reads PDF content streams (Tm/Tj/TJ) and ToUnicode maps.
pdftotext is not used for spacing or ruby positions.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import zlib
from pathlib import Path

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
ALIASES: dict[str, list[str]] = {}
BIN = ROOT / ".build" / "release" / "bunchou"
STYLE = ROOT / "examples" / "styles"
FONT = ROOT / "fonts" / "NotoSerifJP-Regular.otf"
FIXTURES = ROOT / "fixtures" / "jlreq"
CORPUS = Path(os.environ.get("JLREQ_CORPUS", "/home/atsuki/Documents/jlreq-corpus"))
INVENTORY = CORPUS / "inventory" / "inventory.json"
TABLE1 = CORPUS / "inventory" / "tables" / "table1.visual.json"

STREAM_RE = re.compile(rb"stream\r?\n(.*?)\r?\nendstream", re.S)
TM_TJ_RE = re.compile(
    r"1 0 0 1 ([\d.\-]+) ([\d.\-]+) Tm\s+(?:<([0-9A-Fa-f]+)>\s*Tj|\[(.*?)\]\s*TJ)",
    re.S,
)
TF_RE = re.compile(r"/[A-Za-z0-9]+\s+([\d.\-]+)\s+Tf")
BFCHAR_RE = re.compile(r"<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>")
MEDIABOX_RE = re.compile(rb"/MediaBox\s*\[\s*([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s*\]")
TRIMBOX_RE = re.compile(rb"/TrimBox\s*\[\s*([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s+([\d.\-]+)\s*\]")


def run(cmd: list[str], cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=cwd or ROOT, capture_output=True, text=True)


def decode_stream_data(data: bytes) -> bytes:
    try:
        return zlib.decompress(data)
    except zlib.error:
        return data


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


def pdf_objects(raw: bytes) -> dict[int, bytes]:
    objects: dict[int, bytes] = {}
    for match in re.finditer(rb"(\d+) 0 obj\n(.*?)\nendobj", raw, re.S):
        objects[int(match.group(1))] = match.group(2)
    for obj in list(objects.values()):
        if b"/Type /ObjStm" not in obj and b"/Type/ObjStm" not in obj:
            continue
        stream = object_stream(obj)
        if not stream:
            continue
        first = re.search(rb"/First\s+(\d+)", obj)
        count = re.search(rb"/N\s+(\d+)", obj)
        if not first or not count:
            continue
        header = stream[: int(first.group(1))]
        body = stream[int(first.group(1)) :]
        pairs = [int(x) for x in header.split()]
        n = int(count.group(1))
        for i in range(n):
            num = pairs[2 * i]
            start = pairs[2 * i + 1]
            end = pairs[2 * i + 3] if i + 1 < n else len(body)
            objects[num] = body[start:end]
    return objects


def object_stream(obj: bytes) -> bytes | None:
    match = re.search(rb"stream\r?\n(.*?)\r?\nendstream", obj, re.S)
    if not match:
        return None
    return decode_stream_data(match.group(1))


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


def decode_streams(pdf: Path) -> list[str]:
    raw = pdf.read_bytes()
    out: list[str] = []
    for match in STREAM_RE.finditer(raw):
        out.append(decode_stream_data(match.group(1)).decode("latin1", "replace"))
    return out


def font_advance(font: TTFont, ch: str, size: float) -> float:
    cmap = font.getBestCmap() or {}
    glyph_set = font.getGlyphSet()
    upm = font["head"].unitsPerEm
    name = cmap.get(ord(ch))
    if not name:
        return size
    return float(glyph_set[name].width) * size / upm


def parse_tj_body(body: str) -> list[tuple[str, str | float]]:
    tokens: list[tuple[str, str | float]] = []
    for hexstr, number in re.findall(r"<([0-9A-Fa-f]+)>|(-?[\d.]+)", body):
        if hexstr:
            tokens.append(("hex", hexstr))
        else:
            tokens.append(("kern", float(number)))
    return tokens


FONT_TF_RE = re.compile(r"/(F[A-Za-z0-9]+)\s+([\d.\-]+)\s+Tf")


def decode_cids(hexstr: str, cmap: dict[int, str]) -> list[str]:
    step = 4 if len(hexstr) % 4 == 0 else 2
    chars = []
    for i in range(0, len(hexstr), step):
        cid = int(hexstr[i : i + step], 16)
        chars.append(cmap.get(cid, "?"))
    return chars


def glyphs_from_pdf(pdf: Path, font: TTFont) -> tuple[list[dict], dict]:
    raw = pdf.read_bytes()
    streams = decode_streams(pdf)
    cmaps = font_cmaps(raw)
    glyphs: list[dict] = []
    page = 0
    for text in streams:
        if "BT" not in text:
            continue
        page += 1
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
                ch = "".join(chars) if chars else "?"
                glyphs.append(
                    {
                        "page": page,
                        "text": ch,
                        "x": x,
                        "y": y,
                        "size": current_size,
                    }
                )
            else:
                cx = x
                for kind, value in parse_tj_body(tm.group(4) or ""):
                    if kind == "kern":
                        cx += -float(value) * current_size / 1000.0
                        continue
                    for ch in decode_cids(str(value), cmap):
                        glyphs.append(
                            {
                                "page": page,
                                "text": ch,
                                "x": cx,
                                "y": y,
                                "size": current_size,
                            }
                        )
                        cx += font_advance(font, ch, current_size)
            pos = tm.end()
    blob = raw + b"\n".join(pdf_objects(raw).values())
    media = MEDIABOX_RE.search(blob)
    trim = TRIMBOX_RE.search(blob)
    boxes = {
        "media": [float(media.group(i)) for i in range(1, 5)] if media else None,
        "trim": [float(trim.group(i)) for i in range(1, 5)] if trim else None,
    }
    return glyphs, boxes


def load_class_map() -> tuple[dict[str, str], dict[str, list[str]]]:
    inv = json.loads(INVENTORY.read_text(encoding="utf-8"))
    mapping: dict[str, str] = {}
    # Later classes must not override earlier punctuation membership for U+0028.
    # Appendix A lists U+0028 in cl-01, cl-25, and cl-27. Keep the first hit
    # and record aliases separately.
    aliases: dict[str, list[str]] = {}
    for cls in inv["character_classes"]:
        for ch in cls.get("characters") or []:
            ucs = ch.get("ucs") or ""
            if not re.fullmatch(r"[0-9A-Fa-f]{4,6}", ucs):
                continue
            scalar = chr(int(ucs, 16))
            aliases.setdefault(scalar, []).append(cls["id"])
            mapping.setdefault(scalar, cls["id"])
    return mapping, aliases


def classify(ch: str, class_map: dict[str, str]) -> str:
    v = ord(ch)
    aliases = ALIASES.get(ch) or []
    # Appendix A lists some ASCII UCS in more than one class. The glyph column
    # shows the Japanese form. Proportional Latin in running text is cl-27.
    if ch.isascii() and ch.isalnum():
        if "cl-27" in aliases:
            return "cl-27"
        return "cl-27"
    if ch in class_map:
        preferred = class_map[ch]
        if preferred == "cl-19" and ch.isascii():
            return "cl-27"
        return preferred
    if ch.isascii():
        return "cl-27"
    if 0x3041 <= v <= 0x3096:
        return "cl-15"
    if 0x30A1 <= v <= 0x30FA or v == 0x30FC:
        return "cl-16"
    if 0x4E00 <= v <= 0x9FFF:
        return "cl-19"
    return "other"


def table1_cell(row: str, col: str) -> str:
    table = json.loads(TABLE1.read_text(encoding="utf-8"))
    for item in table["rows"]:
        if item["row"] == row:
            return item["cells"].get(col, "")
    return ""


def lines_of(glyphs: list[dict], vertical: bool) -> list[list[dict]]:
    body = [g for g in glyphs if g["text"] not in {"?", ""}]
    if not body:
        return []
    key = (lambda g: round(g["x"], 1)) if vertical else (lambda g: round(g["y"], 1))
    groups: dict[float, list[dict]] = {}
    for g in body:
        groups.setdefault(key(g), []).append(g)
    lines = []
    for _, items in sorted(groups.items(), key=lambda kv: kv[0], reverse=not vertical):
        items = sorted(items, key=(lambda g: -g["y"]) if vertical else (lambda g: g["x"]))
        lines.append(items)
    return lines


def pair_gaps(lines: list[list[dict]], vertical: bool) -> list[dict]:
    rows = []
    for li, line in enumerate(lines):
        for a, b in zip(line, line[1:]):
            size = a["size"] or 1.0
            if vertical:
                gap = (a["y"] - b["y"]) / size
            else:
                gap = (b["x"] - a["x"]) / size
            rows.append(
                {
                    "line": li,
                    "before": a["text"],
                    "after": b["text"],
                    "paint_gap_em": round(gap, 4),
                    "size": size,
                }
            )
    return rows


def line_edges(lines: list[list[dict]]) -> list[dict]:
    edges = []
    for i, line in enumerate(lines):
        if not line:
            continue
        edges.append(
            {
                "line": i,
                "start": line[0]["text"],
                "end": line[-1]["text"],
                "count": len(line),
                "start_x": line[0]["x"],
                "end_x": line[-1]["x"],
                "y": line[0]["y"],
                "size": line[0]["size"],
            }
        )
    return edges


def ruby_report(glyphs: list[dict]) -> dict:
    if not glyphs:
        return {"ruby_glyphs": 0}
    sizes = sorted({round(g["size"], 2) for g in glyphs})
    body_candidates = [g["size"] for g in glyphs if 9.0 <= g["size"] <= 12.0]
    if not body_candidates:
        return {"ruby_glyphs": 0, "sizes": sizes}
    body_size = sorted(body_candidates)[len(body_candidates) // 2]
    ruby = [g for g in glyphs if 0.35 * body_size <= g["size"] < 0.75 * body_size]
    base = [g for g in glyphs if abs(g["size"] - body_size) <= 0.4]
    body_y = sorted(b["y"] for b in base)[len(base) // 2] if base else 0.0
    ruby = [g for g in ruby if g["y"] > body_y + 2.0]
    pairs = []
    for r in ruby:
        hosts = [b for b in base if abs(b["x"] - r["x"]) < body_size * 2]
        if not hosts:
            continue
        host = min(hosts, key=lambda b: abs(b["x"] - r["x"]))
        pairs.append(
            {
                "ruby": r["text"],
                "base": host["text"],
                "dx": round(r["x"] - host["x"], 3),
                "dy": round(r["y"] - host["y"], 3),
                "ruby_size": r["size"],
                "base_size": host["size"],
            }
        )
    return {"ruby_glyphs": len(ruby), "sizes": sizes, "pairs": pairs[:40]}


def body_from_manuscript(path: Path) -> str:
    text = path.read_text(encoding="utf-8")
    if text.startswith("---"):
        parts = text.split("---", 2)
        body = parts[2] if len(parts) >= 3 else text
    else:
        body = text
    lines = []
    for line in body.splitlines():
        s = line.strip()
        if not s or s.startswith("=") or s.startswith("[^") or s.startswith("```"):
            continue
        s = re.sub(r"｜", "", s)
        s = re.sub(r"《《(.*?)》》", r"\1", s)
        s = re.sub(r"《.*?》", "", s)
        s = re.sub(r"〔.*?〕", "", s)
        s = re.sub(r"〖.*?〗", "", s)
        s = re.sub(r"\[\^.*?\]", "", s)
        lines.append(s)
    return "".join(lines)


def write_jlreq_tex(body: str, dest: Path, *, hanging: bool) -> None:
    escaped = (
        body.replace("\\", r"\textbackslash{}")
        .replace("&", r"\&")
        .replace("%", r"\%")
        .replace("#", r"\#")
        .replace("_", r"\_")
        .replace("{", r"\{")
        .replace("}", r"\}")
    )
    opts = "paper=a4,fontsize=10.5pt,jafontsize=10.5pt,line_length=43zw"
    if hanging:
        opts += ",hanging_punctuation"
    dest.write_text(
        "\n".join(
            [
                rf"\documentclass[{opts}]{{jlreq}}",
                r"\usepackage{luatexja-fontspec}",
                r"\setmainjfont{NotoSerifJP-Regular}[Path=/home/atsuki/Projects/bunchou/fonts/,Extension=.otf]",
                r"\begin{document}",
                escaped,
                r"\end{document}",
                "",
            ]
        ),
        encoding="utf-8",
    )


def typeset_bunchou(manuscript: Path, pdf: Path) -> None:
    proc = run(
        [
            str(BIN),
            str(manuscript),
            "--style-path",
            str(STYLE),
            "-o",
            str(pdf),
        ]
    )
    if proc.returncode != 0:
        raise RuntimeError(f"bunchou failed for {manuscript.name}: {proc.stderr or proc.stdout}")


def typeset_jlreq(tex: Path) -> Path:
    proc = run(
        ["lualatex", "-interaction=nonstopmode", tex.name],
        cwd=tex.parent,
    )
    pdf = tex.with_suffix(".pdf")
    if proc.returncode != 0 or not pdf.exists():
        raise RuntimeError(f"lualatex failed for {tex.name}: {proc.stdout[-2000:]}")
    return pdf


def measure_one(manuscript: Path, out_dir: Path, font: TTFont, class_map: dict[str, str]) -> dict:
    stem = manuscript.stem
    pdf = out_dir / f"{stem}.pdf"
    typeset_bunchou(manuscript, pdf)
    glyphs, boxes = glyphs_from_pdf(pdf, font)
    vertical = "tatechuyoko" in stem
    lines = lines_of(glyphs, vertical=vertical)
    report = {
        "manuscript": str(manuscript.relative_to(ROOT)),
        "pdf": str(pdf),
        "boxes": boxes,
        "glyph_count": len(glyphs),
        "lines": line_edges(lines),
        "pairs": pair_gaps(lines, vertical=vertical),
        "ruby": ruby_report(glyphs),
    }
    body = body_from_manuscript(manuscript)
    jlreq_ok = bool(body) and not vertical and stem not in {"furniture", "heading-note"}
    if jlreq_ok:
        tex_dir = out_dir / "jlreq" / stem
        tex_dir.mkdir(parents=True, exist_ok=True)
        tex = tex_dir / "main.tex"
        hanging = stem == "hang-candidate"
        write_jlreq_tex(body, tex, hanging=hanging)
        try:
            jpdf = typeset_jlreq(tex)
            jglyphs, jboxes = glyphs_from_pdf(jpdf, font)
            jlines = lines_of(jglyphs, vertical=False)
            report["jlreq"] = {
                "pdf": str(jpdf),
                "boxes": jboxes,
                "glyph_count": len(jglyphs),
                "lines": line_edges(jlines),
                "pairs": pair_gaps(jlines, vertical=False),
                "ruby": ruby_report(jglyphs),
            }
        except Exception as exc:  # noqa: BLE001
            report["jlreq"] = {"error": str(exc)}
    # Attach table-1 expected cells for adjacent classes.
    aliases = ALIASES
    annotated = []
    for pair in report["pairs"]:
        before = pair["before"][-1]
        after = pair["after"][0]
        row = classify(before, class_map)
        col = classify(after, class_map)
        annotated.append(
            {
                **pair,
                "before_class": row,
                "after_class": col,
                "table1": table1_cell(row, col) if row.startswith("cl-") and col.startswith("cl-") else "",
                "before_aliases": aliases.get(before, []),
                "after_aliases": aliases.get(after, []),
            }
        )
    report["pairs"] = annotated
    return report


def representative_checks(reports: dict[str, dict]) -> list[dict]:
    checks = []

    def find_pair(stem: str, before: str, after: str, engine: str = "pairs") -> dict | None:
        block = reports[stem] if engine == "pairs" else reports[stem].get("jlreq") or {}
        for pair in block.get("pairs") or []:
            if pair.get("size", 0) > 12:
                continue
            if pair["before"].endswith(before) and pair["after"].startswith(after):
                return pair
        return None

    targets = [
        ("spacing-pairs", "字", "漢", 1.0, "solid ideograph pair"),
        ("spacing-pairs", "字", "「", 1.0, "cell-t1-cl-19-cl-01 paint gap with half-em aki and open offset"),
        ("spacing-pairs", "」", "漢", 1.0, "cell-t1-cl-02-cl-19"),
        ("spacing-pairs", "」", "「", 0.5, "cell-t1-cl-02-cl-01"),
        ("spacing-pairs", "「", "「", 0.5, "cell-t1-cl-01-cl-01 solid half-em frames"),
        ("spacing-pairs", "。", "漢", 1.0, "cell-t1-cl-06-cl-19"),
        ("spacing-pairs", "、", "漢", 1.0, "cell-t1-cl-07-cl-19"),
        ("spacing-pairs", "・", "漢", 1.0, "cell-t1-cl-05-cl-19"),
        ("spacing-pairs", "字", "L", None, "cell-t1-cl-19-cl-27 waou"),
        ("paren-fullwidth", "字", "（", 1.0, "U+FF08 currently treated as cl-01"),
        ("paren-ascii", "字", "(", 1.0, "Appendix A U+0028 as cl-01"),
    ]
    for stem, before, after, expected, label in targets:
        pair = find_pair(stem, before, after)
        jpair = find_pair(stem, before, after, engine="jlreq")
        observed = None if pair is None else pair["paint_gap_em"]
        jlreq_gap = None if jpair is None else jpair["paint_gap_em"]
        status = "missing"
        if observed is not None and expected is not None:
            status = "match" if abs(observed - expected) <= 0.08 else "gap"
        elif observed is not None:
            status = "observed"
        checks.append(
            {
                "id": label,
                "manuscript": stem,
                "before": before,
                "after": after,
                "expected_paint_gap_em": expected,
                "bunchou_paint_gap_em": observed,
                "jlreq_paint_gap_em": jlreq_gap,
                "status": status,
            }
        )
    # Line-head / kinsoku
    for stem, forbidden_start, label in [
        ("kinsoku-period", "。", "table1 line-head cl-06"),
        ("kinsoku-comma", "、", "table1 line-head cl-07"),
    ]:
        lines = [ln for ln in reports[stem]["lines"] if ln.get("size", 0) <= 12]
        starts = [ln["start"] for ln in lines]
        checks.append(
            {
                "id": label,
                "manuscript": stem,
                "line_starts": starts,
                "forbidden_start": forbidden_start,
                "status": "gap" if forbidden_start in starts[1:] else "match",
            }
        )
    open_lines = [ln for ln in reports["line-head-open"]["lines"] if ln.get("size", 0) <= 12]
    kihon_lines = [ln for ln in reports["kihon-hanmen"]["lines"] if ln.get("size", 0) <= 12]
    body_origin = kihon_lines[1]["start_x"] if len(kihon_lines) >= 2 else None
    open_start = next((ln for ln in open_lines[1:] if ln["start"] == "「"), None)
    paint_shift = None
    if open_start is not None and body_origin is not None:
        paint_shift = round((open_start["start_x"] - body_origin) / open_start["size"], 4)
    checks.append(
        {
            "id": "table1 line-head cl-01 note 17",
            "manuscript": "line-head-open",
            "line_starts": [ln["start"] for ln in open_lines],
            "open_start_x": None if open_start is None else open_start["start_x"],
            "body_origin_x": body_origin,
            "paint_shift_em": paint_shift,
            "status": "match" if paint_shift is not None and abs(paint_shift + 0.5) <= 0.08 else "gap",
        }
    )
    jukugo = reports["ruby-jukugo-short"].get("ruby") or {}
    hang_pairs = [
        p for p in jukugo.get("pairs") or []
        if p.get("ruby") in {"ひ", "う", "り", "く"} and p.get("dy", 0) > 2
    ]
    checks.append(
        {
            "id": "fig2_3_25 jukugo hang",
            "manuscript": "ruby-jukugo-short",
            "hang_pairs": hang_pairs,
            "status": "match" if any(abs(p.get("dx", 0)) >= 2.0 for p in hang_pairs) else "gap",
        }
    )
    for stem, forbidden_end, label in [
        ("line-end-open", "「", "table1 line-end cl-01"),
        ("line-end-close", "」", "table1 line-end cl-02 note 2"),
    ]:
        lines = [ln for ln in reports[stem]["lines"] if ln.get("size", 0) <= 12]
        ends = [ln["end"] for ln in lines]
        status = "match"
        if stem == "line-end-open":
            status = "gap" if forbidden_end in ends[:-1] else "match"
        checks.append(
            {
                "id": label,
                "manuscript": stem,
                "line_ends": ends,
                "forbidden_end": forbidden_end if stem == "line-end-open" else None,
                "status": status if stem == "line-end-open" else "observed",
            }
        )
    kihon = [ln for ln in reports["kihon-hanmen"]["lines"] if ln.get("size", 0) <= 12]
    if len(kihon) >= 2:
        checks.append(
            {
                "id": "kihon-hanmen first-line indent",
                "manuscript": "kihon-hanmen",
                "first_start_x": kihon[0]["start_x"],
                "second_start_x": kihon[1]["start_x"],
                "first_count": kihon[0]["count"],
                "second_count": kihon[1]["count"],
                "indent_em": round((kihon[0]["start_x"] - kihon[1]["start_x"]) / kihon[0]["size"], 4),
                "status": "gap" if abs(kihon[0]["start_x"] - kihon[1]["start_x"]) < 1.0 else "match",
            }
        )
    hang_lines = [ln for ln in reports["hang-candidate"]["lines"] if ln.get("size", 0) <= 12]
    checks.append(
        {
            "id": "hanging punctuation line-end comma",
            "manuscript": "hang-candidate",
            "line_ends": [ln["end"] for ln in hang_lines],
            "jlreq_line_ends": [
                ln["end"]
                for ln in (reports["hang-candidate"].get("jlreq") or {}).get("lines") or []
                if ln.get("size", 0) <= 12
            ],
            "status": "observed",
        }
    )
    return checks


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=str(ROOT / ".audit" / "jlreq-baseline"))
    parser.add_argument("--skip-build", action="store_true")
    args = parser.parse_args()
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    if not args.skip_build or not BIN.exists():
        proc = run(["swift", "build", "-c", "release"])
        if proc.returncode != 0:
            sys.stderr.write(proc.stderr)
            return 1
    font = TTFont(str(FONT))
    class_map, aliases = load_class_map()
    ALIASES.update(aliases)
    reports: dict[str, dict] = {}
    for manuscript in sorted(FIXTURES.glob("*.bch")):
        print(f"measure {manuscript.name}", flush=True)
        reports[manuscript.stem] = measure_one(manuscript, out_dir, font, class_map)
    checks = representative_checks(reports)
    payload = {
        "corpus": str(CORPUS),
        "edition": "NOTE-jlreq-20200811",
        "reports": reports,
        "checks": checks,
    }
    (out_dir / "measure.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({"checks": checks}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
