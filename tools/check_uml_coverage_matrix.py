#!/usr/bin/env python3
"""Fail when a live UML coverage row lacks a corpus file, oracle, or skip reason."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MATRIX = ROOT / "docs" / "uml-coverage-matrix.json"
CORPUS = ROOT / "fixtures" / "uml-corpus"
EXPECTED = CORPUS / "expected.json"


def main() -> int:
    matrix = json.loads(MATRIX.read_text(encoding="utf-8"))
    expected = json.loads(EXPECTED.read_text(encoding="utf-8"))
    failed = 0
    ids = set()
    tests = set()
    for item in matrix["items"]:
        if item["id"] in ids:
            print("FAIL duplicate id", item["id"])
            failed += 1
        ids.add(item["id"])
        if item["test_id"] in tests:
            print("FAIL duplicate test_id", item["test_id"])
            failed += 1
        tests.add(item["test_id"])
        if item["status"] == "意図的スキップ":
            if not item.get("skip_reason"):
                print("FAIL skip without reason", item["id"])
                failed += 1
            continue
        if not item.get("oracle"):
            print("FAIL empty oracle", item["id"])
            failed += 1
        for key in ("spec_quote", "manuscript", "observation", "fail_if", "primary_oracle"):
            if item["id"] in {"UM-N02", "UM-N03", "UM-N04"} and key == "spec_quote":
                if not item.get("fail_if"):
                    print("FAIL missing fail_if", item["id"])
                    failed += 1
                continue
            if not item.get(key):
                print("FAIL missing", key, item["id"])
                failed += 1
        if item.get("manuscript"):
            manuscript = ROOT / item["manuscript"]
            if item["id"] != "UM-L01" and not manuscript.is_file() and "cli" not in str(manuscript):
                pass
            if not manuscript.is_file():
                print("FAIL missing manuscript", manuscript)
                failed += 1
        spec = expected.get(item["test_id"])
        if spec is None:
            print("FAIL missing expected", item["test_id"])
            failed += 1
            continue
        if "cli-manuscript" in item["oracle"]:
            manuscript = ROOT / spec.get("manuscript", "")
            if not manuscript.is_file():
                print("FAIL missing manuscript", manuscript)
                failed += 1
            continue
        source = CORPUS / f"{item['test_id']}.uml"
        if not source.is_file():
            print("FAIL missing corpus", source.name)
            failed += 1
    if "--implemented" in sys.argv:
        for item in matrix["items"]:
            if item["status"] == "意図的スキップ":
                continue
            if item["status"] != "実装済み":
                print("FAIL not implemented", item["id"], item["status"])
                failed += 1
    print(("PASS" if failed == 0 else "FAIL"), f"rows={len(matrix['items'])} failed={failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
