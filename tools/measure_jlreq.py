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
CORPUS = Path(os.environ.get("JLREQ_CORPUS", str(Path.home() / "Documents" / "jlreq-corpus")))
INVENTORY = CORPUS / "inventory" / "inventory.json"
TABLE1 = CORPUS / "inventory" / "tables" / "table1.visual.json"
MEASURE_DATA = ROOT / "tools" / "jlreq_measure_data.json"
TABLE1_CACHE: dict | None = None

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


def load_measure_data() -> dict:
    if INVENTORY.exists() and TABLE1.exists():
        inv = json.loads(INVENTORY.read_text(encoding="utf-8"))
        mapping: dict[str, str] = {}
        aliases: dict[str, list[str]] = {}
        for cls in inv["character_classes"]:
            for ch in cls.get("characters") or []:
                ucs = ch.get("ucs") or ""
                if not re.fullmatch(r"[0-9A-Fa-f]{4,6}", ucs):
                    continue
                scalar = chr(int(ucs, 16))
                aliases.setdefault(scalar, []).append(cls["id"])
                mapping.setdefault(scalar, cls["id"])
        return {
            "source": str(CORPUS),
            "class_map": mapping,
            "aliases": aliases,
            "table1": json.loads(TABLE1.read_text(encoding="utf-8")),
        }
    if not MEASURE_DATA.exists():
        raise SystemExit(
            "JLREQ measure data missing: need the local corpus or tools/jlreq_measure_data.json"
        )
    data = json.loads(MEASURE_DATA.read_text(encoding="utf-8"))
    data["source"] = str(MEASURE_DATA)
    return data


def load_class_map() -> tuple[dict[str, str], dict[str, list[str]]]:
    data = load_measure_data()
    return data["class_map"], data["aliases"]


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
    global TABLE1_CACHE
    if TABLE1_CACHE is None:
        TABLE1_CACHE = load_measure_data()["table1"]
    for item in TABLE1_CACHE["rows"]:
        if item["row"] == row:
            return item["cells"].get(col, "")
    return ""


def lines_of(glyphs: list[dict], vertical: bool) -> list[list[dict]]:
    body = [g for g in glyphs if g["text"] not in {"?", ""}]
    if not body:
        return []
    if vertical:
        lines = []
        by_page: dict[int, list[dict]] = {}
        for g in body:
            by_page.setdefault(g.get("page", 1), []).append(g)
        for page in sorted(by_page):
            clusters: list[list[dict]] = []
            for g in sorted(by_page[page], key=lambda item: item["x"]):
                if clusters and abs(g["x"] - clusters[-1][0]["x"]) <= 4.0:
                    clusters[-1].append(g)
                else:
                    clusters.append([g])
            for cluster in clusters:
                lines.append(sorted(cluster, key=lambda item: -item["y"]))
        return lines
    groups: dict[tuple, list[dict]] = {}
    for g in body:
        groups.setdefault((g.get("page", 1), -round(g["y"], 1)), []).append(g)
    lines = []
    for _, items in sorted(groups.items()):
        lines.append(sorted(items, key=lambda g: g["x"]))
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
                "page": line[0].get("page", 1),
                "start": line[0]["text"],
                "end": line[-1]["text"],
                "count": len(line),
                "start_x": line[0]["x"],
                "end_x": line[-1]["x"],
                "y": line[0]["y"],
                "size": line[0]["size"],
                "text": "".join(g["text"] for g in line),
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
    ruby = [
        g
        for g in ruby
        if any(abs(b["x"] - g["x"]) < body_size * 2 and g["y"] > b["y"] + 2.0 for b in base)
    ]
    pairs = []
    for r in ruby:
        hosts = [
            b
            for b in base
            if abs(b["x"] - r["x"]) < body_size * 2 and r["y"] > b["y"] + 2.0
        ]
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
    vertical = "tatechuyoko" in stem or stem.startswith("vertical-")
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
    skip_tex = os.environ.get("JLREQ_SKIP_TEX") == "1" or stem in {
        "furniture",
        "heading-note",
        "class-exemplars",
        "table1-pairs",
        "table2-breaks",
    }
    jlreq_ok = bool(body) and not vertical and not skip_tex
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


def representative_checks(reports: dict[str, dict], font: TTFont) -> list[dict]:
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
        ("spacing-pairs", "」", "」", 0.5, "requirement-p0446 close close solid"),
        ("spacing-pairs", "」", "・", 0.5, "requirement-p0448 close middle quarter"),
        ("spacing-pairs", "・", "「", 0.5, "requirement-p0450 middle open quarter"),
        ("kinsoku-hyphen", "漢", "‐", 1.0, "requirement-p0472 hyphen solid"),
        ("hyphen-aki", "‐", "漢", 0.25, "requirement-p0472 hyphen quarter width"),
        ("hyphen-aki", "‐", "「", 0.25, "requirement-p0472 hyphen open half aki"),
        ("hyphen-aki", "‐", "・", 0.25, "requirement-p0472 hyphen middle quarter aki"),
        ("hyphen-aki", "–", "漢", 0.5, "requirement-p0472 en dash half width"),
        ("hyphen-aki", "゠", "漢", 0.5, "requirement-p0472 double hyphen half width"),
        ("hyphen-aki", "〜", "漢", 1.0, "requirement-p0472 wave dash full width"),
        ("divide-width", "？", "漢", 1.0, "requirement-p0462 divide fullwidth"),
        ("divide-width", "字", "！", 1.0, "requirement-p0462 divide before solid"),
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
        checks.append(kinsoku_line_head_check(reports, stem, forbidden_start, label))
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
    checks.append(
        {
            "id": "requirement-p0456 wrap opening bracket tentsuki",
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
    checks.extend(corpus_closure_checks(reports, font))
    return checks


def body_lines(report: dict) -> list[dict]:
    return [ln for ln in report.get("lines") or [] if 9.0 <= ln.get("size", 0) <= 12.0]


def kinsoku_line_head_check(reports: dict[str, dict], stem: str, forbidden: str, label: str) -> dict:
    lines = body_lines(reports[stem])
    starts = [ln["start"] for ln in lines]
    wrapped = len(lines) >= 2
    pulled = wrapped and lines[0]["end"] != forbidden and forbidden not in starts[1:]
    return {
        "id": label,
        "manuscript": stem,
        "line_starts": starts,
        "line_ends": [ln["end"] for ln in lines],
        "forbidden_start": forbidden,
        "status": "match" if pulled else "gap",
    }


def box_em_for(ch: str) -> float:
    if ch in "「」『』（）()〔〕［］、。，．・":
        return 0.5
    if ch == "‐":
        return 0.25
    if ch in "–゠":
        return 0.5
    return 1.0


def line_end_leftover_em(report: dict, line_idx: int, measure_em: float = 43.0) -> float | None:
    lines = body_lines(report)
    if line_idx >= len(lines):
        return None
    ln = lines[line_idx]
    unindented = next((row for row in lines if abs(row["start_x"] - min(r["start_x"] for r in lines)) < 0.2), lines[0])
    body_left = unindented["start_x"]
    size = ln["size"]
    right_edge = body_left + measure_em * size
    end_box = box_em_for(ln["end"]) * size
    return round((right_edge - ln["end_x"] - end_box) / size, 4)


def solid_pair_gaps(report: dict) -> list[float]:
    gaps = []
    for pair in report.get("pairs") or []:
        if pair.get("size", 0) < 9 or pair.get("size", 0) > 12:
            continue
        if pair["before"] == "漢" and pair["after"] == "漢":
            gaps.append(pair["paint_gap_em"])
    return gaps


def corpus_closure_checks(reports: dict[str, dict], font: TTFont) -> list[dict]:
    out: list[dict] = []

    kihon = body_lines(reports["kihon-hanmen"])
    if len(kihon) >= 2:
        dy = round(kihon[0]["y"] - kihon[1]["y"], 2)
        out.append(
            {
                "id": "layout-p0290 line positions",
                "manuscript": "kihon-hanmen",
                "line_height_pt": dy,
                "expected_pt": 16.5,
                "status": "match" if abs(dy - 16.5) <= 0.25 else "gap",
            }
        )
        gaps = solid_pair_gaps(reports["kihon-hanmen"])
        out.append(
            {
                "id": "layout-p0300 solid character positions",
                "manuscript": "kihon-hanmen",
                "solid_gaps_em": gaps[:8],
                "status": "match" if gaps and all(abs(g - 1.0) <= 0.08 for g in gaps) else "gap",
            }
        )
    if len(kihon) >= 2:
        out.append(
            {
                "id": "layout-p0228 integer line length",
                "manuscript": "kihon-hanmen",
                "first_line_glyphs": kihon[0]["count"],
                "body_line_glyphs": kihon[1]["count"],
                "expected_body_em": 43,
                "status": "match"
                if kihon[1]["count"] == 43 and kihon[0]["count"] == 42
                else "gap",
            }
        )
        out.append(
            {
                "id": "requirement-p0528 filled line measure",
                "manuscript": "kihon-hanmen",
                "body_measure_em": 43,
                "status": "match" if kihon[1]["count"] == 43 else "gap",
            }
        )

    justify = body_lines(reports.get("justify-adjust", {}))
    if justify:
        body_origin = min(ln["start_x"] for ln in justify)
        size = justify[0]["size"]
        fill_target = body_origin + 43 * size
        last_box = box_em_for(justify[0]["end"]) * size
        slack = round((fill_target - justify[0]["end_x"] - last_box) / size, 4)
        out.append(
            {
                "id": "requirement-p0528 justify filled measure",
                "manuscript": "justify-adjust",
                "first_line_end_x": justify[0]["end_x"],
                "fill_slack_em": slack,
                "status": "match" if abs(slack) <= 0.15 else "gap",
            }
        )
        last = justify[-1]
        last_box_end = last["end_x"] + box_em_for(last["end"]) * size
        last_short = last_box_end < fill_target - size
        last_flush = abs(last["start_x"] - body_origin) <= 0.4
        last_solid = [
            pair["paint_gap_em"]
            for pair in reports.get("justify-adjust", {}).get("pairs") or []
            if pair.get("line") == last.get("line")
            and pair.get("size", 0) >= 9
            and pair.get("size", 0) <= 12
            and pair["before"] in "漢字"
            and pair["after"] in "漢字"
        ]
        out.append(
            {
                "id": "requirement-p0842 last line stays solid",
                "manuscript": "justify-adjust",
                "line_count": len(justify),
                "first_fill_slack_em": slack,
                "last_start_x": last["start_x"],
                "body_origin_x": body_origin,
                "last_end_edge": last_box_end,
                "fill_target": fill_target,
                "last_solid_gaps_em": last_solid[:8],
                "status": "match"
                if len(justify) >= 2
                and abs(slack) <= 0.15
                and last_flush
                and last_short
                and last_solid
                and all(abs(g - 1.0) <= 0.08 for g in last_solid)
                else "gap",
            }
        )

    solid = solid_pair_gaps(reports["kihon-hanmen"])
    out.append(
        {
            "id": "requirement-p0106 solid setting",
            "manuscript": "kihon-hanmen",
            "solid_gaps_em": solid[:8],
            "status": "match" if solid and all(abs(g - 1.0) <= 0.08 for g in solid) else "gap",
        }
    )

    for stem, forbidden, label in [
        ("kinsoku-close", "」", "requirement-p0474 line-head cl-02"),
        ("kinsoku-hyphen", "‐", "requirement-p0474 line-head cl-03"),
        ("kinsoku-divide", "！", "requirement-p0474 line-head cl-04"),
        ("kinsoku-middle", "・", "requirement-p0474 line-head cl-05"),
        ("kinsoku-iteration", "々", "requirement-p0474 line-head cl-09"),
        ("kinsoku-prolonged", "ー", "requirement-p0474 line-head cl-10"),
        ("kinsoku-smallkana", "ぁ", "requirement-p0474 line-head cl-11"),
        ("kinsoku-warichu-close", "〕", "requirement-p0474 line-head cl-29"),
    ]:
        if stem in reports:
            out.append(kinsoku_line_head_check(reports, stem, forbidden, label))

    leftover = line_end_leftover_em(reports["line-end-close"], 0)
    out.append(
        {
            "id": "requirement-p0478 line-end cl-02 leftover",
            "manuscript": "line-end-close",
            "leftover_em": leftover,
            "status": "match"
            if leftover is not None and (leftover <= 0.08 or abs(leftover - 0.5) <= 0.08)
            else "gap",
        }
    )

    warichu_body = body_lines(reports["warichu"])
    warichu_ys = {round(ln["y"], 1) for ln in reports["warichu"]["lines"] if ln.get("size", 0) <= 6}
    body_y = warichu_body[-1]["y"] if warichu_body else 0.0
    warichu_on_body_line = bool(warichu_ys) and min(
        abs(y - body_y) for y in warichu_ys
    ) < 2.0
    out.append(
        {
            "id": "requirement-p0476 line-end cl-28 warichu unit",
            "manuscript": "warichu",
            "warichu_row_ys": sorted(warichu_ys),
            "warichu_rows": len(warichu_ys),
            "warichu_on_body_line": warichu_on_body_line,
            "status": "match" if len(warichu_ys) == 2 and warichu_on_body_line else "gap",
        }
    )

    if "warichu-break" in reports:
        wb = reports["warichu-break"]
        half = [ln for ln in wb["lines"] if 4.0 <= ln.get("size", 0) <= 6.0]
        body = body_lines(wb)
        pages = {ln.get("page", 1) for ln in half}
        ys = sorted({round(ln["y"], 1) for ln in half})
        same_body = bool(half) and bool(body) and min(abs(ln["y"] - body[0]["y"]) for ln in half) < 8.0
        out.append(
            {
                "id": "requirement-p0480 warichu does not split",
                "manuscript": "warichu-break",
                "warichu_pages": sorted(pages),
                "warichu_row_ys": ys,
                "status": "match" if len(pages) == 1 and len(ys) == 2 and same_body else "gap",
            }
        )

    if "unbreakable-digits" in reports:
        digit_lines: dict[int, set[str]] = {}
        for pair in reports["unbreakable-digits"]["pairs"]:
            if not pair["before"].isdigit() and not pair["after"].isdigit():
                continue
            digit_lines.setdefault(pair["line"], set()).update(
                {c for c in (pair["before"], pair["after"]) if c.isdigit()}
            )
        seq_line = next(
            (
                li
                for li, chars in digit_lines.items()
                if {"1", "2", "3", "4", "5"}.issubset(chars)
            ),
            None,
        )
        digit_line_ids = sorted(
            {
                pair["line"]
                for pair in reports["unbreakable-digits"]["pairs"]
                if pair["before"].isdigit() or pair["after"].isdigit()
            }
        )
        out.append(
            {
                "id": "requirement-p0906 digits do not split",
                "manuscript": "unbreakable-digits",
                "sequence_line": seq_line,
                "digit_lines": digit_line_ids,
                "status": "match" if seq_line is not None and len(digit_line_ids) == 1 else "gap",
            }
        )

    if "unbreakable-latin" in reports:
        latin_starts = [
            ln["start"]
            for ln in body_lines(reports["unbreakable-latin"])[1:]
            if ln["start"].isascii() and ln["start"].isalpha()
        ]
        latin_line = next(
            (
                ln
                for ln in body_lines(reports["unbreakable-latin"])
                if "t" in (ln["start"] + ln["end"]) or ln["start"].isascii()
            ),
            None,
        )
        word_together = False
        pairs = reports["unbreakable-latin"].get("pairs") or []
        letters = []
        for pair in pairs:
            if pair.get("size", 99) > 12:
                continue
            if pair["before"].isascii() and pair["before"].isalpha():
                letters.append((pair["line"], pair["before"]))
            if pair["after"].isascii() and pair["after"].isalpha():
                letters.append((pair["line"], pair["after"]))
        if letters:
            word_together = len({line for line, _ in letters}) == 1
        latin_line_ids = sorted({line for line, _ in letters})
        out.append(
            {
                "id": "requirement-p0562 latin word does not split",
                "manuscript": "unbreakable-latin",
                "latin_lines": latin_line_ids,
                "continuation_latin_starts": latin_starts,
                "status": "match" if word_together and len(latin_line_ids) == 1 else "gap",
            }
        )

    mono_stem = "ruby-mono-break" if "ruby-mono-break" in reports else "ruby-mono"
    mono_body = body_lines(reports[mono_stem])
    mono_ruby = (reports[mono_stem].get("ruby") or {}).get("pairs") or []
    ruby_on_base = any(p.get("base") == "漢" and p.get("dy", 0) > 2 for p in mono_ruby)
    continuation_starts_ruby = any(
        ln["start"] in {"か", "ん"} for ln in mono_body[1:]
    )
    out.append(
        {
            "id": "requirement-p0650 mono ruby does not split",
            "manuscript": mono_stem,
            "ruby_pairs": mono_ruby[:4],
            "body_starts": [ln["start"] for ln in mono_body],
            "status": "match"
            if len(mono_body) >= 2 and ruby_on_base and not continuation_starts_ruby
            else "gap",
        }
    )

    group_stem = "ruby-group-break" if "ruby-group-break" in reports else "ruby-group"
    group_body = body_lines(reports[group_stem])
    ruby_pairs = (reports[group_stem].get("ruby") or {}).get("pairs") or []
    bases = [p["base"] for p in ruby_pairs]
    ji_on_next = any(ln["start"] == "字" for ln in group_body[1:])
    group_gaps = []
    han_ji = [
        p["paint_gap_em"]
        for p in reports[group_stem].get("pairs") or []
        if p.get("size", 0) >= 9 and p["before"] == "漢" and p["after"] == "字"
    ]
    if han_ji:
        group_gaps = han_ji
    else:
        # Copyable ruby ToUnicode can sit between the bases; use body origins.
        glyphs, _ = glyphs_from_pdf(Path(reports[group_stem]["pdf"]), font)
        body_bases = [g for g in glyphs if g["size"] >= 9 and g["text"] in {"漢", "字"}]
        for a, b in zip(body_bases, body_bases[1:]):
            if a["text"] == "漢" and b["text"] == "字" and abs(a["y"] - b["y"]) < 0.4:
                group_gaps.append(round((b["x"] - a["x"]) / a["size"], 4))
    group_together = (
        len(group_body) >= 2
        and not ji_on_next
        and any("漢字" in (ln.get("text") or "") or (
            "漢" in (ln.get("text") or "") and "字" in (ln.get("text") or "")
        ) for ln in group_body)
    )
    out.append(
        {
            "id": "requirement-p0658 group ruby does not split",
            "manuscript": group_stem,
            "ruby_bases": bases,
            "body_starts": [ln["start"] for ln in group_body],
            "body_ends": [ln["end"] for ln in group_body],
            "internal_gaps_em": group_gaps,
            "status": "match"
            if group_together and group_gaps and all(abs(g - 1.0) <= 0.08 for g in group_gaps)
            else "gap",
        }
    )

    mw = reports.get("mixed-western", {})
    latin_gaps = [
        p["paint_gap_em"]
        for p in mw.get("pairs") or []
        if 9 <= p.get("size", 0) <= 12
        and p.get("before", "").isascii()
        and p.get("after", "").isascii()
        and p["before"].isalpha()
        and p["after"].isalpha()
    ]
    out.append(
        {
            "id": "requirement-p0546 proportional Latin",
            "manuscript": "mixed-western",
            "latin_gaps_em": latin_gaps,
            "status": "match" if latin_gaps and all(g < 0.9 for g in latin_gaps) else "gap",
        }
    )

    ruby_mono = reports.get("ruby-mono", {}).get("ruby") or {}
    pairs = ruby_mono.get("pairs") or []
    size_ratio = None
    dy = None
    if pairs:
        size_ratio = round(pairs[0]["ruby_size"] / pairs[0]["base_size"], 4)
        dy = pairs[0]["dy"]
    out.append(
        {
            "id": "requirement-p0616 ruby half size",
            "manuscript": "ruby-mono",
            "size_ratio": size_ratio,
            "status": "match" if size_ratio is not None and abs(size_ratio - 0.5) <= 0.06 else "gap",
        }
    )
    out.append(
        {
            "id": "requirement-p0622 ruby above base horizontal",
            "manuscript": "ruby-mono",
            "ruby_dy": dy,
            "status": "match" if dy is not None and dy > 2.0 else "gap",
        }
    )
    dx = pairs[0]["dx"] if pairs else None
    out.append(
        {
            "id": "requirement-p0630 mono ruby centered",
            "manuscript": "ruby-mono",
            "ruby_dx": dx,
            "status": "match" if dx is not None and abs(dx) <= 4.0 else "gap",
        }
    )

    for stem in ("ruby-jukugo-short", "ruby-jukugo-long"):
        if stem not in reports:
            continue
        pdf = Path(reports[stem]["pdf"])
        glyphs, _ = glyphs_from_pdf(pdf, font)
        body = sorted(
            [g for g in glyphs if g["size"] >= 9.0 and g["size"] <= 12.0 and not g["text"].isascii()],
            key=lambda g: g["x"],
        )
        rubies = [g for g in glyphs if 4.0 <= g["size"] <= 7.0]
        spill = False
        if body and rubies:
            for base in body:
                if not (0x4E00 <= ord(base["text"]) <= 0x9FFF):
                    continue
                has_ruby = any(abs(r["x"] - base["x"]) < base["size"] * 0.6 for r in rubies)
                if has_ruby:
                    continue
                b_left = base["x"] - 0.5
                b_right = base["x"] + base["size"] + 0.5
                for r in rubies:
                    r_right = r["x"] + font_advance(font, r["text"], r["size"])
                    if r["x"] < b_right and r_right > b_left:
                        spill = True
                        break
        out.append(
            {
                "id": f"requirement-p0670 ruby hang limit ({stem})",
                "manuscript": stem,
                "ruby_spills_unmarked_kanji": spill,
                "status": "match" if not spill else "gap",
            }
        )

    if "ruby-hang-punct" in reports:
        pdf = Path(reports["ruby-hang-punct"]["pdf"])
        glyphs, _ = glyphs_from_pdf(pdf, font)
        body = [g for g in glyphs if 9.0 <= g["size"] <= 12.0]
        rubies = [g for g in glyphs if 4.0 <= g["size"] <= 7.0]
        open_bracket = next((g for g in body if g["text"] == "「"), None)
        close = next((g for g in body if g["text"] == "」"), None)
        ruby_left = min((r["x"] for r in rubies), default=None)
        ruby_right = None
        if rubies:
            ruby_right = max(r["x"] + font_advance(font, r["text"], r["size"]) for r in rubies)
        close_box_end = None if close is None else close["x"] + close["size"] * 0.5
        entered_close_aki = (
            ruby_right is not None and close_box_end is not None and ruby_right > close_box_end + 0.4
        )
        entered_open_aki = (
            ruby_left is not None and open_bracket is not None and ruby_left < open_bracket["x"] - 0.4
        )
        out.append(
            {
                "id": "requirement-p0680 ruby does not hang into aki",
                "manuscript": "ruby-hang-punct",
                "ruby_left": ruby_left,
                "ruby_right": ruby_right,
                "open_x": None if open_bracket is None else open_bracket["x"],
                "close_x": None if close is None else close["x"],
                "close_box_end": close_box_end,
                "entered_open_aki": entered_open_aki,
                "entered_close_aki": entered_close_aki,
                "status": "match"
                if open_bracket is not None
                and close is not None
                and ruby_left is not None
                and ruby_right is not None
                and not entered_open_aki
                and not entered_close_aki
                else "gap",
            }
        )

    hn = body_lines(reports["heading-note"])
    after_heading = next((ln for ln in hn if ln["start"] == "本"), None)
    flush_line = next((ln for ln in hn if ln["start"] == "続"), None)
    origin = flush_line["start_x"] if flush_line else None
    out.append(
        {
            "id": "requirement-p0736 flush after heading",
            "manuscript": "heading-note",
            "body_after_heading_x": None if after_heading is None else after_heading["start_x"],
            "continuation_x": origin,
            "status": "match"
            if after_heading and flush_line and abs(after_heading["start_x"] - flush_line["start_x"]) < 0.5
            else "gap",
        }
    )

    furn_lines = [
        ln
        for ln in reports.get("furniture", {}).get("lines") or []
        if 8.7 <= ln.get("size", 0) <= 9.0 and "測定柱" in (ln.get("text") or "")
    ]
    by_page: dict[int, dict] = {}
    for ln in furn_lines:
        by_page.setdefault(ln.get("page", 1), ln)
    pages = sorted(p for p in by_page if p >= 2)
    same = False
    folio_same = False
    folio_by_page: dict[int, dict] = {}
    for ln in reports.get("furniture", {}).get("lines") or []:
        text = ln.get("text") or ln.get("start") or ""
        if ln.get("size", 0) <= 9 and text in {"i", "ii", "iii", "1", "2", "3"}:
            folio_by_page.setdefault(ln.get("page", 1), ln)
    body_folios = sorted(p for p in folio_by_page if p >= 2)
    if len(pages) >= 2:
        a, b = by_page[pages[0]], by_page[pages[1]]
        same = abs(a["start_x"] - b["start_x"]) <= 0.4 and abs(a["y"] - b["y"]) <= 0.4
    if len(body_folios) >= 2:
        fa, fb = folio_by_page[body_folios[0]], folio_by_page[body_folios[1]]
        ca = (fa["start_x"] + fa["end_x"]) / 2
        cb = (fb["start_x"] + fb["end_x"]) / 2
        folio_same = abs(fa["y"] - fb["y"]) <= 0.4 and abs(ca - cb) <= 2.0
        same = same and folio_same
    out.append(
        {
            "id": "requirement-p0334 running head folio position",
            "manuscript": "furniture",
            "band_pages": pages,
            "band_positions": [
                {"page": p, "x": by_page[p]["start_x"], "y": by_page[p]["y"]} for p in pages
            ],
            "folio_pages": body_folios,
            "status": "match" if same else "gap",
        }
    )
    folio_lines = [
        ln
        for ln in reports.get("furniture", {}).get("lines") or []
        if (ln.get("text") or ln.get("start") or "") in {"i", "ii", "iii", "1", "2", "3"}
        and ln.get("size", 0) <= 12
    ]
    folio_pages = sorted({ln.get("page", 1) for ln in folio_lines})
    out.append(
        {
            "id": "requirement-p0374 folio on pages",
            "manuscript": "furniture",
            "folio_pages": folio_pages,
            "folio_starts": [ln.get("text") or ln["start"] for ln in folio_lines],
            "status": "match" if len(folio_pages) >= 2 else "gap",
        }
    )
    out.append(
        {
            "id": "requirement-p0358 running head on pages",
            "manuscript": "furniture",
            "band_pages": pages,
            "status": "match" if len(pages) >= 2 else "gap",
        }
    )
    head_texts = [by_page[p].get("text") or "" for p in pages]
    out.append(
        {
            "id": "requirement-p0348 running head content",
            "manuscript": "furniture",
            "running_heads": head_texts,
            "status": "match" if pages and all("測定柱" in t for t in head_texts) else "gap",
        }
    )
    horizontal = pages and all(abs(by_page[p]["y"] - by_page[pages[0]]["y"]) <= 0.4 for p in pages)
    out.append(
        {
            "id": "requirement-p0356 running head direction",
            "manuscript": "furniture",
            "band_pages": pages,
            "status": "match" if horizontal else "gap",
        }
    )

    kihon_body = body_lines(reports["kihon-hanmen"])
    if kihon_body:
        origin = min(ln["start_x"] for ln in kihon_body)
        size = kihon_body[0]["size"]
        measure_right = origin + 43 * size
        measure_mid = (origin + measure_right) / 2
        if "align-center" in reports:
            line = next((ln for ln in body_lines(reports["align-center"]) if "企" in (ln.get("text") or "")), None)
            mid = None
            if line:
                mid = (line["start_x"] + line["end_x"] + size) / 2
            out.append(
                {
                    "id": "requirement-p0746 center align",
                    "manuscript": "align-center",
                    "line_mid_x": mid,
                    "measure_mid_x": measure_mid,
                    "status": "match" if mid is not None and abs(mid - measure_mid) <= 1.0 else "gap",
                }
            )
        if "align-end" in reports:
            line = next((ln for ln in body_lines(reports["align-end"]) if "企" in (ln.get("text") or "")), None)
            end_edge = None if line is None else line["end_x"] + size
            out.append(
                {
                    "id": "requirement-p0750 end align",
                    "manuscript": "align-end",
                    "line_end_edge": end_edge,
                    "measure_right": measure_right,
                    "status": "match"
                    if end_edge is not None and abs(end_edge - measure_right) <= 1.0
                    else "gap",
                }
            )

    def vertical_pair_gap(stem: str, before: str, after: str) -> float | None:
        for pair in reports.get(stem, {}).get("pairs") or []:
            if pair["before"] == before and pair["after"] == after:
                return pair["paint_gap_em"]
        return None

    comma_gap = vertical_pair_gap("vertical-kanji-comma", "、", "四")
    out.append(
        {
            "id": "requirement-p0430 vertical kanji comma solid",
            "manuscript": "vertical-kanji-comma",
            "comma_to_numeral_em": comma_gap,
            "status": "match" if comma_gap is not None and abs(comma_gap - 0.5) <= 0.08 else "gap",
        }
    )
    middle_before = vertical_pair_gap("vertical-kanji-middle", "〇", "・")
    middle_after = vertical_pair_gap("vertical-kanji-middle", "・", "三")
    out.append(
        {
            "id": "requirement-p0432 vertical kanji middle solid",
            "manuscript": "vertical-kanji-middle",
            "before_em": middle_before,
            "after_em": middle_after,
            "status": "match"
            if middle_before is not None
            and middle_after is not None
            and abs(middle_before - 1.0) <= 0.08
            and abs(middle_after - 0.5) <= 0.08
            else "gap",
        }
    )
    out.append(
        {
            "id": "requirement-p0428 comma middle exceptional solid",
            "manuscript": "vertical-kanji-comma",
            "comma_to_numeral_em": comma_gap,
            "middle_before_em": middle_before,
            "middle_after_em": middle_after,
            "status": "match"
            if comma_gap is not None
            and middle_before is not None
            and middle_after is not None
            and abs(comma_gap - 0.5) <= 0.08
            and abs(middle_before - 1.0) <= 0.08
            and abs(middle_after - 0.5) <= 0.08
            else "gap",
        }
    )
    tate_sizes = [
        pair["size"]
        for pair in reports.get("tatechuyoko", {}).get("pairs") or []
        if pair.get("before") in {"4", "8", "7"} or pair.get("after") in {"4", "8", "7"}
    ]
    tate_digit = min(tate_sizes) if tate_sizes else None
    out.append(
        {
            "id": "requirement-p0558 tate-chu-yoko reduced digits",
            "manuscript": "tatechuyoko",
            "digit_size": tate_digit,
            "status": "match" if tate_digit is not None and tate_digit < 10.0 else "gap",
        }
    )

    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=str(ROOT / ".audit" / "jlreq-baseline"))
    parser.add_argument("--skip-build", action="store_true")
    parser.add_argument("--skip-tex", action="store_true")
    args = parser.parse_args()
    if args.skip_tex:
        os.environ["JLREQ_SKIP_TEX"] = "1"
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    if not args.skip_build or not BIN.exists():
        proc = run(["swift", "build", "-c", "release"])
        if proc.returncode != 0:
            sys.stderr.write(proc.stderr)
            return 1
    font = TTFont(str(FONT))
    measure_data = load_measure_data()
    class_map, aliases = measure_data["class_map"], measure_data["aliases"]
    ALIASES.update(aliases)
    reports: dict[str, dict] = {}
    for manuscript in sorted(FIXTURES.glob("*.bch")):
        print(f"measure {manuscript.name}", flush=True)
        reports[manuscript.stem] = measure_one(manuscript, out_dir, font, class_map)
    checks = representative_checks(reports, font)
    payload = {
        "corpus": measure_data["source"],
        "edition": "NOTE-jlreq-20200811",
        "reports": reports,
        "checks": checks,
    }
    (out_dir / "measure.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({"checks": checks}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
