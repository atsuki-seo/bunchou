#!/usr/bin/env python3
"""Attach spec quotes, manuscripts, observations, and fail conditions to coverage rows."""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def manuscript_for(family: str, item: dict) -> str | None:
    if item.get("status") == "意図的スキップ":
        return None
    if family == "uml" and item["id"] == "UM-L01":
        return "examples/coverage-uml.bch"
    folder = "uml-corpus" if family == "uml" else "tikz-corpus"
    return f"fixtures/{folder}/cli/{item['id']}.bch"


def apply(family: str) -> None:
    matrix_path = ROOT / "docs" / f"{family}-coverage-matrix.json"
    claims_path = ROOT / "docs" / f"{family}-spec-claims.json"
    matrix = json.loads(matrix_path.read_text(encoding="utf-8"))
    claims = {row["id"]: row for row in json.loads(claims_path.read_text(encoding="utf-8"))}
    if family == "uml":
        matrix["reference_impl"] = (
            "none; UML 2.5.1 is normative. PlantUML SVG is an optional "
            "secondary observation. Graphviz is not used."
        )
        matrix["primary_oracle"] = "CLI PDF drawing semantics and fail-closed exit codes"
        matrix["secondary_oracle"] = "PlantUML SVG geometry when the observer runs"
    else:
        matrix["reference_impl"] = "TeX Live pgf/tikz via LuaLaTeX standalone"
        matrix["primary_oracle"] = "CLI PDF drawing semantics and fail-closed exit codes"
        matrix["secondary_oracle"] = "LuaLaTeX standalone page size; manual wins on disagreement"
    for item in matrix["items"]:
        claim = claims[item["id"]]
        item["spec_quote"] = claim.get("quote") or claim.get("claim")
        item["spec_clause"] = claim.get("spec_clause") or claim.get("spec_section")
        item["observation"] = claim["observation"]
        item["fail_if"] = claim["fail_if"]
        live = item.get("status") != "意図的スキップ" and not item["id"].startswith("UM-N")
        if live:
            item["observation"] = (
                item["observation"].rstrip()
                + " Internal labels stay inside the drawn shape, labels do not overlap,"
                + " label ink does not touch a stroke, and the layout box matches the drawn shape."
            )
            item["fail_if"] = (
                item["fail_if"].rstrip()
                + " Also fail if an internal label leaves its shape, two labels overlap,"
                + " label ink touches a stroke, or the layout box disagrees with the drawn shape."
            )
        item["manuscript"] = manuscript_for(family, item)
        if item.get("status") == "意図的スキップ":
            item["primary_oracle"] = "skip"
            item["secondary_oracle"] = None
        elif item["id"].startswith("UM-N"):
            item["primary_oracle"] = "fail-closed"
            item["secondary_oracle"] = None
        else:
            item["primary_oracle"] = "cli-pdf-semantics"
            item["secondary_oracle"] = (
                "plantuml-svg-geometry" if family == "uml" else "lualatex-page-size"
            )
        if family == "tikz" and claim.get("spec_section"):
            item["manual"] = claim["spec_section"]
        if family == "uml" and claim.get("spec_clause"):
            item["manual"] = f"UML 2.5.1 {claim['spec_clause']}"
    matrix_path.write_text(json.dumps(matrix, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"applied {family} claims to {len(matrix['items'])} rows")


def main() -> int:
    apply("uml")
    apply("tikz")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
