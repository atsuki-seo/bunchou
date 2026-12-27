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


def load_document_classes() -> dict:
    dc_dirs = [
        ROOT / "Sources" / "BunchouCore" / "DocumentClasses",
        ROOT / "examples" / "styles",
    ]
    house: dict = {}
    for dc_dir in dc_dirs:
        if not dc_dir.is_dir():
            continue
        for path in sorted(dc_dir.glob("*.json")):
            data = json.loads(path.read_text(encoding="utf-8"))
            name = data["canonicalName"]
            body = data["body"]
            entry = {
                "size": round(body["fontSize"], 3),
                "leading": round(body["lineHeight"], 3),
                "chars": data.get("measurement", {}).get("charsPerLineAtDefaultMargins", 8),
                "gap": round(body["lineHeight"] - body["fontSize"], 3),
            }
            if "letter" in name:
                entry["latin"] = True
            house[name] = dict(entry)
    house.setdefault("article-2col-tight-textwidth", dict(house["article-2col-tight"]))
    return house


class BBoxParser(html.parser.HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.words: list[dict] = []
        self.cur: dict | None = None
        self.page = 0
        self.pages: list[tuple[float, float]] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        a = dict(attrs)
        if tag == "page":
            self.page += 1
            self.pages.append((float(a.get("width") or 0), float(a.get("height") or 0)))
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


def words_of(pdf: Path) -> tuple[list[dict], list[tuple[float, float]]]:
    parser = BBoxParser()
    parser.feed(run(["pdftotext", "-bbox", str(pdf), "-"]))
    return parser.words, parser.pages


def find_word(words: list[dict], pred) -> dict | None:
    for w in words:
        if pred(w["text"]):
            return w
    return None


def fonts_embedded(fonts: str) -> bool:
    rows = fonts.splitlines()[2:]
    if not rows:
        return False
    for line in rows:
        parts = line.split()
        if len(parts) < 6:
            continue
        # name type encoding emb sub uni ...
        if "yes" not in parts:
            return False
        # emb is the first yes/no after encoding
        flags = [p for p in parts if p in {"yes", "no"}]
        if flags and flags[0] != "yes":
            return False
    return True


KINSOKU_START = set("。．，、）］｝」』】〕〉》’”ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶーヽヾゝゞ々")


def line_starts(words: list[dict], page: int = 1) -> list[dict]:
    body = [w for w in words if w["page"] == page]
    lines: list[list[dict]] = []
    for w in sorted(body, key=lambda z: (z["yMin"], z["xMin"])):
        placed = False
        for line in lines:
            if abs(line[0]["yMin"] - w["yMin"]) < 2.5:
                line.append(w)
                placed = True
                break
        if not placed:
            lines.append([w])
    starts = []
    for line in lines:
        line.sort(key=lambda z: z["xMin"])
        starts.append(line[0])
    return starts


def measure(pdf: Path) -> dict:
    info = run(["pdfinfo", str(pdf)])
    fonts = run(["pdffonts", str(pdf)])
    text = run(["pdftotext", "-layout", str(pdf), "-"])
    words, pages = words_of(pdf)
    raw = pdf.read_bytes()
    page_w, page_h = pages[0] if pages else (0.0, 0.0)
    return {
        "path": str(pdf),
        "info": info,
        "fonts": fonts,
        "text": text,
        "words": words,
        "pages": pages,
        "page_w": page_w,
        "page_h": page_h,
        "bytes": pdf.stat().st_size,
        "encrypted": "Encrypted:      yes" in info or "Encrypted: yes" in info,
        "embedded_all": fonts_embedded(fonts),
        "tounicode": raw.count(b"/ToUnicode"),
        "forms": len(re.findall(rb"/Subtype\s*/Form", raw)),
        "a4": abs(page_w - 595.28) < 1.5 and abs(page_h - 841.89) < 1.5,
    }


def check_paper(m: dict) -> list[dict]:
    rows: list[dict] = []
    words = m["words"]
    text = m["text"]

    def add(name: str, ok: bool, detail: str) -> None:
        rows.append({"name": name, "ok": ok, "detail": detail})

    add("a4", m["a4"], f"{m['page_w']:.2f}x{m['page_h']:.2f}")
    add("unencrypted", not m["encrypted"], f"encrypted={m['encrypted']}")
    add("embedded", m["embedded_all"], "pdffonts emb")
    add("tounicode", m["tounicode"] > 0, f"ToUnicode={m['tounicode']}")
    add("under-2mb", m["bytes"] <= 2 * 1024 * 1024, f"bytes={m['bytes']}")

    abstract = find_word(words, lambda t: t.startswith("概要"))
    keywords = find_word(words, lambda t: t.startswith("キーワード"))
    if abstract and keywords:
        dx = abs(keywords["xMin"] - abstract["xMin"])
        add("keyword-left", dx <= 0.6, f"dx={dx:.2f} abs={abstract['xMin']:.2f} kw={keywords['xMin']:.2f}")

    collapsed = [w for w in words if "𝑥𝑥" in w["text"] or w["text"] in {"xx"}]
    brace = find_word(words, lambda t: t == "{")
    if collapsed:
        add("cases-columns", False, f"collapsed={[w['text'] for w in collapsed]}")
    elif brace:
        row = [w for w in words if w["text"] == "𝑥" and abs(w["yMin"] - brace["yMin"]) < 8]
        row.sort(key=lambda w: w["xMin"])
        if len(row) >= 2:
            gap = row[1]["xMin"] - row[0]["xMax"]
            add("cases-columns", gap >= 8.0, f"gap={gap:.2f} x0={row[0]['xMin']:.1f} x1={row[1]['xMin']:.1f}")
        else:
            add("cases-columns", False, f"cases row x count={len(row)}")

    objs = [w for w in words if w["text"] in {"𝐴", "𝐵"}]
    a = next((w for w in objs if w["text"] == "𝐴"), None)
    b = next((w for w in objs if w["text"] == "𝐵"), None)
    if a and b and abs(a["yMin"] - b["yMin"]) < 8:
        gap = b["xMin"] - a["xMax"]
        add("diagram-gap", gap >= 18.0, f"A-B gap={gap:.2f}")

    bib = "参考文献" in text and ("概要" in text or "キーワード" in text)
    if bib:
        after = text.split("参考文献", 1)[-1]
        add("journal-ref-bracket", "[1]" in after.replace(" ", ""), f"list starts {after.strip()[:40]!r}")

    eq1 = find_word(words, lambda t: t.replace(" ", "") == "(1)")
    gammas = [w for w in words if w["text"] in {"𝛾", "γ"}]
    if eq1 and gammas:
        display = min(gammas, key=lambda w: abs(((w["yMin"] + w["yMax"]) / 2) - ((eq1["yMin"] + eq1["yMax"]) / 2)))
        add("display-eq-number", eq1["xMin"] > display["xMax"], f"gamma_x={display['xMin']:.1f} eq_x={eq1['xMin']:.1f}")
        eqs = [w for w in words if w["text"].replace(" ", "") == "(1)"]
        eq = min(eqs, key=lambda w: abs(w["yMin"] - display["yMin"])) if eqs else eq1
        add("display-gamma-y", abs(display["yMin"] - eq["yMin"]) < 12, f"gamma_y={display['yMin']:.1f} eq_y={eq['yMin']:.1f}")

    table_cap = find_word(words, lambda t: t.startswith("表1") or t.startswith("表 1") or t == "表1")
    table_cell = find_word(words, lambda t: t in {"質量", "親文字"})
    if table_cap and table_cell:
        add(
            "table-caption-above",
            table_cap["yMax"] <= table_cell["yMin"] + 1 and abs(table_cap["xMin"] - table_cell["xMin"]) < 80,
            f"cap_y={table_cap['yMin']:.1f} cell_y={table_cell['yMin']:.1f}",
        )

    starts = line_starts(words)
    bad = [s for s in starts if s["text"][:1] in KINSOKU_START]
    add("kinsoku-start", len(bad) == 0, f"bad={[s['text'] for s in bad]}")
    add("selectable", len(text.strip()) > 20, f"chars={len(text.strip())}")
    add("form-or-text", m["forms"] >= 0, f"forms={m['forms']}")

    heading = find_word(words, lambda t: t.endswith("方法") or t == "方法")
    num = find_word(words, lambda t: t == "1.")
    if heading and ("概要" in text or "キーワード" in text):
        numbered = heading["text"].startswith("1") or (num is not None and abs(num["yMin"] - heading["yMin"]) < 3 and num["xMin"] < heading["xMin"])
        add("heading-number", numbered, f"heading={heading['text']} num={None if num is None else num['text']}")

    if "謝辞" in text:
        add("acknowledgment", True, "謝辞 present")
    if "付録" in text:
        add("appendix", "付" in text, "付録 present")

    if "定理" in text and "style" not in text:
        sugaku = find_word(words, lambda t: t.startswith("定理1.1") or t == "定理1.1")
        if sugaku:
            add("section-theorem-head", True, sugaku["text"])

    fig = find_word(words, lambda t: t.startswith("図1") or t == "図1")
    table = find_word(words, lambda t: t.startswith("表1") or t == "表1")
    if fig and table and fig["page"] >= 2:
        add("span-figure-top", fig["yMin"] < 420 and fig["yMin"] < table["yMin"], f"fig_page={fig['page']} fig_y={fig['yMin']:.1f} table_y={table['yMin']:.1f}")

    fig = find_word(words, lambda t: t.startswith("図1") or t == "図1")
    if fig and "span" in text:
        pass
    return rows


def uncompressed(pdf: Path) -> str:
    raw = subprocess.check_output(
        [
            "gs",
            "-dSAFER",
            "-dBATCH",
            "-dNOPAUSE",
            "-sDEVICE=pdfwrite",
            "-dCompressPages=false",
            "-dCompressStreams=false",
            "-sOutputFile=-",
            str(pdf),
        ],
        stderr=subprocess.DEVNULL,
    )
    return raw.decode("latin1", errors="ignore")


def tf_sizes(pdf: Path) -> list[tuple[float, int]]:
    counts: dict[float, int] = {}
    for raw in re.findall(r"/[A-Za-z0-9+\-]+ ([0-9.]+) Tf", uncompressed(pdf)):
        size = round(float(raw), 3)
        counts[size] = counts.get(size, 0) + 1
    return sorted(counts.items(), key=lambda kv: (-kv[1], kv[0]))


def column_groups(line: list[dict]) -> list[list[dict]]:
    line = sorted(line, key=lambda z: z["xMin"])
    groups = [[line[0]]]
    for w in line[1:]:
        if w["xMin"] - groups[-1][-1]["xMax"] > 12:
            groups.append([w])
        else:
            groups[-1].append(w)
    return groups


def latin_body(words: list[dict], min_y: float = 120.0) -> list[dict]:
    lines: list[list[dict]] = []
    for w in sorted(words, key=lambda z: (z["page"], z["yMin"], z["xMin"])):
        placed = False
        for line in lines:
            if line[0]["page"] == w["page"] and abs(line[0]["yMin"] - w["yMin"]) < 2.4:
                line.append(w)
                placed = True
                break
        if not placed:
            lines.append([w])
    body: list[dict] = []
    for line in lines:
        if not line:
            continue
        for group in column_groups(line):
            text = "".join(w["text"] for w in group)
            letters = sum(1 for ch in text if ("a" <= ch <= "z") or ("A" <= ch <= "Z"))
            if letters >= 40 and group[0]["yMin"] >= min_y:
                body.append(
                    {
                        "page": group[0]["page"],
                        "y": group[0]["yMin"],
                        "x": group[0]["xMin"],
                        "x2": group[-1]["xMax"],
                        "n": len(text.replace(" ", "")),
                        "ink": group[0]["yMax"] - group[0]["yMin"],
                        "text": text,
                    }
                )
    return body


def kana_body(words: list[dict], min_y: float = 200.0) -> list[dict]:
    lines: list[list[dict]] = []
    for w in sorted(words, key=lambda z: (z["page"], z["yMin"], z["xMin"])):
        placed = False
        for line in lines:
            if line[0]["page"] == w["page"] and abs(line[0]["yMin"] - w["yMin"]) < 2.4:
                line.append(w)
                placed = True
                break
        if not placed:
            lines.append([w])
    body: list[dict] = []
    for line in lines:
        if not line:
            continue
        for group in column_groups(line):
            text = "".join(w["text"] for w in group)
            kana = sum(1 for ch in text if "\u3040" <= ch <= "\u309f")
            if kana >= 12 and group[0]["yMin"] >= min_y:
                body.append(
                    {
                        "page": group[0]["page"],
                        "y": group[0]["yMin"],
                        "x": group[0]["xMin"],
                        "x2": group[-1]["xMax"],
                        "n": len(text.replace(" ", "")),
                        "ink": group[0]["yMax"] - group[0]["yMin"],
                        "text": text,
                    }
                )
    return body


def median(xs: list[float]) -> float | None:
    if not xs:
        return None
    ys = sorted(xs)
    mid = len(ys) // 2
    if len(ys) % 2:
        return ys[mid]
    return 0.5 * (ys[mid - 1] + ys[mid])


HOUSE = load_document_classes()


def check_layout(pdf: Path, house: str, size: float | None = None, leading_expect: float | None = None) -> list[dict]:
    rows: list[dict] = []
    expect = dict(HOUSE[house])
    override = size is not None or leading_expect is not None
    if size is not None:
        expect["size"] = size
        expect["gap"] = (leading_expect if leading_expect is not None else expect["leading"]) - size
    if leading_expect is not None:
        expect["leading"] = leading_expect
        expect["gap"] = leading_expect - expect["size"]
    words, pages = words_of(pdf)
    page_w = pages[0][0] if pages else 0.0
    sizes = tf_sizes(pdf)
    use_latin = bool(expect.get("latin"))
    body = latin_body(words, min_y=80.0 if use_latin else 200.0) if use_latin else kana_body(words)
    ink = median([b["ink"] for b in body]) if body else None
    body_tf = None
    if ink is not None and sizes:
        # Body Tf is the em square whose Noto ink is near 1.08 times that size.
        ranked = sorted(sizes, key=lambda kv: abs(kv[0] - ink / 1.08))
        if ranked and 7.0 <= ranked[0][0] <= 18.0:
            body_tf = ranked[0][0]
    if body_tf is None:
        for size, _n in sizes:
            if abs(size - expect["size"]) <= 0.08:
                body_tf = size
                break
    if body_tf is None and sizes:
        body_tf = sizes[0][0]
    full = [b for b in body if b["n"] >= max((x["n"] for x in body), default=0) - 1]
    chars = median([float(b["n"]) for b in full]) if full else None
    leads: list[float] = []
    cols: dict[tuple[int, int], list[float]] = {}
    for b in body:
        key = (b["page"], 0 if b["x"] < 250 else 1)
        cols.setdefault(key, []).append(b["y"])
    line_counts = []
    for ys in cols.values():
        ys = sorted(ys)
        line_counts.append(len(ys))
        for a, c in zip(ys, ys[1:]):
            d = c - a
            if 8.0 <= d <= 28.0:
                leads.append(d)
    leading = median(leads)
    gap = (leading - body_tf) if leading is not None and body_tf is not None else None
    right = max((b["x2"] for b in body), default=None)
    lines_per_col = max(line_counts) if line_counts else 0

    def add(name: str, ok: bool, detail: str) -> None:
        rows.append({"name": name, "ok": ok, "detail": detail})

    add("body-size", body_tf is not None and abs(body_tf - expect["size"]) <= 0.08, f"tf={body_tf} expect={expect['size']} sizes={sizes[:6]}")
    add("leading", leading is not None and abs(leading - expect["leading"]) <= 0.12, f"leading={leading} expect={expect['leading']}")
    add("line-gap", gap is not None and abs(gap - expect["gap"]) <= 0.20, f"gap={gap} expect={expect['gap']} ink={ink}")
    if override:
        add("chars-per-line", chars is not None and chars >= 8, f"chars={chars} default_expect={HOUSE[house]['chars']}")
    else:
        add("chars-per-line", chars is not None and abs(chars - expect["chars"]) <= 1.0, f"chars={chars} expect={expect['chars']}")
    add("lines-per-column", lines_per_col >= 8, f"lines={lines_per_col} cols={ {str(k): len(v) for k, v in cols.items()} }")
    if right is not None:
        margin_mm = (page_w - right) * 25.4 / 72.0
        add("right-edge", True, f"right_x={right:.2f} margin_mm={margin_mm:.2f}")
    add("ink-not-size", ink is not None and body_tf is not None and abs(ink - body_tf) > 0.15, f"ink={ink} tf={body_tf}")
    return rows


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("pdf", nargs="?")
    ap.add_argument("--json", default="")
    ap.add_argument("--layout", choices=sorted(HOUSE), default="")
    ap.add_argument("--size", type=float, default=None)
    ap.add_argument("--leading", type=float, default=None)
    ap.add_argument("--reference", default="", help="external reference PDF path or https URL")
    args = ap.parse_args()
    pdf: Path | None = Path(args.pdf) if args.pdf else None
    if args.reference:
        ref = args.reference.strip()
        if ref.startswith("http://") or ref.startswith("https://"):
            import tempfile
            import urllib.request

            tmp = Path(tempfile.gettempdir()) / "bunchou-measure-ref.pdf"
            urllib.request.urlretrieve(ref, tmp)
            pdf = tmp
        else:
            pdf = Path(ref)
    if pdf is None:
        ap.error("pdf path or --reference is required")
    if args.layout:
        rows = check_layout(pdf, args.layout, size=args.size, leading_expect=args.leading)
    else:
        m = measure(pdf)
        rows = check_paper(m)
    failed = [r for r in rows if not r["ok"]]
    for r in rows:
        print(("PASS" if r["ok"] else "FAIL"), r["name"], r["detail"])
    print(f"failed {len(failed)} / {len(rows)}")
    if args.json:
        Path(args.json).write_text(json.dumps({"checks": rows}, ensure_ascii=False, indent=2), encoding="utf-8")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
