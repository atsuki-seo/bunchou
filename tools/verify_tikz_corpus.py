#!/usr/bin/env python3
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def main() -> int:
    root = repo_root()
    corpus = root / "fixtures" / "tikz-corpus"
    ref_path = corpus / "reference-bbox.json"
    if not ref_path.is_file():
        print("reference-bbox.json missing; running tikz_dual_render.py first")
        subprocess.check_call([sys.executable, str(root / "tools" / "tikz_dual_render.py")], cwd=root)
    manifest = json.loads((corpus / "manifest.json").read_text())
    ref = json.loads(ref_path.read_text())
    ref_by_id = {c["id"]: c for c in ref.get("cases", [])}
    failed: list[str] = []
    for case in manifest.get("cases", []):
        if not case.get("enabled", True):
            continue
        cid = case["id"]
        if cid not in ref_by_id:
            failed.append(f"{cid}: no reference PDF bbox entry")
            continue
        pdf_rel = ref_by_id[cid].get("pdf")
        if not pdf_rel or not (root / pdf_rel).is_file():
            failed.append(f"{cid}: missing reference pdf {pdf_rel}")
    print("running swift test --filter TikZCorpus")
    proc = subprocess.run(
        ["swift", "test", "--filter", "TikZCorpus"],
        cwd=root,
        capture_output=True,
        text=True,
    )
    print(proc.stdout)
    if proc.returncode != 0:
        print(proc.stderr, file=sys.stderr)
        failed.append("swift test TikZCorpus")
    for line in failed:
        print("FAIL", line)
    failed_ids = {line.split(":", 1)[0] for line in failed if ":" in line}
    if "swift test TikZCorpus" in failed:
        for case in manifest.get("cases", []):
            if case.get("enabled", True):
                print("FAIL", case["id"])
        return 1
    for case in manifest.get("cases", []):
        if not case.get("enabled", True):
            continue
        if case["id"] in failed_ids:
            print("FAIL", case["id"])
        else:
            print("PASS", case["id"])
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())