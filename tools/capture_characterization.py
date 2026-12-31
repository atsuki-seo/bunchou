#!/usr/bin/env python3
"""Record dump-layout, parse diagnostics, overfullBoxes, and PDF observe hashes."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STYLE = ROOT / "examples" / "styles"
FIXTURE = ROOT / "fixtures" / "characterization"
MANUSCRIPTS = [
    "examples/coverage-journal-tight.bch",
    "examples/coverage-vertical.bch",
    "examples/coverage-math.bch",
    "examples/coverage-tikz.bch",
    "examples/coverage-uml.bch",
    "examples/case-c.bch",
    "examples/torture-page-boundary.bch",
    "examples/torture-vertical-boundary.bch",
    "examples/coverage-western.bch",
    "examples/coverage-article-ua.bch",
]
DIAGNOSTICS = {
    "no-front-matter": "本文だけ\n",
    "unknown-fence": "---\nprofile: article-2col-tight\ntitle: t\n---\n```python\nprint(1)\n```\n",
    "deep-heading": "---\nprofile: article-2col-tight\ntitle: t\n---\n=== 深すぎる\n",
    "unknown-style": "---\nprofile: no-such-style\ntitle: t\n---\n本文\n",
}


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def run(cmd: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)


def pdfinfo_boxes(pdf: Path) -> dict[str, str]:
    out = subprocess.check_output(["pdfinfo", "-box", str(pdf)], text=True)
    boxes: dict[str, str] = {}
    for line in out.splitlines():
        if ":" not in line:
            continue
        key, value = line.split(":", 1)
        key = key.strip()
        if key in {"Pages", "MediaBox", "CropBox", "BleedBox", "TrimBox", "ArtBox"}:
            boxes[key] = " ".join(value.split())
    return boxes


def observe_pdf(pdf: Path) -> dict[str, object]:
    text = subprocess.check_output(["pdftotext", str(pdf), "-"])
    bbox = subprocess.check_output(["pdftotext", "-bbox", str(pdf), "-"])
    return {
        "textSha256": sha256_bytes(text),
        "bboxSha256": sha256_bytes(bbox),
        "boxes": pdfinfo_boxes(pdf),
    }


def find_bin() -> Path:
    env = os.environ.get("BUNCHOU_BIN")
    if env:
        return Path(env)
    debug = ROOT / ".build" / "debug" / "bunchou"
    release = ROOT / ".build" / "release" / "bunchou"
    existing = [p for p in (debug, release) if p.is_file()]
    if not existing:
        raise SystemExit("bunchou binary missing; run swift build")
    return max(existing, key=lambda p: p.stat().st_mtime)


def capture(bin_path: Path) -> None:
    layout_dir = FIXTURE / "layout"
    observe_dir = FIXTURE / "pdf-observe"
    diag_dir = FIXTURE / "diagnostics"
    layout_dir.mkdir(parents=True, exist_ok=True)
    observe_dir.mkdir(parents=True, exist_ok=True)
    diag_dir.mkdir(parents=True, exist_ok=True)

    manuscripts: list[dict[str, object]] = []
    scratch = Path(os.environ.get("TMPDIR", "/tmp")) / "bunchou-characterization"
    scratch.mkdir(parents=True, exist_ok=True)

    for rel in MANUSCRIPTS:
        src = ROOT / rel
        stem = src.stem
        pdf = scratch / f"{stem}.pdf"
        dump = layout_dir / f"{stem}.json"
        proc = run(
            [
                str(bin_path),
                str(src),
                "--style-path",
                str(STYLE),
                "-o",
                str(pdf),
                "--dump-layout",
                str(dump),
            ]
        )
        if proc.returncode != 0:
            raise SystemExit(f"{stem} typeset failed:\n{proc.stderr}")
        layout = json.loads(dump.read_text(encoding="utf-8"))
        observe = observe_pdf(pdf)
        (observe_dir / f"{stem}.json").write_text(
            json.dumps(observe, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        manuscripts.append(
            {
                "stem": stem,
                "manuscript": rel,
                "pages": len(layout.get("pages") or []),
                "glyphs": sum(len(page.get("glyphs") or []) for page in layout.get("pages") or []),
                "overfullBoxes": layout.get("overfullBoxes") or [],
                "blockProgression": layout.get("blockProgression"),
                "dumpSha256": sha256_bytes(dump.read_bytes()),
                "stderr": proc.stderr,
            }
        )

    diagnostics: list[dict[str, object]] = []
    for name, source in DIAGNOSTICS.items():
        manuscript = diag_dir / f"{name}.bch"
        manuscript.write_text(source, encoding="utf-8")
        pdf = scratch / f"{name}.pdf"
        proc = run(
            [
                str(bin_path),
                str(manuscript),
                "--style-path",
                str(STYLE),
                "-o",
                str(pdf),
            ]
        )
        stderr = proc.stderr.strip()
        diagnostics.append(
            {
                "name": name,
                "manuscript": f"fixtures/characterization/diagnostics/{name}.bch",
                "exit": proc.returncode,
                "stderr": stderr.replace(str(manuscript), f"{name}.bch"),
            }
        )

    manifest = {
        "manuscripts": manuscripts,
        "diagnostics": diagnostics,
    }
    (FIXTURE / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--bin", type=Path, default=None)
    args = parser.parse_args()
    capture(args.bin or find_bin())
    print(f"wrote {FIXTURE}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
