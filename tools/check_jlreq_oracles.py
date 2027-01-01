#!/usr/bin/env python3
"""Fail when closed JLREQ PDF oracles in a measure.json report are not green.

Characterization tests pin current engine output. This checker is the
compliance gate: closed matrix rows must still match their PDF paint checks.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MATRIX = ROOT / "docs" / "jlreq-traceability.json"

# Baseline adopted checks that predate per-row check_ids.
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
    "layout-p0228 integer line length",
    "layout-p0290 line positions",
    "layout-p0300 solid character positions",
    "requirement-p0528 filled line measure",
    "requirement-p0528 justify filled measure",
    "requirement-p0106 solid setting",
    "requirement-p0474 line-head cl-02",
    "requirement-p0474 line-head cl-03",
    "requirement-p0474 line-head cl-04",
    "requirement-p0474 line-head cl-05",
    "requirement-p0474 line-head cl-09",
    "requirement-p0474 line-head cl-10",
    "requirement-p0474 line-head cl-11",
    "requirement-p0474 line-head cl-29",
    "requirement-p0478 line-end cl-02 leftover",
    "requirement-p0476 line-end cl-28 warichu unit",
    "requirement-p0480 warichu does not split",
    "requirement-p0906 digits do not split",
    "requirement-p0562 latin word does not split",
    "requirement-p0650 mono ruby does not split",
    "requirement-p0658 group ruby does not split",
    "requirement-p0546 proportional Latin",
    "requirement-p0616 ruby half size",
    "requirement-p0622 ruby above base horizontal",
    "requirement-p0670 ruby hang limit (ruby-jukugo-short)",
    "requirement-p0670 ruby hang limit (ruby-jukugo-long)",
    "requirement-p0736 flush after heading",
    "requirement-p0334 running head folio position",
    "requirement-p0446 close close solid",
    "requirement-p0448 close middle quarter",
    "requirement-p0450 middle open quarter",
    "requirement-p0630 mono ruby centered",
    "requirement-p0374 folio on pages",
    "requirement-p0358 running head on pages",
    "requirement-p0472 hyphen solid",
    "requirement-p0472 hyphen quarter width",
    "requirement-p0472 hyphen open half aki",
    "requirement-p0472 hyphen middle quarter aki",
    "requirement-p0472 en dash half width",
    "requirement-p0472 double hyphen half width",
    "requirement-p0472 wave dash full width",
    "requirement-p0462 divide fullwidth",
    "requirement-p0462 divide before solid",
    "requirement-p0456 wrap opening bracket tentsuki",
    "requirement-p0746 center align",
    "requirement-p0750 end align",
    "requirement-p0428 comma middle exceptional solid",
    "requirement-p0430 vertical kanji comma solid",
    "requirement-p0432 vertical kanji middle solid",
    "requirement-p0348 running head content",
    "requirement-p0356 running head direction",
    "requirement-p0842 last line stays solid",
    "requirement-p0680 ruby does not hang into aki",
    "requirement-p0558 tate-chu-yoko reduced digits",
}


def closed_check_ids(matrix: dict) -> set[str]:
    names = set(ADOPTED)
    for row in matrix.get("items") or []:
        if row.get("status") != "closed":
            continue
        for check_id in row.get("check_ids") or []:
            names.add(check_id)
    return names


def main() -> int:
    path = Path(sys.argv[1] if len(sys.argv) > 1 else ".audit/jlreq-after/measure.json")
    scope = subprocess.run(
        [sys.executable, str(ROOT / "tools" / "jlreq_scope.py"), "--check"],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )
    sys.stdout.write(scope.stdout)
    sys.stderr.write(scope.stderr)
    if scope.returncode != 0:
        return 1

    matrix = json.loads(MATRIX.read_text(encoding="utf-8"))
    data = json.loads(path.read_text(encoding="utf-8"))
    checks = {row["id"]: row for row in data.get("checks") or []}
    failed = []
    for name in sorted(closed_check_ids(matrix)):
        row = checks.get(name)
        if row is None:
            failed.append(f"missing {name}")
            print("FAIL", name, "missing")
            continue
        status = row.get("status")
        print(("PASS" if status == "match" else "FAIL"), name, status)
        if status != "match":
            failed.append(name)
    for row in matrix.get("items") or []:
        if row.get("status") != "closed":
            continue
        if not row.get("manuscript") or not row.get("oracle"):
            failed.append(row["id"])
            print("FAIL", row["id"], "closed row missing manuscript or oracle")
        if not row.get("check_ids"):
            failed.append(row["id"])
            print("FAIL", row["id"], "closed row missing check_ids")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
