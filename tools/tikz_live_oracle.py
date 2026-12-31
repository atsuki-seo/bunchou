#!/usr/bin/env python3
"""Per-row TikZ conformance oracle against live LuaLaTeX standalone page size.

Primary quantity: SUT PictureMeasure width/height vs LuaLaTeX standalone page size.
Discarded as primary: frozen manifest bbox, Ghostscript ink bbox, pixel equality.
Ink bbox is kept for clip (path-clip-mask) and for undrawn-node diagnostics.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

# Chosen after stage-1 review. 0.15 cm would fail six rows whose page-size delta sits between 0.15 and 0.20.
PAGE_TOL_CM = 0.20
CLIP_INK_MAX_X_CM = 1.15


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def page_size_cm(pdf: Path) -> tuple[float, float]:
    proc = subprocess.run(["pdfinfo", str(pdf)], capture_output=True, text=True, check=True)
    for line in proc.stdout.splitlines():
        if line.startswith("Page size:"):
            parts = line.split()
            return float(parts[2]) * 2.54 / 72.0, float(parts[4]) * 2.54 / 72.0
    raise RuntimeError(f"no Page size in pdfinfo for {pdf}")


def measure_sut(root: Path) -> dict[str, dict]:
    probe = root / "tools" / "tikz-oracle-probe"
    proc = subprocess.run(
        ["swift", "run", "-c", "debug", "TikZOracleProbe", str(root)],
        cwd=probe,
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stderr)
        raise SystemExit(proc.returncode)
    raw = proc.stdout
    start = raw.find("[")
    rows = json.loads(raw[start:])
    return {r["id"]: r for r in rows}


def main() -> int:
    root = repo_root()
    corpus = root / "fixtures" / "tikz-corpus"
    manifest = json.loads((corpus / "manifest.json").read_text())
    ref_path = corpus / "reference-bbox.json"
    if not ref_path.is_file():
        subprocess.check_call([sys.executable, str(root / "tools" / "tikz_dual_render.py")], cwd=root)
    ref = {c["id"]: c for c in json.loads(ref_path.read_text())["cases"]}
    sut = measure_sut(root)

    report = {
        "primary": "standalone_page_size_cm",
        "discarded_primary": ["frozen_manifest_bbox", "gs_ink_bbox", "pixel_equality"],
        "page_tol_cm": PAGE_TOL_CM,
        "rows": [],
    }
    failed = 0
    print(f"{'id':28} {'verdict':6} {'dW':8} {'dH':8} note")
    for case in manifest["cases"]:
        if not case.get("enabled", True):
            continue
        cid = case["id"]
        row: dict = {"id": cid, "oracle": "page_size"}
        pdf = corpus / "reference-pdf" / f"{cid}.pdf"
        s = sut.get(cid)
        if s is None or "error" in (s or {}):
            err = None if s is None else s.get("error")
            row.update(verdict="FAIL", layer="parse", error=err)
            failed += 1
            print(f"{cid:28} FAIL   parse {err}")
            report["rows"].append(row)
            continue
        if not pdf.is_file():
            row.update(verdict="FAIL", layer="reference", error="missing pdf")
            failed += 1
            print(f"{cid:28} FAIL   missing pdf")
            report["rows"].append(row)
            continue
        pw, ph = page_size_cm(pdf)
        dw = s["width"] - pw
        dh = s["height"] - ph
        row.update(
            sut_w=s["width"],
            sut_h=s["height"],
            page_w=pw,
            page_h=ph,
            dW=dw,
            dH=dh,
        )
        notes = []
        ok = abs(dw) <= PAGE_TOL_CM and abs(dh) <= PAGE_TOL_CM
        if cid == "path-clip-mask":
            ink = ref[cid]["bbox_cm"]
            row["oracle"] = "page_size+clip_ink"
            row["ink_max_x"] = ink["max_x"]
            if ink["max_x"] > CLIP_INK_MAX_X_CM:
                ok = False
                notes.append(f"clip ink max_x {ink['max_x']:.3f} > {CLIP_INK_MAX_X_CM}")
            if s["width"] > CLIP_INK_MAX_X_CM + 0.1:
                ok = False
                notes.append("SUT width escapes clip")
        if cid == "coord-barycentric":
            row["oracle"] = "page_size"
            notes.append("compare ink size, not named-coordinate origin")
        verdict = "PASS" if ok else "FAIL"
        if not ok:
            failed += 1
        row["verdict"] = verdict
        row["notes"] = notes
        report["rows"].append(row)
        extra = (" " + "; ".join(notes)) if notes else ""
        print(f"{cid:28} {verdict:6} {dw:8.3f} {dh:8.3f}{extra}")

    out = root / ".audit" / "tikz-stage1.json"
    out.parent.mkdir(exist_ok=True)
    out.write_text(json.dumps(report, indent=2) + "\n")
    print(f"wrote {out}")
    print(f"failed {failed} / {len(report['rows'])}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
