#!/usr/bin/env python3
"""Require fail-closed manuscripts to exit non-zero and write no PDF."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".build" / "release" / "bunchou"
STYLE = ROOT / "examples" / "styles"
CASES = ROOT / "fixtures" / "fail-closed"


def main() -> int:
    if not BIN.is_file():
        print("FAIL missing release binary", BIN)
        return 1
    manuscripts = sorted(CASES.glob("*.bch"))
    if not manuscripts:
        print("FAIL no fail-closed manuscripts in", CASES)
        return 1
    failed = 0
    scratch = ROOT / "output" / "fail-closed"
    scratch.mkdir(parents=True, exist_ok=True)
    for manuscript in manuscripts:
        pdf = scratch / (manuscript.stem + ".pdf")
        if pdf.exists():
            pdf.unlink()
        proc = subprocess.run(
            [str(BIN), str(manuscript), "--style-path", str(STYLE), "-o", str(pdf)],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        wrote = pdf.exists()
        ok = proc.returncode != 0 and not wrote
        print(("PASS" if ok else "FAIL"), manuscript.name, f"exit={proc.returncode}", "pdf" if wrote else "no-pdf")
        if not ok:
            failed += 1
            if proc.stderr:
                print(proc.stderr.rstrip())
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
