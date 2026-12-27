#!/usr/bin/env python3
"""Western profile matrix gates W1-W4: leading probes, decimal headings, overfull proxy."""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MM = 72.0 / 25.4
TOL_LEADING = 0.05
OVERFULL_SLOP_PT = 0.75


def load_class(name: str) -> dict:
    for d in (
        ROOT / "Sources/BunchouCore/DocumentClasses",
        ROOT / "examples/styles",
    ):
        if not d.is_dir():
            continue
        for p in d.glob("*.json"):
            data = json.loads(p.read_text(encoding="utf-8"))
            if data.get("canonicalName") == name:
                return data
    raise SystemExit(f"unknown class {name}")


def column_bounds(class_json: dict) -> list[tuple[float, float]]:
    """columnRightPt(col) = columnLeftPt(col) + colW; see document-class geometry."""
    page_w = float(class_json["pageWidthPt"])
    margin_l = float(class_json["marginLeftMM"]) * MM
    margin_r = float(class_json["marginRightMM"]) * MM
    cols = max(1, int(class_json.get("defaultColumns", 1)))
    gap = float(class_json.get("columnGapMM", 0)) * MM
    content_w = page_w - margin_l - margin_r
    col_w = (content_w - gap * (cols - 1)) / cols
    bounds: list[tuple[float, float]] = []
    for c in range(cols):
        left = margin_l + c * (col_w + gap)
        bounds.append((left, left + col_w))
    return bounds


def run_typeset(manuscript: Path, out_pdf: Path, hyphen: bool = True) -> None:
    exe = ROOT / ".build/release/bunchou"
    if not exe.is_file():
        subprocess.check_call(["swift", "build", "-c", "release"], cwd=ROOT)
    env = os.environ.copy()
    env["BUNCHOU_HYPHENATION"] = "1" if hyphen else "0"
    subprocess.check_call(
        [str(exe), "--style-path", "examples/styles", str(manuscript), "-o", str(out_pdf)],
        cwd=ROOT,
        env=env,
    )


def latin_leading(pdf: Path, expect_leading: float) -> tuple[bool, str]:
    """Latin-body leading median (W2) without switching house-style smoke to latin probes."""
    sys.path.insert(0, str(ROOT / "tools"))
    import measure_house as mh  # noqa: PLC0415

    words, _pages = mh.words_of(pdf)
    body = mh.latin_body(words, min_y=80.0)
    leads: list[float] = []
    cols: dict[tuple[int, int], list[float]] = {}
    for b in body:
        key = (b["page"], 0 if b["x"] < 250 else 1)
        cols.setdefault(key, []).append(b["y"])
    for ys in cols.values():
        ys = sorted(ys)
        for a, c in zip(ys, ys[1:]):
            d = c - a
            if 8.0 <= d <= 28.0:
                leads.append(d)
    leading = mh.median(leads)
    if leading is None:
        return False, "leading=None (no latin body lines)"
    if abs(leading - expect_leading) > TOL_LEADING:
        return False, f"leading={leading} expect={expect_leading}"
    return True, f"leading={leading} expect={expect_leading}"


def measure_layout(pdf: Path, layout: str) -> dict[str, dict]:
    proc = subprocess.run(
        [sys.executable, str(ROOT / "tools/measure_house.py"), "--layout", layout, str(pdf)],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )
    rows: dict[str, dict] = {}
    for line in proc.stdout.splitlines():
        if line.startswith("PASS ") or line.startswith("FAIL "):
            parts = line.split(" ", 2)
            rows[parts[1]] = {"ok": parts[0] == "PASS", "detail": parts[2] if len(parts) > 2 else ""}
    if proc.returncode != 0 and "leading" not in rows:
        raise SystemExit(proc.stdout + proc.stderr)
    return rows


def pdftotext_words(pdf: Path) -> list[dict]:
    import html.parser

    class P(html.parser.HTMLParser):
        def __init__(self) -> None:
            super().__init__()
            self.words: list[dict] = []
            self.cur: dict | None = None

        def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
            if tag == "word":
                a = dict(attrs)
                self.cur = {
                    "xMin": float(a["xmin"] or 0),
                    "xMax": float(a["xmax"] or 0),
                    "yMin": float(a["ymin"] or 0),
                    "text": "",
                }

        def handle_endtag(self, tag: str) -> None:
            if tag == "word" and self.cur:
                self.words.append(self.cur)
                self.cur = None

        def handle_data(self, data: str) -> None:
            if self.cur is not None:
                self.cur["text"] += data

    p = P()
    raw = subprocess.check_output(["pdftotext", "-bbox", str(pdf), "-"], text=True)
    p.feed(raw)
    return p.words


def count_overfull(words: list[dict], bounds: list[tuple[float, float]], min_y: float = 240.0) -> int:
    bad = 0
    for w in words:
        if w["yMin"] < min_y:
            continue
        column_right = None
        for left, right in bounds:
            if left - 2 <= w["xMin"] <= right + 2:
                column_right = right
                break
        if column_right is None:
            continue
        if w["xMax"] > column_right + OVERFULL_SLOP_PT:
            bad += 1
    return bad


def leading_ok(rows: dict[str, dict], expect_leading: float) -> tuple[bool, str]:
    row = rows.get("leading")
    if not row:
        return False, "no leading row"
    m = re.search(r"leading=([0-9.]+|None)", row["detail"])
    if not m or m.group(1) == "None":
        return False, row["detail"]
    got = float(m.group(1))
    if abs(got - expect_leading) > TOL_LEADING:
        return False, f"leading={got} expect={expect_leading}"
    return True, row["detail"]


def gate_w3(eng_pdf: Path) -> bool:
    words = pdftotext_words(eng_pdf)
    intro = next((w for w in words if w["text"] == "Introduction"), None)
    num = next((w for w in words if w["text"].strip() == "1."), None)
    if intro and num and abs(num["yMin"] - intro["yMin"]) < 4 and num["xMin"] < intro["xMin"]:
        print("W3 PASS", num["text"], intro["text"])
        return True
    text = subprocess.check_output(["pdftotext", str(eng_pdf), "-"], text=True)
    if re.search(r"1\.\s*Introduction", text.replace("\n", " ")):
        print("W3 PASS pdftotext")
        return True
    print("W3 FAIL decimal heading")
    return False


def gate_w1(letter_pdf: Path, letter_class: dict) -> bool:
    rows = measure_layout(letter_pdf, "letter")
    ok, detail = leading_ok(rows, float(letter_class["body"]["lineHeight"]))
    print(("W1 PASS " if ok else "W1 FAIL ") + detail)
    return ok


def gate_w2_4(eng_pdf: Path, class_json: dict, nohyph_pdf: Path) -> bool:
    ok, detail = latin_leading(eng_pdf, float(class_json["body"]["lineHeight"]))
    print(("W2 PASS " if ok else "W2 FAIL ") + detail)
    if not ok:
        return False
    if not gate_w3(eng_pdf):
        return False
    bounds = column_bounds(class_json)
    h1 = count_overfull(pdftotext_words(eng_pdf), bounds)
    h0 = count_overfull(pdftotext_words(nohyph_pdf), bounds)
    print(
        f"W4 overfull proxy H0={h0} H1={h1} "
        f"columnRightPt={[round(b[1], 2) for b in bounds]} slop={OVERFULL_SLOP_PT}"
    )
    if h1 > h0:
        print("W4 FAIL hyphen did not reduce overfull proxy")
        return False
    print("W4 PASS overfull proxy")
    return True


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--gate", action="store_true", help="Run W1-W4 mechanical gates")
    args = ap.parse_args()
    scratch = ROOT / "output"
    scratch.mkdir(exist_ok=True)
    letter_pdf = scratch / "letter-sample.pdf"
    eng_pdf = scratch / "english-paper-sample.pdf"
    nohyph_pdf = scratch / "english-paper-sample-nohyph.pdf"

    if not args.gate:
        print("verify_western_profile: pass --gate")
        return 0

    run_typeset(ROOT / "examples/letter-sample.txt", letter_pdf, hyphen=True)
    run_typeset(ROOT / "examples/english-paper-sample.txt", eng_pdf, hyphen=True)
    run_typeset(ROOT / "examples/english-paper-sample.txt", nohyph_pdf, hyphen=False)

    letter = load_class("letter")
    tight = load_class("article-2col-tight")
    ok = gate_w1(letter_pdf, letter) and gate_w2_4(eng_pdf, tight, nohyph_pdf)
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())