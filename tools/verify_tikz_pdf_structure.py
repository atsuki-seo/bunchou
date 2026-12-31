#!/usr/bin/env python3
"""Trial PDF structure checks for TikZ corpus paint cases (reference PDFs from tikz_dual_render)."""
from __future__ import annotations

import json
import re
import sys
import zlib
from pathlib import Path


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def pdf_search_text(data: bytes) -> str:
    parts = [data.decode("latin-1", errors="ignore")]
    for chunk in re.finditer(rb"stream\r?\n(.*?)\r?\nendstream", data, re.S):
        raw = chunk.group(1)
        try:
            parts.append(zlib.decompress(raw).decode("latin-1", errors="ignore"))
        except zlib.error:
            parts.append(raw.decode("latin-1", errors="ignore"))
    return "\n".join(parts)


def probe_pdf(data: bytes) -> dict[str, bool]:
    text = pdf_search_text(data)
    return {
        "shading": "/ShadingType" in text or "/Type /Shading" in text,
        "pattern": "/PatternType" in text or "/Type /Pattern" in text,
        "soft_mask": "/SMask" in text or "/Mask" in text,
        "clip": re.search(r"W\s*\*?\s*n", text) is not None,
        "sh_operator": re.search(r"\bsh\b", text) is not None,
        "pattern_paint": "/Pattern" in text and "scn" in text,
    }


def check_case(corpus_id: str, pdf_path: Path, require: list[str]) -> list[str]:
    errors: list[str] = []
    if not pdf_path.is_file():
        return [f"{corpus_id}: missing PDF {pdf_path}"]
    flags = probe_pdf(pdf_path.read_bytes())
    for key in require:
        if key == "shading":
            ok = flags["shading"] or flags["sh_operator"]
        elif key == "pattern":
            ok = flags["pattern"] or flags["pattern_paint"]
        elif key == "soft_mask":
            ok = flags["soft_mask"]
        else:
            ok = flags.get(key, False)
        if not ok:
            errors.append(f"{corpus_id}: PDF missing required structure {key!r}")
    return errors


def main() -> int:
    root = repo_root()
    corpus = root / "fixtures" / "tikz-corpus"
    cfg_path = root / "tools" / "tikz_pdf_structure_cases.json"
    ref_path = corpus / "reference-bbox.json"
    if not ref_path.is_file():
        print("verify_tikz_pdf_structure: reference-bbox.json missing", file=sys.stderr)
        return 1
    cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
    ref = json.loads(ref_path.read_text(encoding="utf-8"))
    ref_by_id = {c["id"]: c for c in ref.get("cases", [])}
    manifest = json.loads((corpus / "manifest.json").read_text(encoding="utf-8"))
    enabled = {c["id"] for c in manifest.get("cases", []) if c.get("enabled", True)}

    cases = list(cfg.get("cases", []))
    for entry in cfg.get("optional_when_present", []):
        if entry["corpus_id"] in enabled:
            cases.append(entry)

    def resolve_pdf(cid: str) -> Path | None:
        direct = corpus / "reference-pdf" / f"{cid}.pdf"
        if direct.is_file():
            return direct
        if cid in ref_by_id:
            pdf_rel = ref_by_id[cid].get("pdf")
            if pdf_rel:
                candidate = root / pdf_rel
                if candidate.is_file():
                    return candidate
        return None

    errors: list[str] = []
    checked = 0
    for entry in cases:
        cid = entry["corpus_id"]
        if cid in enabled and cid not in ref_by_id:
            # When the case is in the manifest, dual_render should have recorded it.
            pass
        pdf_path = resolve_pdf(cid)
        if pdf_path is None:
            if cid in enabled:
                errors.append(f"{cid}: missing reference PDF (run tikz_dual_render.py)")
            continue
        require = entry.get("require", [])
        errors.extend(check_case(cid, pdf_path, require))
        checked += 1

    if errors:
        print("verify_tikz_pdf_structure: FAILED", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1
    print(f"verify_tikz_pdf_structure: OK ({checked} case(s), mode={cfg.get('mode', '?')})")
    return 0


if __name__ == "__main__":
    sys.exit(main())