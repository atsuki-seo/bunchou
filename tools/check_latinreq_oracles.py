#!/usr/bin/env python3
"""Fail when closed LATINREQ PDF paint oracles are not green.

Characterization pins current engine output. This checker is the compliance gate.
pdftotext is not used.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MATRIX = ROOT / "docs" / "latinreq-traceability.json"


def lines_of(report: dict, manuscript: str) -> list[dict]:
    key = Path(manuscript).name
    return report["manuscripts"][key]["lines"]


def summary_of(report: dict, manuscript: str) -> dict:
    key = Path(manuscript).name
    return report["manuscripts"][key]["summary"]


def hyphen_pairs(lines: list[dict]) -> list[tuple[dict, dict | None]]:
    ordered = sorted(lines, key=lambda row: (row["page"], row["column"], -row["y"]))
    pairs = []
    for i, line in enumerate(ordered):
        if not line["hyphen_end"]:
            continue
        nxt = ordered[i + 1] if i + 1 < len(ordered) else None
        pairs.append((line, nxt))
    return pairs


def left_fragment(text: str) -> str:
    token = text.rstrip().split()[-1]
    return token[:-1] if token.endswith("-") else token


def right_fragment(text: str) -> str:
    token = text.lstrip().split()[0] if text.lstrip() else ""
    return "".join(ch for ch in token if ch.isalpha())


def check_row(report: dict, row: dict) -> list[str]:
    errors: list[str] = []
    manuscript = row["manuscript"]
    checks = set(row.get("check_ids") or [])
    summary = summary_of(report, manuscript)
    lines = lines_of(report, manuscript)
    if "hyphen-present" in checks and summary.get("hyphen_line_count", 0) < 1:
        errors.append(f"{row['id']}: no hyphenated line-end on {manuscript}")
    if "hyphen-left-min-2" in checks or "hyphen-right-min-3" in checks:
        if summary.get("hyphen_line_count", 0) < 1:
            errors.append(f"{row['id']}: no hyphenated line-end to measure mins")
        for line, nxt in hyphen_pairs(lines):
            if "hyphen-left-min-2" in checks:
                left = left_fragment(line["text"])
                if len(left) < 2:
                    errors.append(f"{row['id']}: leftMin failed on {line['text']!r}")
            if "hyphen-right-min-3" in checks and nxt is not None:
                right = right_fragment(nxt["text"])
                if len(right) < 3:
                    errors.append(f"{row['id']}: rightMin failed after {line['text']!r} -> {nxt['text']!r}")
    if "widow-orphan-2" in checks:
        page2 = [ln for ln in lines if ln["page"] == 2 and ln["column"] == 0]
        if not page2:
            errors.append(f"{row['id']}: expected a second page")
        else:
            first = sorted(page2, key=lambda row: -row["y"])[0]["text"]
            if not first.startswith("The orphan paragraph"):
                errors.append(f"{row['id']}: page 2 starts with {first!r}")
    if "english-bang-solid" in checks:
        found = False
        for line in lines:
            text = line["text"]
            if "!" in text or "?" in text:
                found = True
            if " !" in text or " ?" in text:
                errors.append(f"{row['id']}: space before ! or ? in {text!r}")
        if not found:
            errors.append(f"{row['id']}: manuscript has no ! or ? to measure")
        gaps = summary.get("bang_gaps") or []
        if not gaps:
            errors.append(f"{row['id']}: no paint gaps recorded before ! or ?")
        for gap in gaps:
            # gap_pt is next.x - prev.x, so a solid pair is about one letter width.
            if gap["prev"] == " " or gap["gap_pt"] > 12:
                errors.append(f"{row['id']}: extra space before {gap['mark']} ({gap})")
    if summary.get("overfull_line_count", 0) != 0:
        errors.append(f"{row['id']}: overfull paint {summary.get('overfull')}")
    return errors


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("usage: check_latinreq_oracles.py measure.json")
    report = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    matrix = json.loads(MATRIX.read_text(encoding="utf-8"))
    errors: list[str] = []
    for row in matrix["items"]:
        errors.extend(check_row(report, row))
    if errors:
        for err in errors:
            print(err)
        raise SystemExit(1)
    print(f"latinreq oracles ok ({len(matrix['items'])} rows)")


if __name__ == "__main__":
    main()
