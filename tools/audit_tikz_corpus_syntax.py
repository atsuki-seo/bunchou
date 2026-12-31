#!/usr/bin/env python3
"""Fail when a corpus .tex omits the construct that picture_source or the matrix row claims."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

# Tokens that must appear in the reference .tex for a corpus id.
# picture_source may use Bunchou sugar; the .tex must still carry the real TikZ construct.
REQUIRED_TEX_TOKENS: dict[str, list[str]] = {
    "graph-decl-edges": [r"\graph", "a -> b -> c"],
    "lib-graphs": [r"\graph", "nodes={draw, circle}"],
    "lib-quotes": [r"\graph", '"hi"'],
    "gd-layered-coords": [r"\graph", "layered layout"],
    "gd-layout-suite": [r"\graph", "simple necklace layout"],
    "lib-graphdrawing": [r"\graph", "layered layout"],
    "tree-child-growth": [r"\node", "child"],
    "lib-trees": ["child", "grow=down"],
    "lib-mindmap": ["mindmap", "child", "concept"],
    "datavis-axes-ticks": [r"\datavisualization", "scientific axes"],
    "datavis-charts": [r"\datavisualization", "visualize as scatter"],
    "lib-datavis": [r"\datavisualization", "visualize as rectangles"],
    "lib-through": ["circle through"],
    "calc-along-path": ["pos=0.5"],
    "tips-catalog-samples": ["hooks->", "Bracket-Bracket"],
    "node-pos-sloped": ["sloped"],
    "path-angle-parabola": ["parabola", r"\pic"],
    "path-moveto-lineto": ["--"],
    "path-clip-mask": [r"\clip"],
    "coord-barycentric": ["barycentric cs"],
}


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def tikz_body(tex: str) -> str:
    m = re.search(r"\\begin\{tikzpicture\}.*\\end\{tikzpicture\}", tex, re.S)
    if m:
        return m.group(0)
    m = re.search(r"\\begin\{tikzcd\}.*\\end\{tikzcd\}", tex, re.S)
    return m.group(0) if m else tex


def claimed_tokens(picture_source: str, math_source: str) -> list[str]:
    src = picture_source or math_source or ""
    tokens: list[str] = []
    for cmd in re.findall(r"\\[A-Za-z]+", src):
        if cmd in {r"\begin", r"\end"}:
            continue
        tokens.append(cmd)
    for word in (
        "child",
        "mindmap",
        "datavisualization",
        "barycentric cs",
        "canvas cs",
        "circle through",
        "layered layout",
        "simple necklace layout",
        "sloped",
        "parabola",
    ):
        if word in src:
            tokens.append(word)
    return tokens


def main() -> int:
    root = repo_root()
    corpus = root / "fixtures" / "tikz-corpus"
    manifest = json.loads((corpus / "manifest.json").read_text())
    matrix = json.loads((root / "docs" / "tikz-coverage-matrix.json").read_text())
    errors: list[str] = []

    matrix_ids = {row["id"] for row in matrix["items"]}
    test_ids = {row["test_id"] for row in matrix["items"] if row.get("test_id")}
    corpus_ids = {case["id"] for case in manifest["cases"]}

    missing_test = sorted(test_ids - corpus_ids)
    if missing_test:
        errors.append(f"matrix test_id missing from corpus: {missing_test}")

    covered = set()
    for case in manifest["cases"]:
        covered.update(case.get("matrix_ids") or [])
        tex_path = corpus / case["tex"]
        if not tex_path.is_file():
            errors.append(f"{case['id']}: missing tex {case['tex']}")
            continue
        tex = tex_path.read_text()
        body = tikz_body(tex)
        required = REQUIRED_TEX_TOKENS.get(case["id"], [])
        for tok in required:
            if tok not in tex and tok not in body:
                errors.append(f"{case['id']}: tex missing required token {tok!r}")

        src = case.get("picture_source") or ""
        math = case.get("math_source") or ""
        # Exact command presence is required only when picture_source uses real TikZ commands
        # that LuaLaTeX also understands. Bunchou sugar is checked via REQUIRED_TEX_TOKENS.
        sugar_ok = {
            r"\tree",
            r"\mindmap",
            r"\datavisualization",
            r"\graph",
        }
        for tok in claimed_tokens(src, math):
            if tok in sugar_ok:
                continue
            if tok.startswith("\\") and tok not in tex:
                # math_source uses diagram; reference uses tikzcd
                if case["id"] == "frontend-tikzcd-adapter":
                    continue
                errors.append(f"{case['id']}: picture_source token {tok!r} missing from tex")

        if re.search(r"\\draw\[thin\].*cycle;", tex) and case["id"] in REQUIRED_TEX_TOKENS:
            errors.append(f"{case['id']}: tex still looks like a thin rectangle stand-in")

    uncovered = sorted(matrix_ids - covered)
    if uncovered:
        errors.append(f"matrix ids not attached to any corpus case: {uncovered}")

    if errors:
        print("audit_tikz_corpus_syntax: FAILED")
        for e in errors:
            print(" -", e)
        return 1
    print(f"audit_tikz_corpus_syntax: OK ({len(manifest['cases'])} cases, {len(matrix_ids)} matrix rows)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
