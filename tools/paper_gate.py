#!/usr/bin/env python3
"""Post-typeset gate: preflight, layout dump, render geometry, bbox overlay, proof artifacts."""
from __future__ import annotations

import argparse
import html.parser
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import table_cell_pad  # noqa: E402

BIN = ROOT / ".build" / "release" / "bunchou"
STYLE = ROOT / "examples" / "styles"
DPI = int(os.environ.get("PAPER_GATE_DPI", "150"))
# LuaLaTeX node-anchor-border.pdf places N and S in one 1 cm box.
DOCUMENTED_OVERLAPS = {"coverage-tikz": {frozenset({"N", "S"})}}
AABB_DX = 2.0
AABB_DY = 2.0
AABB_RATIO = 0.25
MATH_MARKS = set("√∑∫∏≤≧±×÷⋅∞∂∇∈∉⊂⊃∪∩")
CJK_PUNCT = set("。、．，・：；？！）」』】〉》〕］｝（「『【〈《〔［｛")


def run(cmd: list[str], *, cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=cwd or ROOT, capture_output=True, text=True)


def check_out(cmd: list[str]) -> str:
    proc = run(cmd)
    if proc.returncode != 0:
        raise RuntimeError(proc.stdout + proc.stderr)
    return proc.stdout


class BBoxParser(html.parser.HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.words: list[dict] = []
        self.pages: list[dict] = []
        self.cur: dict | None = None
        self.page = 0

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        a = dict(attrs)
        if tag == "page":
            self.page += 1
            self.pages.append(
                {
                    "page": self.page,
                    "width": float(a.get("width") or 0),
                    "height": float(a.get("height") or 0),
                }
            )
        if tag == "word":
            self.cur = {
                "page": self.page,
                "xMin": float(a["xmin"] or 0),
                "yMin": float(a["ymin"] or 0),
                "xMax": float(a["xmax"] or 0),
                "yMax": float(a["ymax"] or 0),
                "text": "",
            }

    def handle_endtag(self, tag: str) -> None:
        if tag == "word" and self.cur is not None:
            self.words.append(self.cur)
            self.cur = None

    def handle_data(self, data: str) -> None:
        if self.cur is not None:
            self.cur["text"] += data


def words_of(pdf: Path) -> tuple[list[dict], list[dict]]:
    parser = BBoxParser()
    parser.feed(check_out(["pdftotext", "-bbox", str(pdf), "-"]))
    return parser.words, parser.pages


def pages_of(pdf: Path) -> int:
    info = check_out(["pdfinfo", str(pdf)])
    for line in info.splitlines():
        if line.startswith("Pages:"):
            return int(line.split(":", 1)[1].strip())
    raise RuntimeError(f"no Pages in pdfinfo for {pdf}")


def content_cid0(pdf: Path) -> list[dict]:
    raw = pdf.read_bytes().decode("latin1")
    font = size = x = y = None
    missing: list[dict] = []
    for m in re.finditer(
        r"/(F\w+) ([\d.]+) Tf|1 0 0 1 ([\d.\-]+) ([\d.\-]+) Tm|<([0-9A-Fa-f]+)> Tj",
        raw,
    ):
        if m.group(1):
            font, size = m.group(1), m.group(2)
        elif m.group(3):
            x, y = m.group(3), m.group(4)
        elif m.group(5) == "0000" and font and size and x and y:
            missing.append({"font": font, "size": size, "x": x, "y": y})
    return missing


def preflight_pdf(pdf: Path) -> dict:
    report: dict = {"ok": True, "errors": [], "pages": 0}
    if not pdf.is_file():
        return {"ok": False, "errors": ["missing pdf"], "pages": 0}
    boxed = check_out(["pdfinfo", "-box", str(pdf)])
    fonts = check_out(["pdffonts", str(pdf)])
    text = check_out(["pdftotext", "-layout", str(pdf), "-"])
    report["pages"] = pages_of(pdf)
    report["pdfinfo_box"] = boxed
    report["pdffonts"] = fonts
    report["text_chars"] = len(text.strip())
    report["replacement_char"] = "\ufffd" in text
    if "MediaBox:" not in boxed or "TrimBox:" not in boxed:
        report["ok"] = False
        report["errors"].append("missing MediaBox or TrimBox")
    for line in fonts.splitlines():
        if not line or line.startswith("name") or "---" in line:
            continue
        parts = line.split()
        if len(parts) < 6:
            continue
        if parts[-4] != "yes":
            report["ok"] = False
            report["errors"].append(f"font not embedded: {line.strip()}")
    if report["text_chars"] < 3:
        report["ok"] = False
        report["errors"].append("empty pdftotext")
    if report["replacement_char"]:
        report["ok"] = False
        report["errors"].append("U+FFFD in extracted text")
    cid0 = content_cid0(pdf)
    report["cid0"] = cid0
    report["cid0_count"] = len(cid0)
    if cid0:
        report["ok"] = False
        report["errors"].append(f"CID 0 count={len(cid0)}")
    return report


def glyph_box(g: dict) -> tuple[float, float, float, float]:
    x0 = g["x"]
    y0 = g["y"]
    x1 = g["x"] + max(g["width"], 0.1)
    y1 = g["y"] + max(g["size"], 0.1)
    if abs(g.get("rotationDeg") or 0) > 0.01:
        x1 = g["x"] + max(g["size"], 0.1)
        y1 = g["y"] + max(g["width"], 0.1)
    return x0, y0, x1, y1


def overlap_amount(a: tuple[float, float, float, float], b: tuple[float, float, float, float]) -> tuple[float, float]:
    dx = min(a[2], b[2]) - max(a[0], b[0])
    dy = min(a[3], b[3]) - max(a[1], b[1])
    return dx, dy


def join_runs(page: dict) -> list[dict]:
    glyphs = [
        g
        for g in page.get("glyphs") or []
        if not g.get("invisible") and str(g.get("text") or "")
    ]
    glyphs = sorted(glyphs, key=lambda g: (round(g["y"], 1), g["x"]))
    runs: list[dict] = []
    cur: dict | None = None
    for g in glyphs:
        if cur and abs(g["y"] - cur["y"]) < 0.6 and g["x"] <= cur["x1"] + 1.2:
            cur["text"] += g["text"]
            cur["x1"] = g["x"] + g["width"]
            cur["size"] = max(cur["size"], g["size"])
        else:
            if cur:
                runs.append(cur)
            cur = {
                "text": g["text"],
                "x": g["x"],
                "y": g["y"],
                "x1": g["x"] + g["width"],
                "size": g["size"],
            }
    if cur:
        runs.append(cur)
    return runs


def layout_oracle(layout: dict, stem: str = "") -> dict:
    layout = dict(layout)
    layout["stem"] = stem
    errors: list[str] = []
    collisions: list[dict] = []
    overflows: list[dict] = []
    pw, ph = layout["pageWidth"], layout["pageHeight"]
    vertical = layout.get("blockProgression") == "vertical"
    for pi, page in enumerate(layout.get("pages") or []):
        glyphs = [
            g
            for g in page.get("glyphs") or []
            if not g.get("invisible") and str(g.get("text") or "").strip()
        ]
        page_overflows = []
        for g in glyphs:
            x0, y0, x1, y1 = glyph_box(g)
            if x0 < -1 or y0 < -1 or x1 > pw + 1 or y1 > ph + 1:
                hit = {"page": pi + 1, "text": g["text"], "x": g["x"], "y": g["y"]}
                overflows.append(hit)
                page_overflows.append(hit)
        if page_overflows:
            errors.append(f"page {pi + 1}: {len(page_overflows)} glyphs outside page")
        for i, a in enumerate(glyphs):
            if a.get("ruby"):
                continue
            ab = glyph_box(a)
            aw, ah = ab[2] - ab[0], ab[3] - ab[1]
            for b in glyphs[i + 1 :]:
                if b.get("ruby"):
                    continue
                if abs(a.get("rotationDeg") or 0) > 0.01 or abs(b.get("rotationDeg") or 0) > 0.01:
                    continue
                if min(a["size"], b["size"]) < 0.72 * max(a["size"], b["size"]):
                    continue
                if (a.get("role") == "math" or b.get("role") == "math") and abs(a["y"] - b["y"]) > 0.8:
                    continue
                bb = glyph_box(b)
                dx, dy = overlap_amount(ab, bb)
                bw, bh = bb[2] - bb[0], bb[3] - bb[1]
                if dx <= AABB_DX or dy <= AABB_DY:
                    continue
                if dx / max(min(aw, bw), 0.1) <= AABB_RATIO:
                    continue
                if dy / max(min(ah, bh), 0.1) <= AABB_RATIO:
                    continue
                if abs(a["y"] - b["y"]) < 0.6 and dx < 4.0:
                    continue
                punct = a["text"][:1] in CJK_PUNCT or b["text"][:1] in CJK_PUNCT
                if punct and abs(a["y"] - b["y"]) < 0.6 and dx <= 0.6 * max(a["width"], b["width"]):
                    continue
                if vertical and abs(a["x"] - b["x"]) < 1.0 and dy < 1.5:
                    continue
                collisions.append(
                    {
                        "page": pi + 1,
                        "a": a["text"],
                        "b": b["text"],
                        "dx": round(dx, 2),
                        "dy": round(dy, 2),
                    }
                )
        allowed = DOCUMENTED_OVERLAPS.get(layout.get("stem") or "", set())
        collisions = [c for c in collisions if frozenset({c["a"], c["b"]}) not in allowed]
        rubies = [g for g in page.get("glyphs") or [] if g.get("ruby") and not g.get("invisible")]
        bases = [g for g in page.get("glyphs") or [] if not g.get("ruby") and not g.get("invisible") and str(g.get("text") or "").strip()]
        for ruby in rubies:
            nearby = [
                b
                for b in bases
                if abs((b["x"] + b["width"] / 2) - (ruby["x"] + ruby["width"] / 2)) < max(b["width"], ruby["width"]) + 2
                and 0 <= ruby["y"] - b["y"] <= b["size"] * 1.4
            ]
            if not nearby:
                continue
            base = min(nearby, key=lambda b: abs(b["x"] - ruby["x"]))
            if ruby["y"] < base["y"] + base["size"] * 0.45:
                errors.append(
                    f"page {pi + 1}: ruby {ruby['text']!r} is not above base {base['text']!r}"
                )
        runs = join_runs(page)
        caps = [r for r in runs if r["text"].startswith("表1")]
        cells = [r for r in runs if r["text"] == "質量" or r["text"].startswith("質量")]
        if caps and cells:
            paired = False
            for cap in caps:
                for cell in cells:
                    if cap["y"] + 1 < cell["y"]:
                        continue
                    if abs(cap["x"] - cell["x"]) < 40:
                        paired = True
                        break
                if paired:
                    break
            if not paired:
                errors.append(
                    f"page {pi + 1}: table caption split from cell "
                    f"cap_x={caps[0]['x']:.1f} cell_x={cells[0]['x']:.1f}"
                )
        algo_for = next((r for r in runs if r["text"] == "for"), None)
        algo_each = next((r for r in runs if r["text"] == "each"), None)
        if algo_for and algo_each and abs(algo_for["y"] - algo_each["y"]) < 0.6:
            gap = algo_each["x"] - algo_for["x1"]
            if gap < 1.5:
                errors.append(f"page {pi + 1}: algorithm words merged gap={gap:.2f}")
        parens = [g for g in glyphs if g.get("text") == "("]
        letters = [g for g in glyphs if g.get("text") in {"𝑎", "𝑏", "𝑐"}]
        if parens and letters:
            paren = max(parens, key=lambda g: g["size"])
            nearby = [
                g
                for g in letters
                if abs(g["y"] - paren["y"]) < 30 and paren["x"] < g["x"] < paren["x"] + 80
            ]
            if nearby:
                span = max(g["y"] + g["size"] for g in nearby) - min(g["y"] for g in nearby)
                if paren["size"] > span + 8:
                    errors.append(
                        f"page {pi + 1}: fence oversized paren={paren['size']:.2f} span={span:.2f}"
                    )
    if collisions:
        sample = ", ".join(f"{c['a']!r}/{c['b']!r}" for c in collisions[:4])
        errors.append(f"{len(collisions)} layout glyph collisions: {sample}")
    entry_runs = []
    for pi, page in enumerate(layout.get("pages") or []):
        for run in join_runs(page):
            if "Entry" in run["text"]:
                entry_runs.append(pi + 1)
    if len(entry_runs) > 1:
        errors.append(
            f"listing caption Entry count={len(entry_runs)} pages={entry_runs}"
        )
    overfull = layout.get("overfullBoxes") or []
    return {
        "ok": not errors,
        "errors": errors,
        "collisions": collisions[:40],
        "overflows": overflows[:40],
        "overfullBoxes": overfull,
        "overfull_count": len(overfull),
        "glyph_count": sum(len(p.get("glyphs") or []) for p in layout.get("pages") or []),
    }


def is_math_word(text: str) -> bool:
    if any(ch in MATH_MARKS for ch in text):
        return True
    return any(0x1D400 <= ord(ch) <= 0x1D7FF for ch in text)


def ruby_pair(a: dict, b: dict) -> bool:
    upper, lower = (a, b) if a["yMin"] < b["yMin"] else (b, a)
    if upper["yMax"] <= lower["yMin"] + 1.6 and (upper["yMax"] - upper["yMin"]) < (lower["yMax"] - lower["yMin"]) + 0.2:
        uh = upper["yMax"] - upper["yMin"]
        if uh <= 8.0:
            return True
    return False


def citation_pair(a: dict, b: dict) -> bool:
    texts = {a["text"], b["text"]}
    if any(t.startswith("[") or t.endswith("]") or t in {"[", "]"} for t in texts):
        return True
    return False


def proof_pair(a: dict, b: dict) -> bool:
    return "□" in a["text"] or "□" in b["text"]


def tiny_word(w: dict) -> bool:
    return (w["xMax"] - w["xMin"] < 1.6) or (w["yMax"] - w["yMin"] < 1.6)


def render_oracle(pdf: Path, *, vertical: bool = False, stem: str = "") -> dict:
    words, pages = words_of(pdf)
    errors: list[str] = []
    overlaps: list[dict] = []
    overflow: list[dict] = []
    by_page: dict[int, list[dict]] = {}
    for word in words:
        by_page.setdefault(word["page"], []).append(word)
    page_size = {p["page"]: p for p in pages}
    for page, page_words in by_page.items():
        pw = page_size[page]["width"]
        ph = page_size[page]["height"]
        for w in page_words:
            if w["xMin"] < -1 or w["yMin"] < -1 or w["xMax"] > pw + 1 or w["yMax"] > ph + 1:
                overflow.append(w)
        usable = [w for w in page_words if not tiny_word(w)]
        for i, a in enumerate(usable):
            aw, ah = a["xMax"] - a["xMin"], a["yMax"] - a["yMin"]
            for b in usable[i + 1 :]:
                dx = min(a["xMax"], b["xMax"]) - max(a["xMin"], b["xMin"])
                dy = min(a["yMax"], b["yMax"]) - max(a["yMin"], b["yMin"])
                bw, bh = b["xMax"] - b["xMin"], b["yMax"] - b["yMin"]
                if dx <= AABB_DX or dy <= AABB_DY:
                    continue
                if dx / max(min(aw, bw), 1) <= AABB_RATIO or dy / max(min(ah, bh), 1) <= AABB_RATIO:
                    continue
                if ruby_pair(a, b) or citation_pair(a, b) or proof_pair(a, b):
                    continue
                if is_math_word(a["text"]) or is_math_word(b["text"]):
                    continue
                if min(ah, bh) < 0.72 * max(ah, bh):
                    continue
                if not a["text"].strip() or not b["text"].strip():
                    continue
                if vertical and abs(((a["xMin"] + a["xMax"]) / 2) - ((b["xMin"] + b["xMax"]) / 2)) < 2 and dy < 1.5:
                    continue
                overlaps.append(
                    {
                        "page": page,
                        "a": a["text"],
                        "b": b["text"],
                        "dx": round(dx, 2),
                        "dy": round(dy, 2),
                    }
                )
    allowed = DOCUMENTED_OVERLAPS.get(stem, set())
    overlaps = [o for o in overlaps if frozenset({o["a"], o["b"]}) not in allowed]
    if overflow:
        errors.append(f"{len(overflow)} words outside page box")
    if overlaps:
        sample = ", ".join(f"{o['a']!r}/{o['b']!r}" for o in overlaps[:4])
        errors.append(f"{len(overlaps)} AABB overlaps: {sample}")
    if any("foreachbreakpoint" in w["text"].replace(" ", "") for w in words):
        errors.append("algorithm words merged: foreachbreakpoint")
    caps = [w for w in words if w["text"].startswith("表1") or w["text"] == "表1"]
    cells = [w for w in words if w["text"] == "質量"]
    if caps and cells:
        paired = False
        for cap in caps:
            for cell in cells:
                if cap["page"] != cell["page"] or cap["yMax"] > cell["yMin"] + 1:
                    continue
                if abs(cap["xMin"] - cell["xMin"]) < 40:
                    paired = True
                    break
            if paired:
                break
        if not paired:
            errors.append("table caption split from cell")
    entries = [w for w in words if w["text"] == "Entry"]
    if len(entries) > 1:
        errors.append(f"listing caption Entry count={len(entries)}")
    algo_for = next((w for w in words if w["text"] == "for"), None)
    algo_each = next((w for w in words if w["text"] == "each"), None)
    if algo_for and algo_each:
        gap = algo_each["xMin"] - algo_for["xMax"]
        if gap < 1.5:
            errors.append(f"algorithm for-each gap={gap:.2f}")
    parens = [w for w in words if w["text"] == "("]
    if parens:
        paren = max(parens, key=lambda w: w["yMax"] - w["yMin"])
        cells_m = [
            w
            for w in words
            if w["text"] in {"𝑎", "𝑏", "𝑐"}
            and paren["xMin"] < w["xMin"] < paren["xMax"] + 80
            and abs(((w["yMin"] + w["yMax"]) / 2) - ((paren["yMin"] + paren["yMax"]) / 2)) < 30
        ]
        if cells_m:
            body_span = max(w["yMax"] for w in cells_m) - min(w["yMin"] for w in cells_m)
            paren_h = paren["yMax"] - paren["yMin"]
            if paren_h > body_span + 8:
                errors.append(f"fence oversized paren_h={paren_h:.2f} span={body_span:.2f}")
    return {
        "ok": not errors,
        "errors": errors,
        "word_count": len(words),
        "pages": pages,
        "overlaps": overlaps[:40],
        "overflow": [
            {"text": w["text"], "page": w["page"], "xMin": w["xMin"], "yMin": w["yMin"]}
            for w in overflow[:20]
        ],
        "words": words,
    }


def rasterize(pdf: Path, out_dir: Path, stem: str) -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    for old in out_dir.glob(f"{stem}-*.png"):
        old.unlink()
    proc = run(["pdftoppm", "-png", "-r", str(DPI), str(pdf), str(out_dir / stem)])
    if proc.returncode != 0:
        raise RuntimeError(proc.stdout + proc.stderr)
    return sorted(out_dir.glob(f"{stem}-*.png"))


def overlay_page(png: Path, words: list[dict], page: int, dest: Path) -> dict:
    import cairo

    surf = cairo.ImageSurface.create_from_png(str(png))
    scale = DPI / 72.0
    overlay = cairo.ImageSurface(cairo.FORMAT_ARGB32, surf.get_width(), surf.get_height())
    ctx = cairo.Context(overlay)
    ctx.set_source_surface(surf, 0, 0)
    ctx.paint()
    ctx.set_source_rgba(1, 0, 0, 0.85)
    ctx.set_line_width(0.8)
    page_words = [w for w in words if w["page"] == page]
    misses: list[str] = []
    data = surf.get_data()
    stride = surf.get_stride()
    width, height = surf.get_width(), surf.get_height()

    def dark_in(x0: float, y0: float, x1: float, y1: float) -> int:
        xa, ya = max(0, int(x0)), max(0, int(y0))
        xb, yb = min(width - 1, int(x1)), min(height - 1, int(y1))
        dark = 0
        for y in range(ya, yb + 1):
            row = y * stride
            for x in range(xa, xb + 1):
                i = row + x * 4
                if data[i] < 240 or data[i + 1] < 240 or data[i + 2] < 240:
                    dark += 1
                    if dark > 0:
                        return dark
        return dark

    hits = 0
    for w in page_words:
        ctx.rectangle(
            w["xMin"] * scale,
            w["yMin"] * scale,
            (w["xMax"] - w["xMin"]) * scale,
            (w["yMax"] - w["yMin"]) * scale,
        )
        ctx.stroke()
        if tiny_word(w):
            hits += 1
            continue
        if dark_in(w["xMin"] * scale, w["yMin"] * scale, w["xMax"] * scale, w["yMax"] * scale) > 0:
            hits += 1
        else:
            misses.append(w["text"])
    dest.parent.mkdir(parents=True, exist_ok=True)
    overlay.write_to_png(str(dest))
    return {
        "page": page,
        "words": len(page_words),
        "ink_hits": hits,
        "ink_misses": misses,
        "ok": not misses,
        "overlay": str(dest),
        "png": str(png),
        "png_size": [width, height],
    }


def historical_paper(pdf: Path) -> dict:
    words, _ = words_of(pdf)
    text = check_out(["pdftotext", "-layout", str(pdf), "-"])
    rows: list[dict] = []

    def add(name: str, ok: bool, detail: str) -> None:
        rows.append({"name": name, "ok": ok, "detail": detail})

    cid0 = content_cid0(pdf)
    add("cid0", len(cid0) == 0, f"count={len(cid0)}")
    caps = [w for w in words if w["text"].startswith("表1") or w["text"] == "表1"]
    cells = [w for w in words if w["text"] == "質量"]
    pair = None
    best = -1.0e9
    for cap in caps:
        for cell in cells:
            if cap["page"] != cell["page"] or cap["yMax"] > cell["yMin"] + 1:
                continue
            if abs(cap["xMin"] - cell["xMin"]) >= 40:
                continue
            score = -(cell["yMin"] - cap["yMax"])
            if score > best:
                best = score
                pair = (cap, cell)
    if pair:
        cap, cell = pair
        add(
            "table-keep",
            abs(cap["xMin"] - cell["xMin"]) < 40 and cap["yMax"] <= cell["yMin"] + 1,
            f"cap=({cap['xMin']:.1f},{cap['yMin']:.1f}) cell=({cell['xMin']:.1f},{cell['yMin']:.1f})",
        )
    else:
        add("table-keep", False, "table caption and cell pair missing")
    pad = table_cell_pad.judge_pdf(pdf)
    min_gaps = [
        gap
        for cell in pad["cells"]
        if not cell["empty"]
        for gap in (cell.get("top"), cell.get("bottom"), cell.get("left"), cell.get("right"))
        if gap is not None
    ]
    add(
        "table-cell-pad",
        pad["ok"],
        (
            f"header_top_rule={pad['header_top_rule']} min_gap={min(min_gaps):.3f} "
            f"failures={len(pad['failures'])}"
            if min_gaps
            else f"failures={pad['failures'][:3]}"
        ),
    )
    entries = [w for w in words if w["text"] == "Entry"]
    add("listing-caption-once", len(entries) == 1, f"Entry count={len(entries)}")
    algo_for = next((w for w in words if w["text"] == "for"), None)
    algo_each = next((w for w in words if w["text"] == "each"), None)
    merged = any("foreach" in w["text"].replace(" ", "") for w in words)
    if algo_for and algo_each:
        gap = algo_each["xMin"] - algo_for["xMax"]
        add("algorithm-gap", gap >= 1.5, f"for-each gap={gap:.2f}")
    else:
        add("algorithm-gap", False, f"for/each missing merged={merged}")
    parens = [w for w in words if w["text"] == "("]
    paren = max(parens, key=lambda w: w["yMax"] - w["yMin"]) if parens else None
    if paren:
        cells_m = [
            w
            for w in words
            if w["text"] in {"𝑎", "𝑏", "𝑐"}
            and paren["xMin"] < w["xMin"] < paren["xMax"] + 80
            and abs(((w["yMin"] + w["yMax"]) / 2) - ((paren["yMin"] + paren["yMax"]) / 2)) < 30
        ]
        if cells_m:
            body_span = max(w["yMax"] for w in cells_m) - min(w["yMin"] for w in cells_m)
            paren_h = paren["yMax"] - paren["yMin"]
            add(
                "fence-height",
                paren_h + 0.5 >= body_span and paren_h <= body_span + 8,
                f"paren_h={paren_h:.2f} matrix_span={body_span:.2f}",
            )
        else:
            add("fence-height", False, "matrix cells missing")
    else:
        add("fence-height", False, "paren missing")
    add(
        "extract-foreach",
        not any("foreachbreakpoint" in w["text"].replace(" ", "") for w in words),
        "merged algorithm token",
    )
    return {"ok": all(r["ok"] for r in rows), "rows": rows}


def historical_case_c(pdf: Path) -> dict:
    words, _ = words_of(pdf)
    ruby = next((w for w in words if w["text"] == "しめん"), None)
    base = next((w for w in words if w["text"].startswith("文字を紙")), None)
    rows = []
    if ruby and base:
        ok = ruby["yMax"] <= base["yMin"] + 1.5 and ruby["yMin"] < base["yMin"]
        rows.append(
            {
                "name": "case-c-ruby",
                "ok": ok,
                "detail": f"ruby_y={ruby['yMin']:.1f}-{ruby['yMax']:.1f} base_y={base['yMin']:.1f}-{base['yMax']:.1f}",
            }
        )
    else:
        rows.append({"name": "case-c-ruby", "ok": False, "detail": "ruby or base box missing"})
    return {"ok": all(r["ok"] for r in rows), "rows": rows}


def fault_layer(*, typeset_ok: bool, preflight_ok: bool, layout_ok: bool, render_ok: bool) -> str | None:
    if not typeset_ok:
        return "Parser"
    if not layout_ok:
        return "Typesetter"
    if not preflight_ok or not render_ok:
        return "PDFWriter"
    return None


def typeset(manuscript: Path, pdf: Path, layout_path: Path, style_path: bool) -> subprocess.CompletedProcess[str]:
    cmd = [str(BIN), str(manuscript), "-o", str(pdf), "--dump-layout", str(layout_path)]
    if style_path:
        cmd[2:2] = ["--style-path", str(STYLE)]
    return run(cmd)


def manuscript_needs_style(path: Path) -> bool:
    text = path.read_text(encoding="utf-8")
    return "profile:" in text.split("---", 2)[1] if text.startswith("---") else False


def default_corpus() -> list[Path]:
    return sorted((ROOT / "examples").glob("*.bch"))


def judge_pdf(
    pdf: Path,
    layout_path: Path,
    proof: Path,
    stem: str,
    *,
    vertical: bool,
) -> dict:
    preflight = preflight_pdf(pdf)
    layout = json.loads(layout_path.read_text(encoding="utf-8"))
    layout_result = layout_oracle(layout, stem=stem)
    render = render_oracle(pdf, vertical=vertical, stem=stem)
    words = render.pop("words")
    png_dir = proof / "png" / stem
    pngs = rasterize(pdf, png_dir, stem)
    overlays = []
    overlay_ok = True
    for i, png in enumerate(pngs, start=1):
        dest = proof / "overlay" / stem / f"{stem}-{i}.png"
        row = overlay_page(png, words, i, dest)
        overlays.append({k: v for k, v in row.items() if k != "png"})
        if not row["ok"]:
            overlay_ok = False
    geom = {
        "pdf": str(pdf),
        "preflight": {k: v for k, v in preflight.items() if k not in {"pdfinfo_box", "pdffonts"}},
        "layout": layout_result,
        "render": {k: v for k, v in render.items() if k != "pages"},
        "overlay": overlays,
        "png_count": len(pngs),
        "dpi": DPI,
    }
    geom_path = proof / "geometry" / f"{stem}.json"
    geom_path.parent.mkdir(parents=True, exist_ok=True)
    geom_path.write_text(json.dumps(geom, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    pages_match = preflight["pages"] == len(pngs)
    ok = preflight["ok"] and layout_result["ok"] and render["ok"] and overlay_ok and pages_match
    layer = fault_layer(
        typeset_ok=True,
        preflight_ok=preflight["ok"] and pages_match,
        layout_ok=layout_result["ok"],
        render_ok=render["ok"] and overlay_ok,
    )
    return {
        "ok": ok,
        "fault_layer": layer,
        "preflight_ok": preflight["ok"],
        "layout_ok": layout_result["ok"],
        "render_ok": render["ok"],
        "overlay_ok": overlay_ok,
        "png_count": len(pngs),
        "pages": preflight["pages"],
        "geometry": str(geom_path.relative_to(proof)),
        "layout_dump": str(layout_path.relative_to(proof)),
        "errors": (
            preflight.get("errors", [])
            + layout_result.get("errors", [])
            + render.get("errors", [])
            + ([] if overlay_ok else ["bbox overlay missed ink"])
            + ([] if pages_match else [f"png {len(pngs)} != pages {preflight['pages']}"])
        ),
        "overfull_count": layout_result["overfull_count"],
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--proof", default="")
    ap.add_argument("--manuscript", action="append", default=[])
    ap.add_argument("--skip-diff", action="store_true")
    args = ap.parse_args()
    run_id = os.environ.get("RUN_ID") or "paper-gate"
    proof = Path(args.proof) if args.proof else ROOT / "output" / "verify-proof" / run_id
    proof.mkdir(parents=True, exist_ok=True)
    (proof / "pdf").mkdir(exist_ok=True)
    (proof / "layout").mkdir(exist_ok=True)
    if not BIN.is_file():
        print("FAIL missing release binary", file=sys.stderr)
        return 1
    manuscripts = [ROOT / m for m in args.manuscript] if args.manuscript else default_corpus()
    manifest: dict = {
        "run_id": run_id,
        "dpi": DPI,
        "aabb": {"dx": AABB_DX, "dy": AABB_DY, "ratio": AABB_RATIO},
        "manuscripts": [],
        "ok": True,
    }
    failed = 0
    for ms in manuscripts:
        stem = ms.stem
        pdf = proof / "pdf" / f"{stem}.pdf"
        layout_path = proof / "layout" / f"{stem}.json"
        entry: dict = {"manuscript": str(ms.relative_to(ROOT)), "stem": stem}
        ts = typeset(ms, pdf, layout_path, manuscript_needs_style(ms) or True)
        if ts.returncode != 0 or not pdf.is_file() or not layout_path.is_file():
            entry.update(
                {
                    "ok": False,
                    "fault_layer": "Parser",
                    "errors": [(ts.stderr or ts.stdout or "typeset failed").strip()[:400]],
                }
            )
            manifest["manuscripts"].append(entry)
            manifest["ok"] = False
            failed += 1
            print("FAIL", stem, "Parser", entry["errors"][0][:120])
            continue
        vertical = "vertical" in stem
        judged = judge_pdf(pdf, layout_path, proof, stem, vertical=vertical)
        entry.update(judged)
        entry["pdf"] = str(pdf.relative_to(proof))
        if stem == "paper-sample":
            hist = historical_paper(pdf)
            entry["historical"] = hist
            (proof / "historical-paper.json").write_text(
                json.dumps(hist, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
            )
            if not hist["ok"]:
                entry["ok"] = False
                entry["fault_layer"] = entry["fault_layer"] or "Typesetter"
                entry["errors"] = entry.get("errors", []) + [
                    r["name"] for r in hist["rows"] if not r["ok"]
                ]
        if stem == "case-c":
            hist = historical_case_c(pdf)
            entry["historical"] = hist
            (proof / "historical-case-c.json").write_text(
                json.dumps(hist, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
            )
            if not hist["ok"]:
                entry["ok"] = False
                entry["fault_layer"] = entry["fault_layer"] or "Typesetter"
        if not entry["ok"]:
            manifest["ok"] = False
            failed += 1
            print("FAIL", stem, entry.get("fault_layer"), "; ".join(entry.get("errors") or [])[:200])
        else:
            extra = f" overfull={entry['overfull_count']}" if entry.get("overfull_count") else ""
            print("PASS", stem, f"pages={entry['pages']}{extra}")
        manifest["manuscripts"].append(entry)

    if not args.skip_diff:
        for name, cmd in (
            ("math_dual_render", [sys.executable, str(ROOT / "tools/math_dual_render.py")]),
            ("tikz_dual_render", [sys.executable, str(ROOT / "tools/tikz_dual_render.py")]),
        ):
            proc = run(cmd)
            row = {
                "name": name,
                "ok": proc.returncode == 0,
                "exit": proc.returncode,
                "tail": (proc.stdout + proc.stderr).splitlines()[-12:],
            }
            manifest.setdefault("differential", []).append(row)
            if proc.returncode != 0:
                manifest["ok"] = False
                failed += 1
                print("FAIL", name)
            else:
                print("PASS", name)

    human = {
        "dpi": DPI,
        "instruction": "Open every PNG under png/ and overlay/. Judge reading order, collisions, and collapsed layout.",
        "pages": [],
    }
    for png in sorted((proof / "png").rglob("*.png")):
        human["pages"].append(str(png.relative_to(proof)))
    (proof / "human-oracle.json").write_text(json.dumps(human, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (proof / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("proof:", proof)
    print("overall:", "PASS" if manifest["ok"] else "FAIL", "failures", failed)
    return 0 if manifest["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
