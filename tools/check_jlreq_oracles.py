#!/usr/bin/env python3
"""Fail when adopted JLREQ PDF oracles in a measure.json report are not green."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ADOPTED = {
    "solid ideograph pair",
    "cell-t1-cl-19-cl-01 paint gap with half-em aki and open offset",
    "cell-t1-cl-02-cl-19",
    "cell-t1-cl-02-cl-01",
    "cell-t1-cl-01-cl-01 solid half-em frames",
    "cell-t1-cl-06-cl-19",
    "cell-t1-cl-07-cl-19",
    "cell-t1-cl-05-cl-19",
    "U+FF08 currently treated as cl-01",
    "Appendix A U+0028 as cl-01",
    "table1 line-head cl-06",
    "table1 line-head cl-07",
    "table1 line-head cl-01 note 17",
    "table1 line-end cl-01",
    "kihon-hanmen first-line indent",
    "fig2_3_25 jukugo hang",
}


def main() -> int:
    path = Path(sys.argv[1] if len(sys.argv) > 1 else ".audit/jlreq-after/measure.json")
    data = json.loads(path.read_text(encoding="utf-8"))
    checks = {row["id"]: row for row in data.get("checks") or []}
    failed = []
    for name in sorted(ADOPTED):
        row = checks.get(name)
        if row is None:
            failed.append(f"missing {name}")
            print("FAIL", name, "missing")
            continue
        status = row.get("status")
        print(("PASS" if status == "match" else "FAIL"), name, status)
        if status != "match":
            failed.append(name)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
