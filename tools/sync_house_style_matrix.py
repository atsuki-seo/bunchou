#!/usr/bin/env python3
"""Regenerate docs/house-style-matrix.json from docs/house-style-matrix.md tables."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MD = ROOT / "docs/house-style-matrix.md"
OUT = ROOT / "docs/house-style-matrix.json"

SECTIONS = {
    "IPSJ Journal": "journal",
    "IPSJ published sample (audit, not platform closure)": "ipsj_audit",
    "National Convention": "convention",
    "Sugaku": "sugaku",
    "JPS journal": "jps",
    "Japanese, math, PDF": "platform",
    "Western": "western",
}


def parse_md(text: str) -> list[dict]:
    items: list[dict] = []
    section: str | None = None
    for line in text.splitlines():
        if line.startswith("## "):
            title = line[3:].strip()
            section = SECTIONS.get(title, title.lower().replace(" ", "_"))
            continue
        if not line.startswith("| ") or line.startswith("| ---"):
            continue
        cols = [c.strip() for c in line.strip("|").split("|")]
        if len(cols) < 9 or cols[0] == "ID":
            continue
        row_id, requirement, source, obligation, stage, layer, test, measurement, verdict = cols[:9]
        skip_reason = None
        status = verdict
        if status == "対象外":
            skip_reason = f"out of scope: {requirement[:80]}"
        elif status == "意図的スキップ":
            skip_reason = f"intentional skip: {requirement[:80]}"
        items.append(
            {
                "id": row_id,
                "section": section or "unknown",
                "requirement": requirement,
                "source": source,
                "obligation": obligation,
                "stage": stage,
                "layer": layer,
                "test": test,
                "measurement": measurement,
                "status": status,
                "skip_reason": skip_reason,
            }
        )
    return items


def main() -> int:
    if not MD.is_file():
        print(f"missing {MD}", file=sys.stderr)
        return 1
    items = parse_md(MD.read_text(encoding="utf-8"))
    doc = {
        "version": 1,
        "normative_markdown": "docs/house-style-matrix.md",
        "status_values": [
            "適合",
            "未実装",
            "実装済みだが不一致",
            "退行",
            "対象外",
            "好みの判断",
            "意図的スキップ",
        ],
        "items": items,
    }
    OUT.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {len(items)} rows to {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())