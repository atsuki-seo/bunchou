#!/usr/bin/env python3
from __future__ import annotations

import argparse
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXAMPLES = ROOT / "examples"

PROFILES = {
    "jp-journal-2col": {
        "style": "jp-journal-2col",
        "paper": "A4",
        "columns": 2,
        "margins": (30, 25, 20, 20, 7),
    },
    "jp-journal-2col-textwidth": {
        "style": "jp-journal-2col",
        "paper": "A4",
        "columns": 2,
        "margins": (30, 25, 16.5, 16.5, 8),
    },
    "jp-conference-2col": {
        "style": "jp-conference-2col",
        "paper": "A4",
        "columns": 2,
        "margins": (30, 25, 20, 20, 7),
    },
    "jp-math-article": {
        "style": "jp-math-article",
        "paper": "A4",
        "columns": 1,
        "margins": (25, 25, 25, 25, 7),
    },
    "jp-physics-article": {
        "style": "jp-physics-article",
        "paper": "A4",
        "columns": 2,
        "margins": (25, 25, 20, 20, 7),
    },
}


def kana_line(n: int) -> str:
    syllables = "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほ"
    out = []
    while len(out) < n:
        out.append(syllables[len(out) % len(syllables)])
    return "".join(out)


def body_lines(n_lines: int, chars: int) -> str:
    return "\n".join(kana_line(chars) for _ in range(n_lines))


def render(name: str, profile: dict, lines: int = 80, chars: int = 30) -> str:
    top, bottom, left, right, gap = profile["margins"]
    return f"""paper: {profile['paper']}
style: {profile['style']}
columns: {profile['columns']}
margin-top: {top}mm
margin-bottom: {bottom}mm
margin-left: {left}mm
margin-right: {right}mm
column-gap: {gap}mm
title: 版面測定
abstract: あいうえおかきくけこ．
# 見出し一

{body_lines(lines, chars)}
"""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--all", action="store_true")
    ap.add_argument("name", nargs="?", choices=sorted(PROFILES))
    args = ap.parse_args()
    names = sorted(PROFILES) if args.all else [args.name]
    if not names or names == [None]:
        ap.error("name or --all required")
    EXAMPLES.mkdir(parents=True, exist_ok=True)
    for name in names:
        if name not in PROFILES:
            continue
        path = EXAMPLES / f"layout-fill-{name}.txt"
        path.write_text(render(name, PROFILES[name]), encoding="utf-8")
        print(path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())