#!/usr/bin/env python3
"""Download pinned Noto JP OTFs into fonts/ and verify SHA-256."""
from __future__ import annotations

import argparse
import hashlib
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

FONTS = {
    "NotoSerifJP-Regular.otf": {
        "url": "https://github.com/notofonts/noto-cjk/raw/Serif2.003/Serif/SubsetOTF/JP/NotoSerifJP-Regular.otf",
        "sha256": "2c9a12dbd4f2408c4610c7ee84a108b62d7236c3775baed618c64d9cb44b2f04",
    },
    "NotoSansJP-Regular.otf": {
        "url": "https://github.com/notofonts/noto-cjk/raw/Sans2.004/Sans/SubsetOTF/JP/NotoSansJP-Regular.otf",
        "sha256": "dff723ba59d57d136764a04b9b2d03205544f7cd785a711442d6d2d085ac5073",
    },
}


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def download(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    partial = dest.with_suffix(dest.suffix + ".part")
    try:
        with urllib.request.urlopen(url) as resp, partial.open("wb") as out:
            while True:
                chunk = resp.read(1 << 20)
                if not chunk:
                    break
                out.write(chunk)
        partial.replace(dest)
    except Exception:
        if partial.exists():
            partial.unlink()
        raise


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--dest",
        type=Path,
        default=ROOT / "fonts",
        help="Directory for Noto OTF files (default: repo fonts/)",
    )
    args = parser.parse_args()
    dest_dir: Path = args.dest
    dest_dir.mkdir(parents=True, exist_ok=True)

    for name, spec in FONTS.items():
        path = dest_dir / name
        expected = spec["sha256"]
        if path.is_file() and sha256_file(path) == expected:
            print(f"ok {path}")
            continue
        print(f"fetch {name} -> {path}", file=sys.stderr)
        download(spec["url"], path)
        got = sha256_file(path)
        if got != expected:
            print(f"sha256 mismatch for {path}: expected {expected}, got {got}", file=sys.stderr)
            return 1
        print(f"ok {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())