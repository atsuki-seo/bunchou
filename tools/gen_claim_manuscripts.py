#!/usr/bin/env python3
"""Write one CLI manuscript per live UML and TikZ coverage row."""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UML_MATRIX = ROOT / "docs" / "uml-coverage-matrix.json"
TIKZ_MATRIX = ROOT / "docs" / "tikz-coverage-matrix.json"
UML_CORPUS = ROOT / "fixtures" / "uml-corpus"
TIKZ_MANIFEST = ROOT / "fixtures" / "tikz-corpus" / "manifest.json"
UML_OUT = ROOT / "fixtures" / "uml-corpus" / "cli"
TIKZ_OUT = ROOT / "fixtures" / "tikz-corpus" / "cli"


def wrap(title: str, body: str) -> str:
    return (
        "---\n"
        f"title: {title}\n"
        "---\n"
        "```bunchou-figure\n"
        f"{body.rstrip()}\n"
        f"caption: {title}\n"
        "```\n"
    )


def write_uml() -> int:
    matrix = json.loads(UML_MATRIX.read_text(encoding="utf-8"))
    UML_OUT.mkdir(parents=True, exist_ok=True)
    n = 0
    for item in matrix["items"]:
        if item["status"] == "意図的スキップ":
            continue
        if item["id"] == "UM-L01":
            continue
        source = UML_CORPUS / f"{item['test_id']}.uml"
        body = "uml:\n" + source.read_text(encoding="utf-8")
        path = UML_OUT / f"{item['id']}.bch"
        path.write_text(wrap(item["id"], body), encoding="utf-8")
        n += 1
    return n


def write_tikz() -> int:
    matrix = json.loads(TIKZ_MATRIX.read_text(encoding="utf-8"))
    manifest = json.loads(TIKZ_MANIFEST.read_text(encoding="utf-8"))
    by_id = {c["id"]: c for c in manifest["cases"]}
    TIKZ_OUT.mkdir(parents=True, exist_ok=True)
    dat = ROOT / "fixtures" / "tikz-corpus" / "plot-table-file.dat"
    if dat.is_file():
        (TIKZ_OUT / "plot-table-file.dat").write_text(dat.read_text(encoding="utf-8"), encoding="utf-8")
    n = 0
    for item in matrix["items"]:
        if item["status"] == "意図的スキップ":
            continue
        case = by_id[item["test_id"]]
        math = (case.get("math_source") or "").strip()
        pic = (case.get("picture_source") or "").strip()
        if math:
            body = "diagram:\n" + math
        else:
            body = "picture:\n" + pic
        path = TIKZ_OUT / f"{item['id']}.bch"
        path.write_text(wrap(item["id"], body), encoding="utf-8")
        n += 1
    return n


def main() -> int:
    uml = write_uml()
    tikz = write_tikz()
    print(f"wrote uml={uml} tikz={tikz}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
