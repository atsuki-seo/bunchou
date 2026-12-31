#!/usr/bin/env python3
"""Stage-1 gate. Frozen manifest bbox is not the oracle."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def main() -> int:
    root = repo_root()
    return subprocess.call([sys.executable, str(root / "tools" / "tikz_live_oracle.py")], cwd=root)


if __name__ == "__main__":
    sys.exit(main())
