#!/usr/bin/env python3
"""Geometric probes on a typeset PDF: word boxes, columns, captions, vertical line packing."""
from __future__ import annotations

import html.parser
import json
import re
import subprocess
import sys
from pathlib import Path

# LuaLaTeX node-anchor-border.pdf places N and S in one 1 cm box.
# paper_gate.py documents the same pair for coverage-tikz.
DOCUMENTED_OVERLAPS = {"coverage-tikz": {frozenset({"N", "S"})}}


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

    def handle_data(self, data: str) -> None:
        if self.cur is not None:
            self.cur["text"] += data

    def handle_endtag(self, tag: str) -> None:
        if tag == "word" and self.cur is not None:
            self.words.append(self.cur)
            self.cur = None


def run(cmd: list[str]) -> str:
    return subprocess.check_output(cmd, text=True, stderr=subprocess.STDOUT)


def words_of(pdf: Path) -> tuple[list[dict], list[dict]]:
    parser = BBoxParser()
    parser.feed(run(["pdftotext", "-bbox", str(pdf), "-"]))
    return parser.words, parser.pages


def find_word(words: list[dict], needle: str) -> dict | None:
    for word in words:
        if needle in word["text"]:
            return word
    return None


def probe_pdf(pdf: Path, *, vertical: bool = False, columns: int = 1) -> dict:
    words, pages = words_of(pdf)
    errors: list[str] = []
    allowed = DOCUMENTED_OVERLAPS.get(pdf.stem, set())
    page_rows: list[dict] = []
    by_page: dict[int, list[dict]] = {}
    for word in words:
        by_page.setdefault(word["page"], []).append(word)

    for page in pages:
        pw, ph = page["width"], page["height"]
        page_words = by_page.get(page["page"], [])
        overflow = [
            w
            for w in page_words
            if w["xMin"] < -1 or w["yMin"] < -1 or w["xMax"] > pw + 1 or w["yMax"] > ph + 1
        ]
        if overflow:
            errors.append(f"page {page['page']}: {len(overflow)} words outside page box")
        overlaps = 0
        for i, a in enumerate(page_words):
            if a["xMax"] - a["xMin"] < 1 or a["yMax"] - a["yMin"] < 1:
                continue
            for b in page_words[i + 1 :]:
                dx = min(a["xMax"], b["xMax"]) - max(a["xMin"], b["xMin"])
                dy = min(a["yMax"], b["yMax"]) - max(a["yMin"], b["yMin"])
                aw, ah = a["xMax"] - a["xMin"], a["yMax"] - a["yMin"]
                bw, bh = b["xMax"] - b["xMin"], b["yMax"] - b["yMin"]
                if (
                    dx > 4
                    and dy > 4
                    and a["text"] != b["text"]
                    and dx / max(min(aw, bw), 1) > 0.35
                    and dy / max(min(ah, bh), 1) > 0.35
                ):
                    acx = (a["xMin"] + a["xMax"]) / 2
                    acy = (a["yMin"] + a["yMax"]) / 2
                    bcx = (b["xMin"] + b["xMax"]) / 2
                    bcy = (b["yMin"] + b["yMax"]) / 2
                    a_holds_b = a["xMin"] < bcx < a["xMax"] and a["yMin"] < bcy < a["yMax"]
                    b_holds_a = b["xMin"] < acx < b["xMax"] and b["yMin"] < acy < b["yMax"]
                    if not (a_holds_b or b_holds_a):
                        continue
                    if frozenset({a["text"], b["text"]}) in allowed:
                        continue
                    overlaps += 1
                    if overlaps <= 3:
                        errors.append(
                            f"page {page['page']}: overlapping words {a['text']!r} and {b['text']!r}"
                        )
        if overlaps > 3:
            errors.append(f"page {page['page']}: {overlaps} overlapping word pairs")
        xs = [((w["xMin"] + w["xMax"]) / 2) for w in page_words]
        ys = [((w["yMin"] + w["yMax"]) / 2) for w in page_words]
        span_x = (max(xs) - min(xs)) if xs else 0.0
        span_y = (max(ys) - min(ys)) if ys else 0.0
        row = {
            "page": page["page"],
            "words": len(page_words),
            "span_x": round(span_x, 2),
            "span_y": round(span_y, 2),
        }
        if vertical and len(page_words) >= 24 and span_x < 80:
            errors.append(
                f"page {page['page']}: vertical body packed into one line (span_x={span_x:.1f})"
            )
        if (not vertical) and columns >= 2 and page_words:
            mid = pw / 2
            left = sum(1 for x in xs if x < mid)
            right = sum(1 for x in xs if x >= mid)
            row["left_words"] = left
            row["right_words"] = right
        page_rows.append(row)

    captions: list[dict] = []
    for word in words:
        text = word["text"]
        if re.match(r"^(図|表|Fig\.|Table)\s*\d+", text) or text in {"図1", "表1", "図2", "表2"}:
            captions.append(
                {
                    "text": text,
                    "page": word["page"],
                    "xMin": round(word["xMin"], 2),
                    "yMin": round(word["yMin"], 2),
                    "yMax": round(word["yMax"], 2),
                }
            )

    fig = find_word(words, "図1") or find_word(words, "Fig.")
    tbl = find_word(words, "表1")
    caption_checks: list[dict] = []
    if fig:
        caption_checks.append({"name": "figure-caption-present", "ok": True, "detail": fig["text"]})
    if tbl:
        caption_checks.append({"name": "table-caption-present", "ok": True, "detail": tbl["text"]})

    return {
        "pdf": str(pdf),
        "ok": not errors,
        "errors": errors,
        "pages": page_rows,
        "captions": captions,
        "caption_checks": caption_checks,
        "word_count": len(words),
    }


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: probe_pdf_geometry.py <pdf> [--vertical] [--columns N] [--json PATH]", file=sys.stderr)
        return 2
    pdf = Path(sys.argv[1])
    vertical = "--vertical" in sys.argv
    columns = 1
    json_path = ""
    if "--columns" in sys.argv:
        columns = int(sys.argv[sys.argv.index("--columns") + 1])
    if "--json" in sys.argv:
        json_path = sys.argv[sys.argv.index("--json") + 1]
    report = probe_pdf(pdf, vertical=vertical, columns=columns)
    text = json.dumps(report, ensure_ascii=False, indent=2)
    if json_path:
        Path(json_path).write_text(text + "\n", encoding="utf-8")
    print(("PASS" if report["ok"] else "FAIL"), pdf.name, "words", report["word_count"])
    for err in report["errors"]:
        print("FAIL", err)
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
