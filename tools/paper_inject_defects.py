#!/usr/bin/env python3
"""Inject typesetting defects and require the matching oracle to go red."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import paper_gate as gate  # noqa: E402


def run(cmd: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)


def rebuild() -> bool:
    return run(["swift", "build", "-c", "release"]).returncode == 0


def typeset(manuscript: Path, pdf: Path, layout: Path) -> subprocess.CompletedProcess[str]:
    pdf.parent.mkdir(parents=True, exist_ok=True)
    layout.parent.mkdir(parents=True, exist_ok=True)
    return run(
        [
            str(gate.BIN),
            str(manuscript),
            "--style-path",
            str(gate.STYLE),
            "-o",
            str(pdf),
            "--dump-layout",
            str(layout),
        ]
    )


def main() -> int:
    proof = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "output" / "verify-proof" / "paper-inject"
    proof.mkdir(parents=True, exist_ok=True)
    scratch = proof / "inject"
    scratch.mkdir(exist_ok=True)

    typesetter = ROOT / "Sources" / "BunchouCore" / "Typesetter.swift"
    line = ROOT / "Sources" / "BunchouCore" / "TypesetterLine.swift"
    writer = ROOT / "Sources" / "BunchouPDF" / "PDFWriter.swift"
    math = ROOT / "Sources" / "BunchouCore" / "MathLayout.swift"
    table = ROOT / "Sources" / "BunchouCore" / "TableLayout.swift"
    backups = {p: p.read_text() for p in (typesetter, line, writer, math, table)}

    def restore() -> None:
        for path, text in backups.items():
            path.write_text(text)

    report: list[dict] = []
    failed = 0

    cases = [
        {
            "name": "body-collision",
            "oracle": "layout",
            "layer": "Typesetter",
            "manuscript": ROOT / "examples" / "paper-sample.bch",
            "file": typesetter,
            "old": """        if pages.isEmpty { pages.append(PlacedPage(glyphs: [], rules: [], fills: [], images: [])) }
        return LayoutResult(
            pages: pages,
            pageWidth: pageW,
            pageHeight: pageH,
            columns: cols,
            blockProgression: setup.blockProgression,""",
            "new": """        if pages.isEmpty { pages.append(PlacedPage(glyphs: [], rules: [], fills: [], images: [])) }
        if pages[0].glyphs.count > 30 {
            pages[0].glyphs[25].x = pages[0].glyphs[24].x
            pages[0].glyphs[25].y = pages[0].glyphs[24].y
        }
        return LayoutResult(
            pages: pages,
            pageWidth: pageW,
            pageHeight: pageH,
            columns: cols,
            blockProgression: setup.blockProgression,""",
        },
        {
            "name": "ruby-on-baseline",
            "oracle": "layout",
            "layer": "Typesetter",
            "manuscript": ROOT / "examples" / "case-c.bch",
            "file": line,
            "old": 'glyphs.append(PlacedGlyph(text: String(rs), x: rx, y: y + size * 0.92, size: rsize, ruby: true))',
            "new": 'glyphs.append(PlacedGlyph(text: String(rs), x: rx, y: y, size: rsize, ruby: true))',
        },
        {
            "name": "caption-column-split",
            "oracle": "layout",
            "layer": "Typesetter",
            "manuscript": ROOT / "examples" / "paper-sample.bch",
            "file": typesetter,
            "old": "place(prefix, x: flow.colLeft(column), y: y, size: size, measurer: measurer, role: .jpSans, into: &glyphs)",
            "new": 'place(prefix, x: flow.colLeft(column) + (prefix.hasPrefix("表") ? 220 : 0), y: y, size: size, measurer: measurer, role: .jpSans, into: &glyphs)',
        },
        {
            "name": "cid0",
            "oracle": "preflight-cid0",
            "layer": "PDFWriter",
            "manuscript": ROOT / "examples" / "paper-sample.bch",
            "file": writer,
            "old": "guard let cid = font.cidForScalar[scalar.value] else { continue }",
            "new": "let cid = 0",
        },
        {
            "name": "overflow-page",
            "oracle": "layout-overflow",
            "layer": "Typesetter",
            "manuscript": ROOT / "examples" / "paper-sample.bch",
            "file": typesetter,
            "old": """        if pages.isEmpty { pages.append(PlacedPage(glyphs: [], rules: [], fills: [], images: [])) }
        return LayoutResult(
            pages: pages,
            pageWidth: pageW,
            pageHeight: pageH,
            columns: cols,
            blockProgression: setup.blockProgression,""",
            "new": """        if pages.isEmpty { pages.append(PlacedPage(glyphs: [], rules: [], fills: [], images: [])) }
        if !pages[0].glyphs.isEmpty {
            pages[0].glyphs[0].x = pageW + 40
        }
        return LayoutResult(
            pages: pages,
            pageWidth: pageW,
            pageHeight: pageH,
            columns: cols,
            blockProgression: setup.blockProgression,""",
        },
        {
            "name": "historical-entry-double",
            "oracle": "layout",
            "layer": "Typesetter",
            "manuscript": ROOT / "examples" / "paper-sample.bch",
            "file": typesetter,
            "old": """                        placeCaption(listing.caption, prefix: "", y: &capY)
                        colState.inlineY = capY""",
            "new": """                        placeCaption(listing.caption, prefix: "", y: &capY)
                        placeCaption(listing.caption, prefix: "", y: &capY)
                        colState.inlineY = capY""",
        },
        {
            "name": "historical-foreach-merge",
            "oracle": "render",
            "layer": "Typesetter",
            "manuscript": ROOT / "examples" / "paper-sample.bch",
            "file": typesetter,
            "old": "x += width(of: word, size: size, measurer: measurer, role: wordRole) + (ti + 1 < tokens.count ? size * 0.35 : 0)",
            "new": "x += width(of: word, size: size, measurer: measurer, role: wordRole) + (ti + 1 < tokens.count ? 0 : 0)",
        },
        {
            "name": "historical-fence-oversize",
            "oracle": "layout",
            "layer": "Typesetter",
            "manuscript": ROOT / "examples" / "paper-sample.bch",
            "file": math,
            "old": "let box = glyphBox(Atom(cls: cls, text: pick.text, upright: true, sub: nil, sup: nil, limits: false), size: pick.drawSize, fonts: fonts, constants: constants)",
            "new": "let box = glyphBox(Atom(cls: cls, text: pick.text, upright: true, sub: nil, sup: nil, limits: false), size: pick.drawSize * 2, fonts: fonts, constants: constants)",
        },
        {
            "name": "historical-table-pad-narrow",
            "oracle": "historical-table-pad",
            "layer": "Typesetter",
            "manuscript": ROOT / "examples" / "paper-sample.bch",
            "file": table,
            "old": "        let pad = cellSize * padEm",
            "new": "        let pad = cellSize * 0.05",
        },
    ]

    try:
        for case in cases:
            restore()
            row = {
                "name": case["name"],
                "oracle": case["oracle"],
                "expected_layer": case["layer"],
                "red": False,
            }
            src = backups[case["file"]]
            if case["old"] not in src:
                row["detail"] = "needle missing"
                report.append(row)
                failed += 1
                print("FAIL", case["name"], "needle missing")
                continue
            case["file"].write_text(src.replace(case["old"], case["new"], 1))
            if not rebuild():
                row["detail"] = "build failed"
                report.append(row)
                failed += 1
                print("FAIL", case["name"], "build failed")
                restore()
                continue
            pdf = scratch / f"{case['name']}.pdf"
            layout_path = scratch / f"{case['name']}.json"
            ts = typeset(case["manuscript"], pdf, layout_path)
            if ts.returncode != 0 or not pdf.is_file() or not layout_path.is_file():
                row["detail"] = "typeset failed after inject"
                row["layer"] = "Parser"
                report.append(row)
                failed += 1
                print("FAIL", case["name"], "typeset failed")
                restore()
                continue
            layout = json.loads(layout_path.read_text(encoding="utf-8"))
            layout_result = gate.layout_oracle(layout)
            preflight = gate.preflight_pdf(pdf)
            render = gate.render_oracle(pdf)
            hist_paper = gate.historical_paper(pdf) if case["manuscript"].name == "paper-sample.bch" else None
            hist_case = gate.historical_case_c(pdf) if case["manuscript"].name == "case-c.bch" else None
            observed_layer = gate.fault_layer(
                typeset_ok=True,
                preflight_ok=preflight["ok"],
                layout_ok=layout_result["ok"],
                render_ok=render["ok"],
            )
            red = False
            detail = ""
            if case["oracle"] == "layout":
                red = not layout_result["ok"]
                detail = "; ".join(layout_result["errors"])
            elif case["oracle"] == "layout-overflow":
                red = bool(layout_result["overflows"]) or not layout_result["ok"]
                detail = "; ".join(layout_result["errors"]) or f"overflows={len(layout_result['overflows'])}"
            elif case["oracle"] == "preflight-cid0":
                red = preflight["cid0_count"] > 0 or not preflight["ok"]
                detail = f"cid0={preflight['cid0_count']} layout_ok={layout_result['ok']}"
                row["layout_ok"] = layout_result["ok"]
                row["render_ok"] = render["ok"]
            elif case["oracle"] == "render":
                red = not render["ok"]
                detail = "; ".join(render["errors"])
            elif case["oracle"] == "historical-ruby":
                red = hist_case is not None and not hist_case["ok"]
                detail = json.dumps(hist_case, ensure_ascii=False)
            elif case["oracle"] == "historical-table":
                red = hist_paper is not None and any(
                    r["name"] == "table-keep" and not r["ok"] for r in hist_paper["rows"]
                )
                detail = json.dumps(hist_paper, ensure_ascii=False)
            elif case["oracle"] == "historical-table-pad":
                red = hist_paper is not None and any(
                    r["name"] == "table-cell-pad" and not r["ok"] for r in hist_paper["rows"]
                )
                detail = json.dumps(hist_paper, ensure_ascii=False)
            elif case["oracle"] == "historical-entry":
                red = hist_paper is not None and any(
                    r["name"] == "listing-caption-once" and not r["ok"] for r in hist_paper["rows"]
                )
                detail = json.dumps(hist_paper, ensure_ascii=False)
            elif case["oracle"] == "historical-algorithm":
                red = hist_paper is not None and any(
                    r["name"] == "algorithm-gap" and not r["ok"] for r in hist_paper["rows"]
                )
                detail = json.dumps(hist_paper, ensure_ascii=False)
            elif case["oracle"] == "historical-fence":
                red = hist_paper is not None and any(
                    r["name"] == "fence-height" and not r["ok"] for r in hist_paper["rows"]
                )
                detail = json.dumps(hist_paper, ensure_ascii=False)
            row["red"] = red
            row["detail"] = detail[:500]
            row["observed_layer"] = observed_layer
            row["layout_ok"] = layout_result["ok"]
            row["preflight_ok"] = preflight["ok"]
            row["render_ok"] = render["ok"]
            if not red:
                failed += 1
                print("FAIL", case["name"], "oracle stayed green", detail[:160])
            else:
                print("PASS", case["name"], "oracle red", "layer", observed_layer)
            report.append(row)
            restore()
    finally:
        restore()
        rebuild()

    parser_ms = scratch / "parser-broken.bch"
    parser_ms.write_text("this manuscript has no front matter\n", encoding="utf-8")
    parser_pdf = scratch / "parser-broken.pdf"
    parser_layout = scratch / "parser-broken.json"
    ts = typeset(parser_ms, parser_pdf, parser_layout)
    parser_row = {
        "name": "parser-reject",
        "oracle": "typeset",
        "expected_layer": "Parser",
        "red": ts.returncode != 0,
        "observed_layer": "Parser" if ts.returncode != 0 else None,
        "detail": (ts.stderr or ts.stdout)[:300],
    }
    if not parser_row["red"]:
        failed += 1
        print("FAIL parser-reject stayed green")
    else:
        print("PASS parser-reject oracle red layer Parser")
    report.append(parser_row)

    out = {
        "ok": failed == 0,
        "failed": failed,
        "cases": report,
    }
    (proof / "inject-results.json").write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("inject failed", failed, "/", len(report))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
