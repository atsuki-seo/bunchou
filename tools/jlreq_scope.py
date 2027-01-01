#!/usr/bin/env python3
"""Freeze the JLREQ compliance range and keep the traceability matrix in sync.

The corpus stays at ~/Documents/jlreq-corpus. This script writes item IDs,
manuscripts, and oracle text. It does not copy NOTE prose into the repository.
"""
from __future__ import annotations

import argparse
import json
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CORPUS = Path(os.environ.get("JLREQ_CORPUS", str(Path.home() / "Documents" / "jlreq-corpus")))
SCOPE_PATH = ROOT / "docs" / "jlreq-scope.json"
MATRIX_PATH = ROOT / "docs" / "jlreq-traceability.json"
FIXTURES = ROOT / "fixtures" / "jlreq"

MUST_NOT_MARKS = ("してはならない", "掛けてはならない")
PRINCIPLE_MARKS = (
    "原則として",
    "のが原則",
    "が原則である",
    "を原則とする",
    "原則である",
    "ことが原則",
    "が原則",
)
# Same prohibition strength as してはならない, without that exact phrase.
PROHIBITION_MARKS = ("分割禁止",)

EXCLUDE = {
    "note-n68": "JIS X 4051 wording, kept as a reference only",
    "note-n103": "historical note about the 当用漢字表, not a composition rule",
    "note-n163": "hanging punctuation stays a profile choice",
}

AUTHOR_GAPS = {
    "requirement-p0790": "no superscript notation",
    "requirement-p0808": "no furiwake notation",
    "requirement-p0824": "no jidori notation",
    "note-n151": "no jidori notation",
    "requirement-p1138": "no cut-in heading notation",
    "requirement-p1152": "no column-spanning heading notation",
    "note-n212": "no subtitle notation",
    "class-cl-21": "no superscript notation",
}

SUPPORTING_TABLES = (1, 2, 3, 6)
OPEN_TABLES = (4, 5)

EXEMPLAR = {
    "cl-01": "「",
    "cl-02": "」",
    "cl-03": "‐",
    "cl-04": "？",
    "cl-05": "・",
    "cl-06": "。",
    "cl-07": "、",
    "cl-08": "—",
    "cl-09": "々",
    "cl-10": "ー",
    "cl-11": "っ",
    "cl-12": "¥",
    "cl-13": "°",
    "cl-14": "\u3000",
    "cl-15": "あ",
    "cl-16": "ア",
    "cl-17": "＝",
    "cl-18": "＋",
    "cl-19": "漢",
    "cl-24": "2",
    "cl-25": "%",
    "cl-26": " ",
    "cl-27": "A",
}

CLOSED_CHECKS = {
    "layout-p0228": ["layout-p0228 integer line length"],
    "layout-p0290": ["layout-p0290 line positions"],
    "layout-p0300": ["layout-p0300 solid character positions"],
    "layout-p0308": ["cell-t1-cl-07-cl-19", "cell-t1-cl-06-cl-19"],
    "layout-p0310": ["table1 line-head cl-06", "table1 line-end cl-01"],
    "requirement-p0106": ["requirement-p0106 solid setting"],
    "requirement-p0334": ["requirement-p0334 running head folio position"],
    "requirement-p0416": ["cell-t1-cl-19-cl-01 paint gap with half-em aki and open offset"],
    "requirement-p0418": ["cell-t1-cl-07-cl-19"],
    "requirement-p0420": ["cell-t1-cl-06-cl-19"],
    "requirement-p0422": ["cell-t1-cl-19-cl-01 paint gap with half-em aki and open offset"],
    "requirement-p0424": ["cell-t1-cl-02-cl-19"],
    "requirement-p0426": ["cell-t1-cl-05-cl-19"],
    "requirement-p0428": ["requirement-p0428 comma middle exceptional solid"],
    "requirement-p0430": ["requirement-p0430 vertical kanji comma solid"],
    "requirement-p0432": ["requirement-p0432 vertical kanji middle solid"],
    "requirement-p0474": [
        "requirement-p0474 line-head cl-02",
        "requirement-p0474 line-head cl-03",
        "requirement-p0474 line-head cl-04",
        "requirement-p0474 line-head cl-05",
        "requirement-p0474 line-head cl-09",
        "requirement-p0474 line-head cl-10",
        "requirement-p0474 line-head cl-11",
        "requirement-p0474 line-head cl-29",
    ],
    "requirement-p0476": ["requirement-p0476 line-end cl-28 warichu unit", "table1 line-end cl-01"],
    "requirement-p0480": ["requirement-p0480 warichu does not split"],
    "requirement-p0486": ["requirement-p0906 digits do not split"],
    "requirement-p0494": ["requirement-p0650 mono ruby does not split"],
    "requirement-p0546": ["requirement-p0546 proportional Latin"],
    "requirement-p0558": ["requirement-p0558 tate-chu-yoko reduced digits"],
    "requirement-p0616": ["requirement-p0616 ruby half size"],
    "requirement-p0622": ["requirement-p0622 ruby above base horizontal"],
    "requirement-p0630": ["requirement-p0630 mono ruby centered"],
    "requirement-p0650": ["requirement-p0650 mono ruby does not split"],
    "requirement-p0658": ["requirement-p0658 group ruby does not split"],
    "requirement-p0670": [
        "requirement-p0670 ruby hang limit (ruby-jukugo-short)",
        "requirement-p0670 ruby hang limit (ruby-jukugo-long)",
    ],
    "requirement-p0680": ["requirement-p0680 ruby does not hang into aki"],
    "requirement-p0730": ["kihon-hanmen first-line indent"],
    "requirement-p0736": ["requirement-p0736 flush after heading"],
    "requirement-p0746": ["requirement-p0746 center align"],
    "requirement-p0748": ["layout-p0300 solid character positions"],
    "requirement-p0750": ["requirement-p0750 end align"],
    "requirement-p0752": ["requirement-p0528 justify filled measure"],
    "requirement-p0842": ["requirement-p0842 last line stays solid"],
    "requirement-p0348": ["requirement-p0348 running head content"],
    "requirement-p0356": ["requirement-p0356 running head direction"],
    "requirement-p0358": ["requirement-p0358 running head on pages"],
    "requirement-p0374": ["requirement-p0374 folio on pages"],
    "requirement-p0434": ["cell-t1-cl-02-cl-01", "cell-t1-cl-01-cl-01 solid half-em frames"],
    "requirement-p0436": ["cell-t1-cl-02-cl-19"],
    "requirement-p0438": ["cell-t1-cl-07-cl-19"],
    "requirement-p0440": ["cell-t1-cl-02-cl-01"],
    "requirement-p0442": ["cell-t1-cl-02-cl-01"],
    "requirement-p0444": ["cell-t1-cl-01-cl-01 solid half-em frames"],
    "requirement-p0446": ["requirement-p0446 close close solid"],
    "requirement-p0448": ["requirement-p0448 close middle quarter"],
    "requirement-p0450": ["requirement-p0450 middle open quarter"],
    "requirement-p0456": ["requirement-p0456 wrap opening bracket tentsuki"],
    "requirement-p0462": ["requirement-p0462 divide fullwidth", "requirement-p0462 divide before solid"],
    "requirement-p0472": [
        "requirement-p0472 hyphen solid",
        "requirement-p0472 hyphen quarter width",
        "requirement-p0472 hyphen open half aki",
        "requirement-p0472 hyphen middle quarter aki",
        "requirement-p0472 en dash half width",
        "requirement-p0472 double hyphen half width",
        "requirement-p0472 wave dash full width",
    ],
    "requirement-p0478": ["requirement-p0478 line-end cl-02 leftover"],
    "requirement-p0508": ["requirement-p0658 group ruby does not split"],
    "requirement-p0528": ["requirement-p0528 filled line measure"],
    "requirement-p0562": ["requirement-p0562 latin word does not split"],
    "requirement-p0574": ["cell-t1-cl-07-cl-19"],
    "requirement-p0906": ["requirement-p0906 digits do not split"],
}

DEFAULT_MANUSCRIPT = {
    "layout": "fixtures/jlreq/kihon-hanmen.bch",
    "kinsoku": "fixtures/jlreq/kinsoku-period.bch",
    "spacing": "fixtures/jlreq/spacing-pairs.bch",
    "ruby": "fixtures/jlreq/ruby-mono.bch",
    "furniture": "fixtures/jlreq/furniture.bch",
    "justify": "fixtures/jlreq/justify-adjust.bch",
    "class": "fixtures/jlreq/class-exemplars.bch",
    "table1": "fixtures/jlreq/table1-pairs.bch",
    "table2": "fixtures/jlreq/table2-breaks.bch",
    "table3": "fixtures/jlreq/justify-adjust.bch",
    "table6": "fixtures/jlreq/justify-adjust.bch",
    "figure": "fixtures/jlreq/kihon-hanmen.bch",
}

CLASS_MANUSCRIPT = {
    "class-cl-20": "fixtures/jlreq/heading-note.bch",
    "class-cl-22": "fixtures/jlreq/ruby-mono.bch",
    "class-cl-23": "fixtures/jlreq/ruby-jukugo-short.bch",
    "class-cl-28": "fixtures/jlreq/warichu.bch",
    "class-cl-29": "fixtures/jlreq/warichu.bch",
    "class-cl-30": "fixtures/jlreq/tatechuyoko.bch",
}


def item_body(iid: str, kind: str) -> str:
    text = (CORPUS / "corpus" / "items" / f"{iid}.md").read_text(encoding="utf-8")
    if kind == "figure":
        return text
    if "## 本文" in text:
        return text.split("## 本文", 1)[1].split("## 来歴", 1)[0]
    return text


def modality_of(body: str) -> str | None:
    must = any(mark in body for mark in MUST_NOT_MARKS) or any(mark in body for mark in PROHIBITION_MARKS)
    prin = any(mark in body for mark in PRINCIPLE_MARKS)
    if must:
        return "must-not"
    if prin:
        return "principle"
    return None


def load_registry() -> list[dict]:
    return json.loads((CORPUS / "corpus" / "registry.json").read_text(encoding="utf-8"))["items"]


def load_inventory() -> dict:
    return json.loads((CORPUS / "inventory" / "inventory.json").read_text(encoding="utf-8"))


def load_table(n: int) -> dict:
    return json.loads((CORPUS / "inventory" / "tables" / f"table{n}.visual.json").read_text(encoding="utf-8"))


def cited_figure_ids(bodies: list[str], inventory: dict) -> list[str]:
    figno_to_ids: dict[str, list[str]] = {}
    for fig in inventory["figures"]:
        fid = fig["id"]
        item_id = fid if fid.startswith("fig-") else f"fig-{fid}"
        figno_to_ids.setdefault(str(fig.get("figno")), []).append(item_id)
    found: list[str] = []
    for body in bodies:
        for num in re.findall(r"図([0-9]+)", body):
            for item_id in figno_to_ids.get(num, []):
                if item_id not in found:
                    found.append(item_id)
    return found


def cell_ids_for_table(n: int) -> list[str]:
    table = load_table(n)
    ids: list[str] = []
    columns = table["columns"]
    for row in table["rows"]:
        row_id = row["row"]
        for col in columns:
            ids.append(f"cell-t{n}-{row_id}-{col}")
        if "line-end" not in columns and n in (2, 6):
            pass
    # Keep only IDs that exist in the registry.
    registry_ids = {item["id"] for item in load_registry()}
    return [cid for cid in ids if cid in registry_ids]


def previous_rows() -> dict[str, dict]:
    if not MATRIX_PATH.exists():
        return {}
    data = json.loads(MATRIX_PATH.read_text(encoding="utf-8"))
    return {row["id"]: row for row in data.get("items") or []}


def manuscript_for(iid: str, role: str, prev: dict | None) -> str | None:
    if iid in AUTHOR_GAPS:
        return None
    if iid in CLASS_MANUSCRIPT:
        return CLASS_MANUSCRIPT[iid]
    if prev and prev.get("manuscript") and prev.get("status") == "closed":
        return prev["manuscript"]
    if role == "class":
        return DEFAULT_MANUSCRIPT["class"]
    if iid.startswith("cell-t1-"):
        return DEFAULT_MANUSCRIPT["table1"]
    if iid.startswith("cell-t2-"):
        return DEFAULT_MANUSCRIPT["table2"]
    if iid.startswith("cell-t3-"):
        return DEFAULT_MANUSCRIPT["table3"]
    if iid.startswith("cell-t6-"):
        return DEFAULT_MANUSCRIPT["table6"]
    if role == "figure":
        return DEFAULT_MANUSCRIPT["figure"]
    if "ruby" in iid or iid.startswith("requirement-p06"):
        return DEFAULT_MANUSCRIPT["ruby"]
    if iid.startswith("requirement-p03") or iid.startswith("requirement-p04"):
        return DEFAULT_MANUSCRIPT["spacing"]
    return DEFAULT_MANUSCRIPT["layout"]


def oracle_for(iid: str, role: str, cell_value: str | None, prev: dict | None) -> str:
    if prev and prev.get("oracle") and prev.get("status") == "closed":
        return prev["oracle"]
    if iid in AUTHOR_GAPS:
        return f"author-gap: {AUTHOR_GAPS[iid]}"
    if role == "class":
        return "PDF paints the class exemplar glyph named on this row"
    if role == "cell":
        value = cell_value or "empty"
        return f"PDF paint or break matches appendix cell value {value}"
    if role == "figure":
        return "PDF paint follows the Japanese figure image for this item"
    return "PDF paint matches the landed NOTE row"


def classify_scope() -> dict:
    registry = load_registry()
    inventory = load_inventory()
    prev = previous_rows()
    normative: list[dict] = []
    excluded: list[dict] = []
    bodies: list[str] = []
    for item in registry:
        iid = item["id"]
        kind = item.get("kind") or ""
        if kind in {"figure", "term", "appendix-cell", "appendix-a"}:
            continue
        body = item_body(iid, kind)
        modality = modality_of(body)
        if not modality:
            continue
        if iid in EXCLUDE:
            excluded.append({"id": iid, "reason": EXCLUDE[iid]})
            continue
        normative.append({"id": iid, "kind": kind, "modality": modality, "title": item.get("title") or iid})
        bodies.append(body)

    class_ids = [item["id"] for item in registry if item["id"].startswith("class-cl-")]
    cell_ids: list[str] = []
    for n in SUPPORTING_TABLES:
        cell_ids.extend(cell_ids_for_table(n))
    figure_ids = cited_figure_ids(bodies, inventory)
    retained_closed = [
        iid
        for iid, row in prev.items()
        if row.get("status") == "closed" and iid not in {row["id"] for row in normative}
    ]
    return {
        "edition": "NOTE-jlreq-20200811",
        "corpus": "~/Documents/jlreq-corpus",
        "rule": (
            "Normative rows whose Japanese NOTE body has must-not or principle strength, "
            "plus supporting character classes, Appendix tables 1/2/3/6 cells, and figures cited by those rows. "
            "Desirable, may, tables 4/5, and hanging punctuation stay in docs/jlreq-open-choices.md."
        ),
        "normative": normative,
        "class_ids": class_ids,
        "cell_ids": cell_ids,
        "figure_ids": figure_ids,
        "retained_closed_ids": retained_closed,
        "excluded": excluded,
        "open_tables": [f"table{n}" for n in OPEN_TABLES],
        "counts": {
            "corpus_items": len(registry),
            "normative": len(normative),
            "classes": len(class_ids),
            "cells": len(cell_ids),
            "figures": len(figure_ids),
            "retained_closed": len(retained_closed),
        },
    }


def cell_value(iid: str) -> str:
    match = re.fullmatch(r"cell-t(\d+)-(.+)-(.+)", iid)
    if not match:
        return ""
    table = load_table(int(match.group(1)))
    row_id, col = match.group(2), match.group(3)
    for row in table["rows"]:
        if row["row"] == row_id:
            return row["cells"].get(col, "")
    return ""


def build_matrix(scope: dict) -> dict:
    prev = previous_rows()
    items: list[dict] = []

    def add(iid: str, role: str, modality: str, requirement: str) -> None:
        old = prev.get(iid)
        gap = AUTHOR_GAPS.get(iid)
        manuscript = None if gap else manuscript_for(iid, role, old)
        status = "author-gap" if gap else (old.get("status") if old and old.get("status") in {"closed", "open"} else "open")
        if old and old.get("status") == "closed" and not gap:
            status = "closed"
        row = {
            "id": iid,
            "role": role,
            "modality": modality,
            "requirement": requirement,
            "status": status,
            "oracle": oracle_for(iid, role, cell_value(iid) if role == "cell" else None, old),
        }
        if manuscript:
            row["manuscript"] = manuscript
        if gap:
            row["gap"] = gap
        checks = CLOSED_CHECKS.get(iid) or (old.get("check_ids") if old else None)
        if checks:
            row["check_ids"] = checks
        if old and old.get("unit"):
            row["unit"] = old["unit"]
        items.append(row)

    for row in scope["normative"]:
        add(row["id"], "normative", row["modality"], row["title"])
    for iid in scope["retained_closed_ids"]:
        old = prev[iid]
        add(iid, "retained-closed", old.get("modality") or "principle", old.get("requirement") or iid)
    for iid in scope["class_ids"]:
        add(iid, "class", "class", iid)
    for iid in scope["cell_ids"]:
        add(iid, "cell", "cell", iid)
    for iid in scope["figure_ids"]:
        add(iid, "figure", "figure", iid)

    return {
        "edition": scope["edition"],
        "corpus": scope["corpus"],
        "official_promise": "docs/house-style-execution-plan.json platform_closure_ids",
        "oracle": "python3 tools/measure_jlreq.py && python3 tools/check_jlreq_oracles.py",
        "scope": "docs/jlreq-scope.json",
        "landed_ids": [row["id"] for row in items],
        "items": items,
    }


def write_covering_manuscripts() -> None:
    FIXTURES.mkdir(parents=True, exist_ok=True)
    class_lines = [
        "---",
        "profile: article-sugaku",
        "title: JLREQ class exemplars",
        "text-align: left",
        "---",
    ]
    for cid, glyph in EXEMPLAR.items():
        if glyph == " ":
            class_lines.append(f"漢 A 漢 {cid}")
        elif glyph == "\u3000":
            class_lines.append(f"漢{glyph}漢 {cid}")
        else:
            class_lines.append(f"漢{glyph}漢 {cid}")
    class_lines.append("漢｜漢《かん》漢 cl-22")
    class_lines.append("漢｜漢字《かんじ》漢 cl-23")
    class_lines.append("本文に合印[^n1]を置く。 cl-20")
    class_lines.append("本文の途中に割注〔上段｜下段〕を置く。 cl-28 cl-29")
    class_lines.append("")
    class_lines.append("[^n1]: 脚注の本文。")
    (FIXTURES / "class-exemplars.bch").write_text("\n".join(class_lines) + "\n", encoding="utf-8")

    pair_lines = [
        "---",
        "profile: article-sugaku",
        "title: JLREQ table 1 pairs",
        "text-align: left",
        "---",
    ]
    glyphs = [EXEMPLAR[cid] for cid in EXEMPLAR if EXEMPLAR[cid] not in {" ", "\u3000", "〔", "〕"}]
    for before in glyphs:
        for after in glyphs:
            pair_lines.append(f"漢{before}{after}漢")
    (FIXTURES / "table1-pairs.bch").write_text("\n".join(pair_lines) + "\n", encoding="utf-8")

    break_lines = [
        "---",
        "profile: article-sugaku",
        "title: JLREQ table 2 breaks",
        "text-align: left",
        "---",
    ]
    filler = "漢" * 40
    for before in glyphs:
        for after in glyphs:
            break_lines.append(f"{filler}{before}{after}漢")
    (FIXTURES / "table2-breaks.bch").write_text("\n".join(break_lines) + "\n", encoding="utf-8")


def check_scope(scope: dict, matrix: dict) -> list[str]:
    errors: list[str] = []
    items = {row["id"]: row for row in matrix.get("items") or []}
    expected = (
        [row["id"] for row in scope["normative"]]
        + scope["retained_closed_ids"]
        + scope["class_ids"]
        + scope["cell_ids"]
        + scope["figure_ids"]
    )
    for iid in expected:
        row = items.get(iid)
        if row is None:
            errors.append(f"missing matrix row {iid}")
            continue
        if row.get("status") == "author-gap":
            if not row.get("gap"):
                errors.append(f"{iid} author-gap without gap reason")
            continue
        if not row.get("manuscript"):
            errors.append(f"{iid} missing manuscript")
        elif not (ROOT / row["manuscript"].split("*")[0]).exists() and "*" not in row["manuscript"]:
            errors.append(f"{iid} manuscript not found: {row['manuscript']}")
        if not row.get("oracle"):
            errors.append(f"{iid} missing oracle")
    extra = set(items) - set(expected)
    for iid in sorted(extra):
        errors.append(f"out-of-scope matrix row {iid}")
    for n in OPEN_TABLES:
        leaked = [iid for iid in items if iid.startswith(f"cell-t{n}-")]
        if leaked:
            errors.append(f"table {n} cells leaked into compliance scope")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.write and not CORPUS.exists():
        raise SystemExit(f"JLREQ corpus missing: {CORPUS}")
    if args.write:
        scope = classify_scope()
        write_covering_manuscripts()
        matrix = build_matrix(scope)
        SCOPE_PATH.write_text(json.dumps(scope, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        MATRIX_PATH.write_text(json.dumps(matrix, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(json.dumps(scope["counts"], ensure_ascii=False))
        frozen = json.loads(SCOPE_PATH.read_text(encoding="utf-8"))
        matrix = json.loads(MATRIX_PATH.read_text(encoding="utf-8"))
    else:
        frozen = json.loads(SCOPE_PATH.read_text(encoding="utf-8"))
        matrix = json.loads(MATRIX_PATH.read_text(encoding="utf-8"))
        if CORPUS.exists():
            live = classify_scope()
            if frozen.get("counts") != live.get("counts"):
                print("FAIL frozen scope counts drifted from the corpus classifier")
                print("frozen", frozen.get("counts"))
                print("live", live.get("counts"))
                return 1
        else:
            print("corpus absent; checking frozen scope and matrix only")
    errors = check_scope(frozen, matrix)
    if args.check or args.write:
        for err in errors:
            print("FAIL", err)
        if errors:
            return 1
        print("PASS jlreq scope", json.dumps(frozen["counts"], ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
