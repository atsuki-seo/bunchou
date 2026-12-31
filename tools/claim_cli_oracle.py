#!/usr/bin/env python3
"""Judge live UML and TikZ coverage rows from CLI PDFs against spec claims."""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from pdf_draw_observe import observe_pdf, raster_page  # noqa: E402
from tikz_cli_campaign import figure_ink_width_cm  # noqa: E402
from measure_diagram_labels import measure_pdf  # noqa: E402

BIN = Path(os.environ.get("BUNCHOU_VERIFY_BIN", ROOT / ".build" / "release" / "bunchou"))
PROOF = Path(os.environ.get("CLAIM_ORACLE_PROOF", ROOT / "output" / "verify-proof" / "claim-oracles"))


def typeset(manuscript: Path, pdf: Path, style_path: bool = False) -> subprocess.CompletedProcess[str]:
    pdf.parent.mkdir(parents=True, exist_ok=True)
    cmd = [str(BIN), str(manuscript), "-o", str(pdf)]
    if style_path:
        cmd[1:1] = ["--style-path", str(ROOT / "examples" / "styles")]
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)


def fail(errors: list[str], row: str, message: str) -> None:
    errors.append(f"{row}: {message}")


def need_text(obs: dict, needle: str, errors: list[str], row: str) -> None:
    if needle not in obs["text"]:
        fail(errors, row, f"missing glyph {needle!r}")


def need(cond: bool, errors: list[str], row: str, message: str) -> None:
    if not cond:
        fail(errors, row, message)


def ink_wh(obs: dict) -> tuple[float, float]:
    box = obs.get("ink_bbox") or {}
    return float(box.get("width_cm") or 0), float(box.get("height_cm") or 0)


def judge_uml(item: dict, obs: dict | None, proc: subprocess.CompletedProcess[str], errors: list[str]) -> None:
    row = item["id"]
    if row.startswith("UM-N"):
        need(proc.returncode != 0, errors, row, "fail-closed input was accepted")
        return
    need(proc.returncode == 0, errors, row, f"CLI exit {proc.returncode}: {proc.stderr.strip()}")
    if obs is None:
        return
    text = obs["text"]
    glyphs = {
        "UM-A01": ["Order", "Line"],
        "UM-A02": ["order1"],
        "UM-A03": ["Sales"],
        "UM-A04": ["OrderService"],
        "UM-A05": ["Car", "Wheel"],
        "UM-A06": [":AppServer"],
        "UM-A07": ["Entity"],
        "UM-A08": ["Customer", "PlaceOrder"],
        "UM-A09": ["Receive"],
        "UM-A10": ["Idle", "Running"],
        "UM-A11": ["Alice", "Bob", "hello"],
        "UM-A12": ["Alice", "Bob"],
        "UM-A13": ["Login"],
        "UM-A14": ["Clock"],
        "UM-A15": ["Order"],
        "UM-C01": ["Order"],
        "UM-C02": ["+id: String"],
        "UM-C03": ["+place()"],
        "UM-C05": ["Order"],
        "UM-C06": ["Payable"],
        "UM-C07": ["Shape"],
        "UM-C08": ["Order", "Document"],
        "UM-C09": ["Order"],
        "UM-R02": ["contains"],
        "UM-R03": ["1", "*"],
        "UM-O01": ["order1 : Order"],
        "UM-O02": ["id = 7"],
        "UM-P02": ["Sales", "Order"],
        "UM-P03": ["merge"],
        "UM-K02": ["IOrder"],
        "UM-K03": ["IPay"],
        "UM-S02": ["Axle"],
        "UM-D01": [":AppServer"],
        "UM-D02": ["app.war"],
        "UM-F01": ["Entity"],
        "UM-F02": ["SalesProfile"],
        "UM-U01": ["PlaceOrder"],
        "UM-U02": ["Customer"],
        "UM-U03": ["include"],
        "UM-U04": ["extend"],
        "UM-U05": ["Sales", "PlaceOrder"],
        "UM-Y07": ["[ok]"],
        "UM-T04": ["start"],
        "UM-Q05": ["alt"],
        "UM-M02": ["1:"],
        "UM-I01": ["ref", "Login"],
        "UM-G03": ["t"],
        "UM-G04": ["tick"],
        "UM-L01": ["Order", "order1 : Order", "Alice"],
    }
    for needle in glyphs.get(row, []):
        need_text(obs, needle, errors, row)
    if row in {"UM-C05"}:
        need("entity" in text, errors, row, "stereotype entity missing")
    if row in {"UM-C06"}:
        need("interface" in text, errors, row, "interface keyword missing")
    if row in {"UM-C07"}:
        need("{abstract}" in text, errors, row, "abstract mark missing")
    if row in {"UM-C09"}:
        need("«class»" not in text, errors, row, "class keyword should be omitted")
    if row in {"UM-C08", "UM-R08", "UM-K04"}:
        need(obs["hollow_triangles"] >= 1, errors, row, "hollow triangle missing")
        need(obs["filled_triangles"] == 0, errors, row, "triangle is filled")
    if row == "UM-F03":
        need(obs["filled_triangles"] >= 1, errors, row, "filled triangle missing")
    if row == "UM-R04":
        need(obs["hollow_diamonds"] >= 1, errors, row, "hollow diamond missing")
        need(obs["filled_diamonds"] == 0, errors, row, "diamond is filled")
    if row == "UM-R05":
        need(obs["filled_diamonds"] >= 1, errors, row, "filled diamond missing")
    if row in {"UM-R07", "UM-R08", "UM-P03", "UM-U03", "UM-U04", "UM-D03", "UM-Q04", "UM-K04"}:
        need(obs["dashed"], errors, row, "required dashed stroke missing")
    if row in {"UM-R01", "UM-O03", "UM-S03", "UM-D04"}:
        need(obs["stroke_count"] >= 1, errors, row, "solid connecting stroke missing")
        if row == "UM-R01":
            need(not obs["dashed"], errors, row, "association is dashed")
    if row in {"UM-R06", "UM-Y06", "UM-T04", "UM-I02", "UM-M03", "UM-Q03"}:
        need(obs["short_strokes"] >= 2, errors, row, "open arrowhead missing")
    if row in {"UM-Q02", "UM-A11"}:
        need(obs["filled_triangles"] >= 1, errors, row, "filled message arrow missing")
    if row in {"UM-U02"}:
        need(obs["circle_like"] >= 1 and obs["short_strokes"] >= 8, errors, row, "actor stick figure missing")
    if row in {"UM-A08"}:
        need(obs["circle_like"] >= 2 and obs["short_strokes"] >= 8, errors, row, "actor stick figure or use-case ellipse missing")
    if row in {"UM-U01"}:
        need(obs["circle_like"] >= 1, errors, row, "use-case ellipse missing")
    if row in {"UM-Y02", "UM-T02"}:
        need(obs["fill_count"] >= 1, errors, row, "filled initial circle missing")
    if row in {"UM-Y03", "UM-T03"}:
        need(obs["fill_count"] >= 1 and obs["circle_like"] >= 1, errors, row, "bullseye missing")
    if row in {"UM-Y04"}:
        need(obs["hollow_diamonds"] >= 1, errors, row, "decision diamond missing")
    if row in {"UM-C01", "UM-A15"}:
        need(obs["stroke_count"] >= 4, errors, row, "class rectangle missing")
    if row in {"UM-C04"}:
        need(obs["stroke_count"] >= 6, errors, row, "compartment separator missing")
    if row in {"UM-P01", "UM-A03", "UM-F02"}:
        need(obs["stroke_count"] >= 8, errors, row, "package tab missing")
    if row in {"UM-O01", "UM-A02"}:
        need(obs["stroke_count"] >= 5, errors, row, "underline missing")
    if row in {"UM-D01", "UM-A06"}:
        need(obs["stroke_count"] >= 8, errors, row, "node cube missing")
    if row in {"UM-Q01"}:
        need(obs["stroke_count"] >= 8, errors, row, "lifeline missing")
    if row in {"UM-G01", "UM-G02"}:
        need(obs["stroke_count"] >= 4, errors, row, "timeline missing")
    w, h = ink_wh(obs)
    if row in {"UM-A01", "UM-C08"}:
        need(w > 1.0, errors, row, "diagram ink missing")
    need(obs["pages"] >= 1, errors, row, "PDF has no pages")
    need(len(text.strip()) > 0, errors, row, "PDF has no extractable text")


def judge_tikz(item: dict, obs: dict | None, proc: subprocess.CompletedProcess[str], pdf: Path, errors: list[str]) -> None:
    row = item["id"]
    need(proc.returncode == 0, errors, row, f"CLI exit {proc.returncode}: {proc.stderr.strip()}")
    if obs is None:
        return
    w, h = ink_wh(obs)
    text = obs["text"]
    if row == "TZ-C01":
        need(abs(obs["longest_dx_cm"] - 2.0) < 0.08 and abs(obs["longest_dy_cm"] - 1.0) < 0.08, errors, row, "cartesian stroke is not 2 cm by 1 cm")
        box = obs.get("ink_bbox") or {}
        stroke_cx = (float(box.get("min_x_cm") or 0) + float(box.get("max_x_cm") or 0)) / 2.0
        info = subprocess.check_output(["pdfinfo", "-box", str(pdf)], text=True)
        trim = None
        for line in info.splitlines():
            if line.startswith("TrimBox:"):
                parts = line.split()
                trim = tuple(float(x) for x in parts[1:5])
        need(trim is not None, errors, row, "TrimBox missing")
        if trim:
            margin_pt = 25.0 * 72.0 / 25.4
            content_left = trim[0] + margin_pt
            content_right = trim[2] - margin_pt
            content_cx = ((content_left + content_right) / 2.0) * 2.54 / 72.0
            need(abs(stroke_cx - content_cx) < 0.45, errors, row, f"picture box is not the 2 cm stroke; stroke center {stroke_cx:.2f} cm vs content center {content_cx:.2f} cm")
    if row == "TZ-C02":
        need(abs(obs["longest_dx_cm"] - 2.0) < 0.08 and abs(obs["longest_dy_cm"]) < 0.08, errors, row, "polar ray is not 2 cm horizontal")
    if row == "TZ-C03":
        need(obs["clips"] >= 1 and obs["fill_count"] >= 1, errors, row, "canvas clip or fill missing")
    if row == "TZ-C04":
        need(abs(w - 2.0) < 0.12 and abs(h - 1.0) < 0.12, errors, row, "relative chain does not end at (2,1)")
    if row == "TZ-C05":
        need(obs["fill_count"] >= 1, errors, row, "barycentric mark missing")
    if row in {"TZ-C06", "TZ-LIB-intersections"}:
        need(obs["stroke_count"] >= 8, errors, row, "intersection mark missing")
    if row in {"TZ-C07", "TZ-LIB-calc"}:
        need(abs(w - 2.0) < 0.12, errors, row, "calc midpoint path missing")
    if row == "TZ-C08":
        need(h > 0.5, errors, row, "projection path missing")
    if row == "TZ-C09":
        need(obs["fill_count"] >= 1, errors, row, "pos=0.5 mark missing")
    if row == "TZ-P01":
        need(obs["stroke_count"] >= 2, errors, row, "lineto chain missing")
    if row == "TZ-P02":
        need(abs(w - 2.0) < 0.12 and abs(h - 1.0) < 0.12, errors, row, "hv rectangle missing")
    if row == "TZ-P03":
        need(obs["stroke_count"] >= 8 and abs(w - 3.0) < 0.2, errors, row, "cubic curve missing")
    if row == "TZ-P04":
        need(obs["circle_like"] >= 1 or obs["stroke_count"] >= 8, errors, row, "arc missing")
    if row in {"TZ-P05", "TZ-P09"}:
        need(obs["fill_count"] >= 1 and abs(w - 2.0) < 0.12 and abs(h - 1.0) < 0.12, errors, row, "filled 2cm by 1cm rectangle missing")
    if row == "TZ-P08":
        need(obs["dashed"] and abs(w - 2.0) < 0.12, errors, row, "dashed 2 cm stroke missing")
    if row == "TZ-P10":
        need(obs["fill_count"] >= 1 and obs["stroke_count"] >= 1, errors, row, "filldraw missing fill or stroke")
    if row == "TZ-P11":
        need(obs["clips"] >= 1, errors, row, "clip operator missing")
        pngs = raster_page(pdf, PROOF / "tikz" / "png" / row / "page")
        ink_w_cm = figure_ink_width_cm(pngs[0], dpi=120) if pngs else None
        need(ink_w_cm is not None, errors, row, "clip raster missing")
        if ink_w_cm is not None:
            need(ink_w_cm < 1.35, errors, row, f"clipped ink width {ink_w_cm:.2f} cm exceeds 1 cm window")
    if row in {"TZ-P12", "TZ-LIB-shadings"}:
        need(obs["has_shading"], errors, row, "shading missing")
    if row == "TZ-P13":
        need(obs["has_shading"] and obs["stroke_count"] >= 1, errors, row, "shadedraw missing shade or outline")
    if row in {"TZ-P14", "TZ-LIB-patterns", "TZ-LIB-patterns-meta"}:
        need(obs["has_pattern"], errors, row, "pattern fill missing")
    if row == "TZ-P15":
        need(obs["stroke_count"] >= 4, errors, row, "double stroke missing")
    if row == "TZ-P16":
        need(obs["stroke_count"] >= 3 and obs["short_strokes"] >= 2, errors, row, "end arrow tip missing")
    if row in {"TZ-A01", "TZ-A02", "TZ-A03", "TZ-A04", "TZ-LIB-arrows.meta"}:
        need(obs["short_strokes"] >= 2, errors, row, "arrow tip missing")
    if row == "TZ-A02":
        need(obs["short_strokes"] >= 8, errors, row, "hooks or bracket tips missing")
    if row == "TZ-PL04":
        need(obs["fill_count"] >= 3, errors, row, "scatter marks missing")
    if row == "TZ-N01":
        need("A" in text, errors, row, "node glyph A missing")
    if row == "TZ-N02":
        need("M" in text, errors, row, "midway node missing")
    if row == "TZ-N03":
        need("A" in text, errors, row, "minimum-size node missing")
    if row == "TZ-N04":
        need("ABC" in text, errors, row, "aligned node text missing")
    if row == "TZ-N05":
        need("A" in text and "B" in text and obs["circle_like"] >= 1, errors, row, "rectangle or circle node missing")
    if row == "TZ-N06":
        need("N" in text and "S" in text, errors, row, "anchored nodes missing")
    if row in {"TZ-N07", "TZ-LIB-positioning"}:
        need(obs["stroke_count"] >= 8, errors, row, "positioned nodes missing")
        if row == "TZ-N07":
            need(abs(h - 3.0) < 0.2, errors, row, "above=of gap is not 1 cm between 1 cm nodes")
        if row == "TZ-LIB-positioning":
            need(abs(w - 3.0) < 0.2, errors, row, "left=of gap is not 1 cm between 1 cm nodes")
    if row in {"TZ-T01", "TZ-T03"}:
        need(abs(w - 2.0) < 0.12, errors, row, "xshift=1cm did not place the second stroke")
    if row == "TZ-T02":
        need(abs(obs["longest_dy_cm"] - 2.0) < 0.08 and abs(obs["longest_dx_cm"]) < 0.08, errors, row, "rotate=90 did not make a vertical 2 cm stroke")
    if row == "TZ-T04":
        need(obs["dashed"], errors, row, "tikzset dashed style was not applied")
    if row == "TZ-M01":
        need(all(g in text for g in "ABCD"), errors, row, "matrix labels missing")
    if row == "TZ-M02":
        need("A" in text and "B" in text, errors, row, "spaced matrix labels missing")
    if row == "TZ-M03":
        need(all(g in text for g in ("r", "l", "x")), errors, row, "tree children missing")
    if row == "TZ-M04":
        need(all(g in text for g in ("a", "b", "c")), errors, row, "graph nodes missing")
    if row == "TZ-M05":
        need(obs["stroke_count"] >= 2, errors, row, "tikzcd arrows missing")
    if row == "TZ-D01":
        need(obs["stroke_count"] > 8 and h > 0.02, errors, row, "snake decoration missing")
    if row == "TZ-D02":
        need("x" in text and obs["stroke_count"] >= 4, errors, row, "brace or label missing")
    if row in {"TZ-P07", "TZ-PL01"}:
        need(abs(w - 3.14) < 0.2 and h > 0.7, errors, row, "sine plot missing")
    if row == "TZ-PL02":
        need(obs["stroke_count"] >= 2 and abs(w - 2.0) < 0.15 and abs(h - 1.5) < 0.15, errors, row, "plot file polyline missing")
    if row in {"TZ-PL03", "TZ-PL04", "TZ-LIB-datavis"}:
        need(obs["stroke_count"] >= 4, errors, row, "datavis axes missing")
    if row == "TZ-GD01":
        need(all(g in text for g in ("a", "b", "c", "d")), errors, row, "layered graph nodes missing")
    if row == "TZ-GD02":
        need(all(g in text for g in ("u", "v", "w")), errors, row, "necklace nodes missing")
    if row == "TZ-F01":
        need(obs["stroke_count"] >= 2, errors, row, "foreach list strokes missing")
    if row == "TZ-F02":
        need(obs["stroke_count"] >= 3, errors, row, "foreach slash strokes missing")
    if row == "TZ-F03":
        need(obs["stroke_count"] >= 4, errors, row, "nested foreach strokes missing")
    if row == "TZ-LIB-angles":
        need(obs["stroke_count"] >= 8, errors, row, "angle pic missing")
    if row == "TZ-LIB-backgrounds":
        need(obs["fill_count"] >= 1 and "fg" in text, errors, row, "background fill or foreground node missing")
    if row == "TZ-LIB-bbox":
        need(obs["stroke_count"] >= 5, errors, row, "local bounding box fit missing")
    if row == "TZ-LIB-decorations":
        need(obs["stroke_count"] > 8, errors, row, "zigzag decoration missing")
    if row == "TZ-LIB-fit":
        need("A" in text and "B" in text and obs["stroke_count"] >= 8, errors, row, "fit node missing")
    if row == "TZ-LIB-mindmap":
        need(all(g in text for g in ("core", "a", "b")), errors, row, "mindmap concepts missing")
    if row == "TZ-LIB-quotes":
        need("hi" in text, errors, row, "quoted edge label missing")
    if row == "TZ-LIB-shadows":
        need(obs["fill_count"] >= 1 and "X" in text, errors, row, "drop shadow missing")
    if row == "TZ-LIB-shapes":
        need(obs["stroke_count"] >= 8, errors, row, "diamond or star node missing")
    if row == "TZ-LIB-spy":
        need(obs["circle_like"] >= 1, errors, row, "spy lens missing")
    if row == "TZ-LIB-svg.path":
        need(abs(w - 2.0) < 0.15 and abs(h - 1.0) < 0.15, errors, row, "svg path corners missing")
    if row == "TZ-LIB-through":
        need(obs["circle_like"] >= 1, errors, row, "through circle missing")
        need(abs(w - 2.236) < 0.15 and abs(h - 2.236) < 0.15, errors, row, "through circle diameter is not 2*hypot(1,0.5)")
        need("$a$" in text or "a" in text, errors, row, "through target node missing")
    if row == "TZ-LIB-trees":
        need(all(g in text for g in ("root", "a", "b")), errors, row, "tree children missing")
    if row == "TZ-LIB-graphs":
        need(all(g in text for g in ("x", "y", "z")), errors, row, "graph circle nodes missing")
    if row == "TZ-LIB-graphdrawing":
        need(all(g in text for g in ("p", "q", "r")), errors, row, "layered chain missing")
    if row == "TZ-LIB-fadings":
        need(obs["has_soft_mask"] or obs["has_shading"], errors, row, "south fading missing")
    if row == "TZ-LIB-perspective":
        need(obs["stroke_count"] >= 1 and w > 0.5, errors, row, "perspective stroke missing")
    if row == "TZ-LIB-3d":
        need(abs(obs["longest_dx_cm"] - 2.0) < 0.08 and abs(obs["longest_dy_cm"] - 1.0) < 0.08, errors, row, "z=0 projection is not (2,1)")
    if row == "TZ-P06":
        need(obs["stroke_count"] >= 8, errors, row, "parabola or angle mark missing")
    need(obs["pages"] >= 1, errors, row, "PDF has no pages")


def secondary_tikz(item: dict, obs: dict) -> dict:
    ref = ROOT / "fixtures" / "tikz-corpus" / "reference-pdf" / f"{item['test_id']}.pdf"
    rec = {"id": item["id"], "reference_pdf": str(ref) if ref.is_file() else None}
    if not ref.is_file():
        rec["status"] = "unobserved"
        rec["reason"] = "reference PDF missing"
        return rec
    if not obs.get("ink_bbox"):
        rec["status"] = "recorded-partial"
        rec["reason"] = "SUT path ink is empty; text or shading rows keep LuaLaTeX page size only"
        info = subprocess.check_output(["pdfinfo", str(ref)], text=True)
        page = (0.0, 0.0)
        for line in info.splitlines():
            if line.startswith("Page size:"):
                parts = line.split()
                page = (float(parts[2]) * 2.54 / 72.0, float(parts[4]) * 2.54 / 72.0)
        rec["lualatex_page_cm"] = [round(page[0], 3), round(page[1], 3)]
        rec["sut_ink_cm"] = None
        rec["delta_cm"] = None
        return rec
    info = subprocess.check_output(["pdfinfo", str(ref)], text=True)
    page = (0.0, 0.0)
    for line in info.splitlines():
        if line.startswith("Page size:"):
            parts = line.split()
            page = (float(parts[2]) * 2.54 / 72.0, float(parts[4]) * 2.54 / 72.0)
    rec["lualatex_page_cm"] = [round(page[0], 3), round(page[1], 3)]
    rec["sut_ink_cm"] = [round(obs["ink_bbox"]["width_cm"], 3), round(obs["ink_bbox"]["height_cm"], 3)]
    rec["delta_cm"] = [
        round(abs(rec["sut_ink_cm"][0] - page[0]), 3),
        round(abs(rec["sut_ink_cm"][1] - page[1]), 3),
    ]
    rec["status"] = "recorded"
    return rec


def run_family(family: str) -> int:
    matrix = json.loads((ROOT / "docs" / f"{family}-coverage-matrix.json").read_text(encoding="utf-8"))
    pdf_dir = PROOF / family / "pdfs"
    png_dir = PROOF / family / "png"
    log_dir = PROOF / family / "logs"
    for d in (pdf_dir, png_dir, log_dir):
        d.mkdir(parents=True, exist_ok=True)
    errors: list[str] = []
    judgments = []
    derived = []
    for item in matrix["items"]:
        if item.get("status") == "意図的スキップ":
            judgments.append({"id": item["id"], "verdict": "skip", "quote": item.get("spec_quote")})
            continue
        manuscript = ROOT / item["manuscript"]
        pdf = pdf_dir / f"{item['id']}.pdf"
        style = family == "uml" and item["id"] == "UM-L01"
        proc = typeset(manuscript, pdf, style_path=style)
        (log_dir / f"{item['id']}.log").write_text(
            f"$ {BIN} {manuscript} -o {pdf}\nexit={proc.returncode}\n{proc.stdout}\n{proc.stderr}\n",
            encoding="utf-8",
        )
        obs = None
        if proc.returncode == 0 and pdf.is_file():
            obs = observe_pdf(pdf)
            raster_page(pdf, png_dir / item["id"] / "page")
            if family == "tikz":
                derived.append(secondary_tikz(item, obs))
        before = len(errors)
        if family == "uml":
            judge_uml(item, obs, proc, errors)
        else:
            judge_tikz(item, obs, proc, pdf, errors)
        if proc.returncode == 0 and pdf.is_file() and item.get("status") == "実装済み":
            if not (family == "uml" and item["id"].startswith("UM-N")):
                ink_dir = PROOF / family / "ink" / item["id"]
                measured = measure_pdf(item["id"], pdf, ppm_prefix=ink_dir)
                if measured["overflows"]:
                    fail(errors, item["id"], f"label overflow: {measured['overflows'][:2]}")
                if measured["overlaps"]:
                    fail(errors, item["id"], f"label overlap: {measured['overlaps'][:2]}")
                if measured["occlusions"]:
                    fail(errors, item["id"], f"label occlusion: {measured['occlusions'][:2]}")
                if measured["size_mismatches"]:
                    fail(errors, item["id"], f"layout/drawn size mismatch: {measured['size_mismatches'][:2]}")
                if measured["aabb_false_negatives"]:
                    fail(errors, item["id"], f"shape inside oracle gap: {measured['aabb_false_negatives'][:2]}")
        judgments.append(
            {
                "id": item["id"],
                "quote": item.get("spec_quote"),
                "manuscript": item.get("manuscript"),
                "observation": item.get("observation"),
                "fail_if": item.get("fail_if"),
                "verdict": "fail" if len(errors) > before else "pass",
                "errors": errors[before:],
            }
        )
    report = {"family": family, "judgments": judgments, "derived": derived, "errors": errors}
    (PROOF / f"{family}-claim-oracle.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if errors:
        print(f"FAIL {family} claim oracle", file=sys.stderr)
        for err in errors:
            print(" ", err, file=sys.stderr)
        return 1
    print(f"PASS {family} claim oracle rows={len(judgments)}")
    return 0


def main() -> int:
    family = sys.argv[1] if len(sys.argv) > 1 else ""
    if family not in {"uml", "tikz"}:
        print("usage: claim_cli_oracle.py uml|tikz", file=sys.stderr)
        return 2
    if not BIN.is_file():
        subprocess.check_call(["swift", "build", "-c", "release"], cwd=ROOT)
    return run_family(family)


if __name__ == "__main__":
    raise SystemExit(main())
