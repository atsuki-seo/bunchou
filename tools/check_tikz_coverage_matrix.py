#!/usr/bin/env python3
"""Fail when a live TikZ coverage row lacks a claim, manuscript, or skip reason."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MATRIX = ROOT / "docs" / "tikz-coverage-matrix.json"


def main() -> int:
    matrix = json.loads(MATRIX.read_text(encoding="utf-8"))
    failed = 0
    ids = set()
    for item in matrix["items"]:
        if item["id"] in ids:
            print("FAIL duplicate id", item["id"])
            failed += 1
        ids.add(item["id"])
        if item["status"] == "意図的スキップ":
            if not item.get("skip_reason"):
                print("FAIL skip without reason", item["id"])
                failed += 1
            continue
        for key in ("spec_quote", "manuscript", "observation", "fail_if", "primary_oracle"):
            if not item.get(key):
                print("FAIL missing", key, item["id"])
                failed += 1
        manuscript = ROOT / item.get("manuscript", "")
        if item.get("manuscript") and not manuscript.is_file():
            print("FAIL missing manuscript", manuscript)
            failed += 1
        if "--implemented" in sys.argv and item["status"] != "実装済み":
            print("FAIL not implemented", item["id"], item["status"])
            failed += 1
    print(("PASS" if failed == 0 else "FAIL"), f"rows={len(matrix['items'])} failed={failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
