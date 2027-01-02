#!/usr/bin/env python3
"""Check the frozen LATINREQ range. Does not copy Working Draft prose."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCOPE = ROOT / "docs" / "latinreq-scope.json"
MATRIX = ROOT / "docs" / "latinreq-traceability.json"
CORPUS = Path(os.environ.get("LATINREQ_CORPUS", str(Path.home() / "Documents" / "latinreq-corpus")))


def load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def check() -> None:
    scope = load(SCOPE)
    matrix = load(MATRIX)
    scope_ids = [row["id"] for row in scope["normative"]]
    matrix_ids = [row["id"] for row in matrix["items"]]
    if scope_ids != matrix_ids:
        raise SystemExit(f"scope/matrix id mismatch: {scope_ids} vs {matrix_ids}")
    for row in matrix["items"]:
        manuscript = ROOT / row["manuscript"]
        if not manuscript.is_file():
            raise SystemExit(f"missing manuscript {row['manuscript']}")
        if row.get("status") != "closed":
            raise SystemExit(f"{row['id']} is not closed")
    inventory = CORPUS / "inventory" / "inventory.json"
    if inventory.is_file():
        items = {item["id"] for item in load(inventory)["items"]}
        missing = [iid for iid in scope_ids if iid not in items]
        if missing:
            raise SystemExit(f"corpus missing frozen ids: {missing}")
    print(f"latinreq scope ok ({len(scope_ids)} rows)")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if not args.check:
        raise SystemExit("usage: latinreq_scope.py --check")
    check()


if __name__ == "__main__":
    main()
