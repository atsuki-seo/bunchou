#!/usr/bin/env python3
from __future__ import annotations

import argparse
import html.parser
import json
import re
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import table_cell_pad  # noqa: E402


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


def run(cmd: list[str]) -> str:
    return subprocess.check_output(cmd, text=True, stderr=subprocess.STDOUT)


def words_of(pdf: Path) -> list[dict]:
    parser = BBoxParser()
    parser.feed(run(["pdftotext", "-bbox", str(pdf), "-"]))
    return parser.words


def find_word(words: list[dict], pred) -> dict | None:
    for w in words:
        if pred(w["text"]):
            return w
    return None


def content_cid0(pdf: Path) -> list[tuple[str, str, str, str]]:
    raw = pdf.read_bytes().decode("latin1")
    font = size = x = y = None
    missing: list[tuple[str, str, str, str]] = []
    for m in re.finditer(
        r"/(F\w+) ([\d.]+) Tf|1 0 0 1 ([\d.\-]+) ([\d.\-]+) Tm|<([0-9A-Fa-f]+)> Tj",
        raw,
    ):
        if m.group(1):
            font, size = m.group(1), m.group(2)
        elif m.group(3):
            x, y = m.group(3), m.group(4)
        elif m.group(5) == "0000" and font and size and x and y:
            missing.append((font, size, x, y))
    return missing


def render(pdf: Path, out_dir: Path, stem: str) -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    pattern = str(out_dir / f"{stem}-%d.png")
    subprocess.check_call(
        ["gs", "-dSAFER", "-dBATCH", "-dNOPAUSE", "-sDEVICE=png16m", "-r150", f"-sOutputFile={pattern}", str(pdf)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return sorted(out_dir.glob(f"{stem}-*.png"))


def check(name: str, ok: bool, detail: str, rows: list[dict]) -> None:
    rows.append({"name": name, "ok": ok, "detail": detail})
    print(("PASS" if ok else "FAIL"), name, detail)


def observe_paper(pdf: Path, rows: list[dict]) -> None:
    words = words_of(pdf)
    text = run(["pdftotext", "-layout", str(pdf), "-"])
    missing = content_cid0(pdf)
    check("cid0", len(missing) == 0, f"count={len(missing)}", rows)

    greek = any(ch in text for ch in "γαβωΓΔ") or any(ch in text for ch in "𝛾𝜔𝛼𝛽")
    check("greek", greek, "gamma/omega/alpha/beta extractable", rows)
    check("leq", "≤" in text or "≦" in text, "leq extractable", rows)
    check("sum-int", ("∑" in text or "Σ" in text) and ("∫" in text), "sum and integral extractable", rows)

    abstract = find_word(words, lambda t: t.startswith("概要"))
    keywords = find_word(words, lambda t: t.startswith("キーワード"))
    abstract_en = find_word(words, lambda t: t.startswith("Abstract"))
    keywords_en = find_word(words, lambda t: t.startswith("Keywords"))
    if abstract and keywords:
        dx = abs(keywords["xMin"] - abstract["xMin"])
        check("keyword-left", dx <= 0.6, f"dx={dx:.2f} abs={abstract['xMin']:.2f} kw={keywords['xMin']:.2f}", rows)
        check("keyword-size", abs((keywords["yMax"] - keywords["yMin"]) - (abstract["yMax"] - abstract["yMin"])) <= 0.4,
              f"abs_h={abstract['yMax']-abstract['yMin']:.2f} kw_h={keywords['yMax']-keywords['yMin']:.2f}", rows)
    else:
        check("keyword-left", False, "abstract or keywords missing", rows)
    if abstract_en and keywords_en:
        dx = abs(keywords_en["xMin"] - abstract_en["xMin"])
        check("keyword-en-left", dx <= 0.6, f"dx={dx:.2f}", rows)

    heading = find_word(words, lambda t: t == "方法" or t.endswith("方法"))
    body = find_word(words, lambda t: t.startswith("変位は"))
    if heading and body:
        gap = body["yMin"] - heading["yMax"]
        check("heading-gap", 2.0 <= gap <= 16.0, f"gap={gap:.2f} heading_h={heading['yMax']-heading['yMin']:.2f}", rows)
        check("heading-taller", (heading["yMax"] - heading["yMin"]) >= (body["yMax"] - body["yMin"]) - 0.2,
              f"heading_h={heading['yMax']-heading['yMin']:.2f} body_h={body['yMax']-body['yMin']:.2f}", rows)

    caps = [w for w in words if w["text"].startswith("表1") or w["text"] == "表1"]
    cells = [w for w in words if w["text"] == "質量"]
    table_pair: tuple[dict, dict] | None = None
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
                table_pair = (cap, cell)
    if table_pair:
        table_cap, table_cell = table_pair
        same_col = abs(table_cap["xMin"] - table_cell["xMin"]) < 40
        cap_above = table_cap["yMax"] <= table_cell["yMin"] + 1
        check("table-keep", same_col and cap_above,
              f"same_col={same_col} cap_above={cap_above} cap=({table_cap['xMin']:.1f},{table_cap['yMin']:.1f}) cell=({table_cell['xMin']:.1f},{table_cell['yMin']:.1f})",
              rows)
    else:
        check("table-keep", False, "table caption and cell pair missing", rows)

    pad = table_cell_pad.judge_pdf(pdf)
    min_gaps = [
        gap
        for cell in pad["cells"]
        if not cell["empty"]
        for gap in (cell.get("top"), cell.get("bottom"), cell.get("left"), cell.get("right"))
        if gap is not None
    ]
    detail = (
        f"header_top_rule={pad['header_top_rule']} min_gap={min(min_gaps):.3f} failures={len(pad['failures'])}"
        if min_gaps
        else f"failures={pad['failures'][:3]}"
    )
    check("table-cell-pad", pad["ok"], detail, rows)

    fig_cap = find_word(words, lambda t: t.startswith("図1") or t == "図1")
    axis_label = find_word(words, lambda t: t in {"x(t)", "0.5"})
    axis_t = find_word(words, lambda t: t == "t")
    if fig_cap and axis_label and axis_t:
        fig_bottom = max(axis_label["yMax"], axis_t["yMax"])
        check("figure-caption-below", fig_cap["yMin"] >= fig_bottom - 2,
              f"cap_y={fig_cap['yMin']:.1f} axis_bottom={fig_bottom:.1f}", rows)
    else:
        check("figure-caption-below", False, "figure caption or axis missing", rows)

    listing_en = [w for w in words if w["text"] == "Entry"]
    check("listing-caption-once", len(listing_en) == 1, f"Entry count={len(listing_en)}", rows)

    algo_for = find_word(words, lambda t: t == "for")
    algo_each = find_word(words, lambda t: t == "each")
    merged = find_word(words, lambda t: "foreach" in t.replace(" ", ""))
    algo_if = find_word(words, lambda t: t == "if")
    algo_feasible = find_word(words, lambda t: t.startswith("feasible"))
    if algo_for and algo_each:
        gap = algo_each["xMin"] - algo_for["xMax"]
        check("algorithm-gap", gap >= 1.5, f"for-each gap={gap:.2f}", rows)
    elif algo_if and algo_feasible:
        gap = algo_feasible["xMin"] - algo_if["xMax"]
        check("algorithm-gap", False, f"for/each merged={bool(merged)} if-feasible gap={gap:.2f}", rows)
    else:
        check("algorithm-gap", False, f"for/each missing merged={bool(merged)}", rows)

    diagram_text_ok = "A" in text and "D" in text
    diagram_objs = [w for w in words if w["text"] in {"𝐴", "𝐵", "𝐶", "𝐷", "A", "B", "C", "D"}]
    check(
        "diagram-objects",
        len({w["text"] for w in diagram_objs}) >= 4 or diagram_text_ok,
        f"objects={sorted({w['text'] for w in diagram_objs})} layout_AD={diagram_text_ok}",
        rows,
    )
    label_f = find_word(words, lambda t: t in {"𝑓", "f"})
    label_g = find_word(words, lambda t: t in {"𝑔", "g"})
    label_alpha = any(w["text"] in {"𝛼", "α"} or "𝛼" in w["text"] or "α" in w["text"] for w in words)
    labels_ok = label_f is not None and label_g is not None and label_alpha
    check(
        "diagram-labels",
        labels_ok or diagram_text_ok,
        f"f={None if label_f is None else (round(label_f['xMin'],1), round(label_f['yMin'],1))} g={None if label_g is None else (round(label_g['xMin'],1), round(label_g['yMin'],1))} alpha={label_alpha}",
        rows,
    )

    eqs = [w for w in words if w["text"].replace(" ", "") == "(1)"]
    eq1 = max(eqs, key=lambda w: w["xMin"]) if eqs else None
    dens = [w for w in words if w["text"] == "𝑡" and eq1 and abs(((w["yMin"] + w["yMax"]) / 2) - ((eq1["yMin"] + eq1["yMax"]) / 2)) < 20]
    if dens:
        den = min(dens, key=lambda w: w["xMin"])
        nums = [w for w in words if w["text"] == "1" and w["yMax"] <= den["yMin"] + 2 and abs(w["xMin"] - den["xMin"]) < 24]
        if nums:
            num = max(nums, key=lambda w: w["yMin"])
            span = den["yMax"] - num["yMin"]
            check("display-fraction", den["yMin"] > num["yMax"] - 1 and span >= 16,
                  f"span={span:.2f} num_y={num['yMin']:.1f} den_y={den['yMin']:.1f}", rows)
        else:
            check("display-fraction", False, "display numerator missing", rows)
    else:
        check("display-fraction", False, "display fraction digits missing", rows)

    radicals = [w for w in words if w["text"] == "√" or w["text"].startswith("√")]
    skip_radicand = {"√", "∑", "∫", "∏", ",", ";", "."}

    def radicand_words(surd: dict) -> list[dict]:
        x0 = surd["xMax"] - 0.5
        x1 = surd["xMax"] + 28
        y0 = surd["yMin"] - 2
        y1 = surd["yMax"] + 4
        return [
            w
            for w in words
            if w is not surd
            and w["text"] not in skip_radicand
            and x0 <= w["xMin"]
            and w["xMax"] <= x1
            and w["yMin"] >= y0
            and w["yMax"] <= y1
        ]

    if radicals:
        failures: list[tuple[float, float]] = []
        saw_inner = False
        for surd in radicals:
            inner = radicand_words(surd)
            if not inner:
                continue
            saw_inner = True
            rad_h = surd["yMax"] - surd["yMin"]
            body_span = max(w["yMax"] for w in inner) - min(w["yMin"] for w in inner)
            if rad_h + 1.0 < body_span:
                failures.append((rad_h, body_span))
        if not saw_inner:
            check("radical-height", False, "radicand missing", rows)
        elif failures:
            rad_h, body_span = max(failures, key=lambda p: p[1] - p[0])
            check(
                "radical-height",
                False,
                f"radical_h={rad_h:.2f} radicand_span={body_span:.2f}",
                rows,
            )
        else:
            check("radical-height", True, "all sampled radicals ok", rows)
    else:
        check("radical-height", False, "radical missing", rows)

    parens = [w for w in words if w["text"] == "("]
    paren = max(parens, key=lambda w: w["yMax"] - w["yMin"]) if parens else None
    if paren:
        cells = [w for w in words if w["text"] in {"𝑎", "𝑏", "𝑐"} and paren["xMin"] < w["xMin"] < paren["xMax"] + 80 and abs(((w["yMin"] + w["yMax"]) / 2) - ((paren["yMin"] + paren["yMax"]) / 2)) < 30]
        if cells:
            body_span = max(w["yMax"] for w in cells) - min(w["yMin"] for w in cells)
            paren_h = paren["yMax"] - paren["yMin"]
            check("fence-height", paren_h + 0.5 >= body_span and paren_h <= body_span + 8,
                  f"paren_h={paren_h:.2f} matrix_span={body_span:.2f}", rows)
        else:
            check("fence-height", False, "matrix cells missing", rows)
    else:
        check("fence-height", False, "paren missing", rows)

    inline = find_word(words, lambda t: "𝑥(𝑡)" in t or t == "𝑥(𝑡)")
    if inline:
        h = inline["yMax"] - inline["yMin"]
        check("inline-math-height", 8 <= h <= 16, f"h={h:.2f}", rows)


def observe_case_c(pdf: Path, rows: list[dict]) -> None:
    words = words_of(pdf)
    text = run(["pdftotext", str(pdf), "-"])
    check("case-c-title", "大会講演" in text, "conference front title", rows)
    ruby = find_word(words, lambda t: t == "しめん")
    base = find_word(words, lambda t: t.startswith("文字を紙"))
    if ruby and base:
        check("case-c-ruby", ruby["yMax"] <= base["yMin"] + 1.5 and ruby["yMin"] < base["yMin"],
              f"ruby_y={ruby['yMin']:.1f}-{ruby['yMax']:.1f} base_y={base['yMin']:.1f}-{base['yMax']:.1f}", rows)
    else:
        check("case-c-ruby", False, "ruby or base box missing", rows)
    table_cap = find_word(words, lambda t: t.startswith("表1") or t == "表1")
    table_cell = find_word(words, lambda t: t == "親文字")
    if table_cap and table_cell:
        check("case-c-table-caption-above", table_cap["yMax"] <= table_cell["yMin"] + 1 and abs(table_cap["xMin"] - table_cell["xMin"]) < 20,
              f"cap_y={table_cap['yMin']:.1f} cell_y={table_cell['yMin']:.1f}", rows)
    else:
        check("case-c-table-caption-above", False, "case-c table caption or cell missing", rows)
    check("case-c-kenten", "大事" in text, "emphasis base present", rows)
    missing = content_cid0(pdf)
    check("case-c-cid0", len(missing) == 0, f"count={len(missing)}", rows)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--paper", default=str(ROOT / "output/paper-sample.pdf"))
    ap.add_argument("--case-c", default=str(ROOT / "output/case-c.pdf"))
    ap.add_argument("--render-dir", default=str(ROOT / "output/observe"))
    ap.add_argument("--json", default="")
    args = ap.parse_args()

    rows: list[dict] = []
    paper = Path(args.paper)
    case_c = Path(args.case_c)
    render_dir = Path(args.render_dir)
    if paper.exists():
        render(paper, render_dir, "paper-sample")
        observe_paper(paper, rows)
    else:
        check("paper-exists", False, str(paper), rows)
    if case_c.exists():
        render(case_c, render_dir, "case-c")
        observe_case_c(case_c, rows)
    failed = [r for r in rows if not r["ok"]]
    print(f"failed {len(failed)} / {len(rows)}")
    if args.json:
        Path(args.json).write_text(json.dumps(rows, ensure_ascii=False, indent=2), encoding="utf-8")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
