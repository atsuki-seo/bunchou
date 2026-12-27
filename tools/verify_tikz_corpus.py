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
    ref_by_id = {c["id"]: c["bbox_cm"] for c in ref.get("cases", [])}
    tol_pt = float(manifest.get("bbox_tolerance_pt", 1.0))
    tol_cm = tol_pt * 2.54 / 72
    failed: list[str] = []
    for case in manifest.get("cases", []):
        if not case.get("enabled", True):
            continue
        cid = case["id"]
        intrinsic = case["metrics"]["bbox_cm"]
        if cid not in ref_by_id:
            failed.append(f"{cid}: no reference bbox")
            continue
        tex_bbox = ref_by_id[cid]
        margin_cm = tol_cm * 4
        if tex_bbox["min_x"] > intrinsic["min_x"] + margin_cm:
            failed.append(f"{cid}: TeX bbox does not extend left of intrinsic")
        if tex_bbox["min_y"] > intrinsic["min_y"] + margin_cm:
            failed.append(f"{cid}: TeX bbox does not extend below intrinsic")
        if tex_bbox["max_x"] < intrinsic["max_x"] - margin_cm:
            failed.append(f"{cid}: TeX bbox does not extend right of intrinsic")
        if tex_bbox["max_y"] < intrinsic["max_y"] - margin_cm:
            failed.append(f"{cid}: TeX bbox does not extend above intrinsic")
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
    for case in manifest.get("cases", []):
        if case.get("enabled", True) and case["id"] not in failed:
            print("PASS", case["id"])
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())