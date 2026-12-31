#!/usr/bin/env python3
"""Aspect-based extraction checks for example coverage manuscripts."""
from __future__ import annotations

import html.parser
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MATRIX = ROOT / "docs" / "example-coverage-matrix.json"
BIN = ROOT / ".build" / "release" / "bunchou"
STYLE = ROOT / "examples" / "styles"


class BBoxParser(html.parser.HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.words: list[dict] = []
        self.cur: dict | None = None
        self.page = 0

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        a = dict(attrs)
        if tag == "page":
            self.page += 1
        if tag == "word":
            self.cur = {
                "page": self.page,
                "xMin": float(a["xmin"] or 0),
                "xMax": float(a["xmax"] or 0),
                "yMin": float(a["ymin"] or 0),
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


def typeset(manuscript: Path, pdf: Path, style_path: bool) -> None:
    cmd = [str(BIN), str(manuscript), "-o", str(pdf)]
    if style_path:
        cmd[2:2] = ["--style-path", str(STYLE)]
    subprocess.check_call(cmd)


def pages_of(pdf: Path) -> int:
    info = run(["pdfinfo", str(pdf)])
    for line in info.splitlines():
        if line.startswith("Pages:"):
            return int(line.split(":", 1)[1].strip())
    raise RuntimeError(f"no Pages in pdfinfo for {pdf}")


def bbox_reading_orders(pdf: Path) -> str:
    words = words_of(pdf)
    horizontal = sorted(words, key=lambda w: (w["page"], round(w["yMin"], 0), w["xMin"]))
    vertical = sorted(
        words,
        key=lambda w: (w["page"], -round((w["xMin"] + w["xMax"]) / 2, 0), w["yMin"]),
    )
    return "".join(w["text"] for w in horizontal) + "\n" + "".join(w["text"] for w in vertical)


def extract_text(pdf: Path) -> str:
    plain = run(["pdftotext", str(pdf), "-"])
    layout = run(["pdftotext", "-layout", str(pdf), "-"])
    return plain + "\n" + layout + "\n" + bbox_reading_orders(pdf)


def text_has(text: str, needle: str) -> bool:
    if needle in text:
        return True
    compact = re.sub(r"[\s•]+", "", text)
    compact_needle = re.sub(r"[\s•]+", "", needle)
    return compact_needle in compact


def words_of(pdf: Path) -> list[dict]:
    html = run(["pdftotext", "-bbox", str(pdf), "-"])
    parser = BBoxParser()
    parser.feed(html)
    return parser.words


def find_word(words: list[dict], needle: str, page: int | None = None) -> dict | None:
    pool = [w for w in words if page is None or w["page"] == page]
    for word in pool:
        if needle in word["text"]:
            return word
    return None


KINSOKU_START = set("。．，、）］｝」』】〕〉》’”ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶーヽヾゝゞ々")


def line_words(words: list[dict], seed: dict, column_slop: float = 80.0) -> list[dict]:
    line = [
        w
        for w in words
        if w["page"] == seed["page"]
        and abs(w["yMin"] - seed["yMin"]) < 2.5
        and w["xMin"] >= seed["xMin"] - column_slop
    ]
    return sorted(line, key=lambda w: w["xMin"])


def observe_ok(pdf: Path, observe: dict) -> str | None:
    words = words_of(pdf)
    if "captionAbove" in observe:
        cap_n, cell_n = observe["captionAbove"]
        cap = find_word(words, cap_n)
        cell = find_word(words, cell_n)
        if cap is None or cell is None:
            return f"observe missing {cap_n}/{cell_n}"
        if cap["page"] != cell["page"] or not (cap["yMax"] <= cell["yMin"] + 1.5):
            return f"caption {cap_n} not above {cell_n}"
    if "captionBelow" in observe:
        below_n, cap_n = observe["captionBelow"]
        cap = find_word(words, cap_n)
        if cap is None:
            return f"observe missing {cap_n}"
        below = find_word(words, below_n, page=cap["page"])
        if below is None:
            return f"observe missing {below_n} on caption page"
        if not (below["yMax"] <= cap["yMin"] + 1.5):
            return f"{below_n} not above caption {cap_n}"
    if "hangingIndent" in observe:
        marker_n, wrap_n = observe["hangingIndent"]
        marker = find_word(words, marker_n)
        wrap = find_word(words, wrap_n)
        if marker is None or wrap is None:
            return f"observe missing {marker_n}/{wrap_n}"
        if marker["page"] != wrap["page"]:
            return f"hanging {marker_n}/{wrap_n} on different pages"
        if wrap["yMin"] < marker["yMin"] + 2.0:
            return f"hanging {wrap_n} did not wrap below {marker_n}"
        wrap_line = line_words(words, wrap)
        if not wrap_line:
            return f"hanging missing wrap line for {wrap_n}"
        if wrap_line[0]["xMin"] < marker["xMin"] - 1.5:
            return f"hanging indent {wrap_n} starts left of {marker_n}"
    if "nestedIndent" in observe:
        parent_n, child_n = observe["nestedIndent"]
        parent = find_word(words, parent_n)
        child = find_word(words, child_n)
        if parent is None or child is None:
            return f"observe missing {parent_n}/{child_n}"
        parent_line = line_words(words, parent)
        child_line = line_words(words, child)
        parent_mark = next((w for w in reversed(parent_line) if w["text"] in {"・", "•"} and w["xMin"] < parent["xMin"]), None)
        child_mark = next((w for w in reversed(child_line) if w["text"] in {"・", "•"} and w["xMin"] < child["xMin"]), None)
        parent_text = next((w for w in parent_line if w["xMin"] > (parent_mark["xMax"] if parent_mark else parent["xMin"] - 1)), None)
        if parent_mark is None or child_mark is None or parent_text is None:
            return f"nested missing markers for {parent_n}/{child_n}"
        if child_mark["xMin"] < parent_mark["xMin"] + 8.0:
            return f"nested {child_n} marker not indented from {parent_n}"
        if abs(child_mark["xMin"] - parent_text["xMin"]) > 2.5:
            return f"nested {child_n} marker x={child_mark['xMin']:.1f} != parent text x={parent_text['xMin']:.1f}"
    if "looseWiderThanTight" in observe:
        tight_a, tight_b, loose_a, loose_b = observe["looseWiderThanTight"]
        ta, tb = find_word(words, tight_a), find_word(words, tight_b)
        la, lb = find_word(words, loose_a), find_word(words, loose_b)
        if None in (ta, tb, la, lb):
            return "observe missing tight/loose needles"
        tight_gap = tb["yMin"] - ta["yMin"]
        loose_gap = lb["yMin"] - la["yMin"]
        if loose_gap < tight_gap + 4.0:
            return f"loose gap {loose_gap:.1f} not wider than tight {tight_gap:.1f}"
    if "kinsokuNoLineStart" in observe:
        needle = observe["kinsokuNoLineStart"]
        start = find_word(words, needle)
        if start is None:
            return f"observe missing {needle}"
        later = [
            w
            for w in words
            if w["page"] == start["page"]
            and w["yMin"] > start["yMin"] + 2.0
            and w["xMin"] >= start["xMin"] - 30.0
        ]
        if not later:
            return f"kinsoku {needle} did not wrap"
        wrap_seed = min(later, key=lambda w: (w["yMin"], w["xMin"]))
        wrap_line = line_words(words, wrap_seed)
        first = wrap_line[0]["text"][:1] if wrap_line else ""
        if first in KINSOKU_START:
            return f"kinsoku line starts with {first}"
        if wrap_line[0]["xMin"] < start["xMin"] - 1.5:
            return f"kinsoku wrap lost hanging indent for {needle}"
    if "embeddedHorizontal" in observe:
        needle = observe["embeddedHorizontal"]
        hit = find_word(words, needle)
        if hit is None:
            return f"observe missing {needle}"
        width = hit["xMax"] - hit["xMin"]
        height = hit["yMax"] - hit["yMin"]
        if width <= height:
            return f"embedded {needle} is not a horizontal run"
        line = line_words(words, hit)
        mark = next((w for w in line if w["text"] in {"・", "•"} and w["xMax"] <= hit["xMin"] + 1.0), None)
        if mark is None:
            return f"embedded {needle} missing horizontal marker on the same baseline"
        if hit["xMin"] < mark["xMax"]:
            return f"embedded {needle} not right of its marker"
    return None


def main() -> int:
    matrix = json.loads(MATRIX.read_text(encoding="utf-8"))
    scratch = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "output" / "coverage-oracle"
    scratch.mkdir(parents=True, exist_ok=True)
    if not BIN.is_file():
        print("FAIL missing release binary", BIN)
        return 1

    cache: dict[str, tuple[Path, str, int]] = {}
    failed: list[str] = []

    for row in matrix["rows"]:
        ms_rel = row["manuscript"]
        ms = ROOT / ms_rel
        if not ms.is_file():
            print("FAIL", row["id"], "missing manuscript", ms_rel)
            failed.append(row["id"])
            continue
        cache_key = f"{ms_rel}|{row.get('stylePath', True)}"
        if cache_key not in cache:
            pdf = scratch / (ms.stem + ".pdf")
            try:
                typeset(ms, pdf, row.get("stylePath", True))
                text = extract_text(pdf)
                pages = pages_of(pdf)
            except subprocess.CalledProcessError as exc:
                print("FAIL", row["id"], "typeset", ms_rel, exc)
                failed.append(row["id"])
                continue
            cache[cache_key] = (pdf, text, pages)
        pdf, text, pages = cache[cache_key]
        missing = [n for n in row.get("needles", []) if not text_has(text, n)]
        present_forbidden = [n for n in row.get("absent", []) if text_has(text, n)]
        bad = "\ufffd" in text
        min_pages = int(row.get("minPages", 1))
        order_err = None
        order = row.get("order")
        if order and len(order) == 2:
            left, right = order
            if left not in text or right not in text or text.find(left) > text.find(right):
                order_err = f"order {left} before {right}"
        observe_err = None
        if row.get("observe"):
            observe_err = observe_ok(pdf, row["observe"])
        ok = (
            not missing
            and not present_forbidden
            and not bad
            and pages >= min_pages
            and observe_err is None
            and order_err is None
        )
        detail = f"{ms_rel} pages={pages}"
        if missing:
            detail += " missing=" + ",".join(missing)
        if present_forbidden:
            detail += " forbidden=" + ",".join(present_forbidden)
        if bad:
            detail += " replacement-char"
        if pages < min_pages:
            detail += f" minPages={min_pages}"
        if order_err:
            detail += " " + order_err
        if observe_err:
            detail += " " + observe_err
        print(("PASS" if ok else "FAIL"), row["id"], detail)
        if not ok:
            failed.append(row["id"])

    for kept in matrix.get("keep_existing", []):
        if not (ROOT / kept).is_file():
            print("FAIL keep", kept)
            failed.append(kept)

    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
