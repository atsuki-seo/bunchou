#!/usr/bin/env python3
from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path


def repo_root() -> Path:
    here = Path(__file__).resolve().parent
    return here.parent


def run(cmd: list[str], cwd: Path) -> None:
    subprocess.check_call(cmd, cwd=cwd)


def gs_bbox(pdf: Path) -> tuple[float, float, float, float]:
    proc = subprocess.run(
        ["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=bbox", str(pdf)],
        capture_output=True,
        text=True,
        check=False,
    )
    text = proc.stderr + proc.stdout
    m = re.search(
        r"%%BoundingBox:\s*(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)",
        text,
    )
    if not m:
        raise RuntimeError(f"no BoundingBox in gs output for {pdf}: {text[:500]}")
    llx, lly, urx, ury = map(float, m.groups())
    return llx, lly, urx, ury


def pt_to_cm(v: float) -> float:
    return v * 2.54 / 72


def render_tex(case_dir: Path, tex_name: str) -> Path:
    tex = case_dir / tex_name
    run(["lualatex", "-interaction=nonstopmode", "-halt-on-error", tex_name], cwd=case_dir)
    return tex.with_suffix(".pdf")


def main() -> int:
    root = repo_root()
    corpus = root / "fixtures" / "tikz-corpus"
    manifest_path = corpus / "manifest.json"
    manifest = json.loads(manifest_path.read_text())
    out_dir = corpus / "reference-pdf"
    out_dir.mkdir(exist_ok=True)
    tol_pt = float(manifest.get("bbox_tolerance_pt", 1.0))
    report: dict[str, object] = {"cases": [], "tolerance_pt": tol_pt}
    for case in manifest.get("cases", []):
        if not case.get("enabled", True):
            continue
        cid = case["id"]
        tex_name = case["tex"]
        pdf = render_tex(corpus, tex_name)
        llx, lly, urx, ury = gs_bbox(pdf)
        bbox_cm = {
            "min_x": pt_to_cm(llx),
            "min_y": pt_to_cm(lly),
            "max_x": pt_to_cm(urx),
            "max_y": pt_to_cm(ury),
        }
        dest = out_dir / f"{cid}.pdf"
        dest.write_bytes(pdf.read_bytes())
        report["cases"].append({"id": cid, "bbox_cm": bbox_cm, "pdf": str(dest.relative_to(root))})
    report_path = corpus / "reference-bbox.json"
    report_path.write_text(json.dumps(report, indent=2) + "\n")
    print(f"wrote {report_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())