#!/usr/bin/env python3
"""Write examples/coverage-tikz.bch with one figure per coverage-matrix row."""
from __future__ import annotations

import json
from pathlib import Path


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def main() -> int:
    root = repo_root()
    matrix = json.loads((root / "docs" / "tikz-coverage-matrix.json").read_text())
    manifest = json.loads((root / "fixtures" / "tikz-corpus" / "manifest.json").read_text())
    by_id = {c["id"]: c for c in manifest["cases"]}
    lines = [
        "---",
        "profile: article-2col-tight",
        "title: 図形言語の適合原稿",
        "title-en: Picture Conformance Manuscript",
        "authors:",
        "  - name: 観測 花子",
        "abstract: 被覆行列の各行を picture または diagram として載せ，CLI が PDF まで通すことを見る。",
        "keywords: [図形, 適合]",
        "---",
        "= 導入",
        "",
        "本文は図の前後に置き，キャプションが図の下に来ることを見る。COV_TIKZ_BODY を本文の目印にする。",
        "",
    ]
    for item in matrix["items"]:
        cid = item["test_id"]
        case = by_id[cid]
        mid = item["id"]
        feature = item.get("feature", cid)
        lines.append("```bunchou-figure")
        lines.append(f"id: {mid}")
        math = (case.get("math_source") or "").strip()
        pic = (case.get("picture_source") or "").strip()
        if math:
            lines.append("diagram:")
            lines.extend(math.splitlines())
        else:
            lines.append("picture:")
            lines.extend(pic.splitlines() or [pic])
        lines.append(f"caption: {mid} {feature}")
        lines.append(f"caption-en: {mid} {cid}")
        lines.append("```")
        lines.append("")
    lines.append("図のあとに短い段落を置き，頁の流れが止まらないことを見る。")
    lines.append("")
    out = root / "examples" / "coverage-tikz.bch"
    out.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {out} ({len(matrix['items'])} figures)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
