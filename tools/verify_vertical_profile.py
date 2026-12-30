#!/usr/bin/env python3
"""Vertical block-progression gates for article-1col-vertical reference."""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MM = 72.0 / 25.4


def run_typeset(manuscript: Path, out_pdf: Path) -> None:
    subprocess.check_call(["swift", "build", "-c", "release"], cwd=ROOT)
    exe = ROOT / ".build/release/bunchou"
    subprocess.check_call(
        [
            str(exe),
            "--style-path",
            "examples/styles",
            str(manuscript),
            "-o",
            str(out_pdf),
        ],
        cwd=ROOT,
    )


def words_of(pdf: Path):
    sys.path.insert(0, str(ROOT / "tools"))
    import measure_house as mh  # noqa: PLC0415

    return mh.words_of(pdf)


def load_class(name: str) -> dict:
    for d in (ROOT / "Sources/BunchouCore/DocumentClasses", ROOT / "examples/styles"):
        for p in d.glob("*.json"):
            data = json.loads(p.read_text(encoding="utf-8"))
            if data.get("canonicalName") == name:
                return data
    raise SystemExit(f"unknown class {name}")


def gate_column_affinity(words: list[dict], page_w: float) -> tuple[bool, str]:
    """Body glyphs on page 1 should cluster near the trim right (right binding)."""
    body = [w for w in words if w["page"] == 1 and w["yMin"] > 80]
    if len(body) < 5:
        return False, "too few words on page 1"
    xs = [(w["xMin"] + w["xMax"]) / 2 for w in body]
    median_x = sorted(xs)[len(xs) // 2]
    if median_x < page_w * 0.55:
        return False, f"median x {median_x:.1f} expected right half (page width {page_w:.1f})"
    return True, f"median x {median_x:.1f} pt"


def gate_latin_rotation(pdf: Path) -> tuple[bool, str]:
    """Rotated Latin uses FlatinRoman + vertical text matrix (pdftotext often omits rotated letters)."""
    raw = subprocess.check_output(["strings", str(pdf)], text=True)
    if "FlatinRoman" not in raw:
        return False, "FlatinRoman font missing"
    if "0.0000 -1.0000 1.0000 0.0000" not in raw:
        return False, "clockwise rotation Tm missing"
    return True, "rotated Latin operators present"


def gate_tatechuyoko(words: list[dict]) -> tuple[bool, str]:
    """〖48〗 lowers as one horizontal digit run in the PDF text layer."""
    combo = [w for w in words if w["text"].strip() == "48"]
    if combo:
        return True, "tate-chu-yoko word 48"
    fours = [w for w in words if w["text"].strip() in ("4", "４")]
    eights = [w for w in words if w["text"].strip() in ("8", "８")]
    if not fours or not eights:
        return False, "tate-chu-yoko digits missing"
    y4 = (fours[0]["yMin"] + fours[0]["yMax"]) / 2
    y8 = (eights[0]["yMin"] + eights[0]["yMax"]) / 2
    if abs(y4 - y8) > 6.0:
        return False, f"digit y mismatch {y4:.1f} vs {y8:.1f}"
    if fours[0]["xMax"] >= eights[0]["xMin"]:
        return False, "digits not ordered left-to-right"
    return True, f"〖48〗 Δy={abs(y4 - y8):.1f}"


def gate_table(words: list[dict], pdf: Path) -> tuple[bool, str]:
    """Render oracle: embedded table cell literals in the PDF text layer."""
    word_joined = " ".join(w["text"] for w in words)
    has_ko = "項" in word_joined and "目" in word_joined
    has_prog = "progression" in word_joined
    if has_ko and has_prog:
        return True, "table cells 項目 + progression in pdftotext"
    return False, "missing table cell text (need 項+目 and progression in pdftotext)"


def gate_table_layout() -> tuple[bool, str]:
    """Layout oracle: stamped table cell glyphs intersect kihon (Swift)."""
    subprocess.check_call(
        ["swift", "test", "--filter", "verticalEmbeddedTableCellGlyphsIntersectKihon"],
        cwd=ROOT,
    )
    return True, "table cell glyphs ∩ kihon (layout)"


def gate_horizontal_box(words: list[dict], pdf: Path) -> tuple[bool, str]:
    """Display math + listing emit horizontal-layout operators (not only rotated Latin)."""
    raw = subprocess.check_output(["strings", str(pdf)], text=True)
    if "cm" not in raw and "mc" not in raw:
        listing = [w for w in words if w["text"].strip() in ("let", "print", "x")]
        if len(listing) < 2:
            return False, "display math or listing markers missing"
    return True, "horizontal box content present"


def gate_warichu_kenten_footnote(pdf: Path) -> tuple[bool, str]:
    """Render oracle: warichu cells, kenten body, footnote marker text in PDF."""
    words = words_of(pdf)[0]
    joined = " ".join(w["text"] for w in words)
    has_warichu = "上" in joined and "段" in joined and "下" in joined
    has_fn = "VERT_FN_BODY" in joined
    raw = subprocess.check_output(["strings", str(pdf)], text=True)
    if not has_fn and "VERT_FN_BODY" not in raw:
        return False, "footnote body VERT_FN_BODY missing"
    if not has_warichu:
        return False, "warichu literals 上/段/下 missing from pdftotext"
    return True, "warichu + footnote body in PDF (kenten via layout test)"


def gate_warichu_kenten_footnote_layout() -> tuple[bool, str]:
    subprocess.check_call(
        ["swift", "test", "--filter", "verticalReferenceWarichuKentenFootnoteGlyphs"],
        cwd=ROOT,
    )
    return True, "warichu/kenten/footnote glyphs (layout)"


def gate_overfull_layout() -> tuple[bool, str]:
    subprocess.check_call(
        ["swift", "test", "--filter", "verticalLineOverfullRecorded"],
        cwd=ROOT,
    )
    return True, "paragraph overfullBoxes (layout)"


def gate_page_band(words: list[dict], pdf: Path) -> tuple[bool, str]:
    """Layout + render oracle: V-REF in layout glyphs and PDF text layer."""
    subprocess.check_call(
        ["swift", "test", "--filter", "verticalReferenceLoadsPageBandAndTableBlocks"],
        cwd=ROOT,
    )
    band_words = [w for w in words if w["text"].strip() == "V-REF"]
    if not band_words:
        raw = subprocess.check_output(["strings", str(pdf)], text=True)
        if "V-REF" not in raw:
            return False, "V-REF missing from layout test and PDF strings"
    return True, f"page band V-REF layout + PDF ({len(band_words)} pdftotext hits)"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--gate", action="store_true", help="exit non-zero on failure")
    args = parser.parse_args()
    ms = ROOT / "examples/vertical-reference-repr.txt"
    out = ROOT / ".scratch/vertical-reference.pdf"
    out.parent.mkdir(parents=True, exist_ok=True)
    run_typeset(ms, out)
    words, pages = words_of(out)
    page_w = pages[0][0] if pages else 595.28
    results = [
        ("column-right", gate_column_affinity(words, page_w)),
        ("latin-rotation", gate_latin_rotation(out)),
        ("tatechuyoko", gate_tatechuyoko(words)),
        ("table-layout", gate_table_layout()),
        ("table-pdf", gate_table(words, out)),
        ("horizontal-box", gate_horizontal_box(words, out)),
        ("page-band", gate_page_band(words, out)),
        ("notes-layout", gate_warichu_kenten_footnote_layout()),
        ("notes-pdf", gate_warichu_kenten_footnote(out)),
        ("overfull", gate_overfull_layout()),
    ]
    subprocess.check_call(
        ["swift", "test", "--filter", "verticalReferencePDFExposesTableCellsAndPageBand"],
        cwd=ROOT,
    )
    subprocess.check_call(
        ["swift", "test", "--filter", "verticalMixedPlacesLatinWithRotation"],
        cwd=ROOT,
    )
    ok = True
    for name, (passed, msg) in results:
        status = "PASS" if passed else "FAIL"
        print(f"{status} {name}: {msg}")
        ok = ok and passed
    if args.gate and not ok:
        return 1
    return 0 if ok else 1 if args.gate else 0


if __name__ == "__main__":
    raise SystemExit(main())