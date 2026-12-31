#!/usr/bin/env python3
"""System-test oracle for the full CLI pipeline: corpus typeset, all-page raster, preflight, gates."""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import time
from dataclasses import asdict, dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TRACE = ROOT / "docs" / "pipeline-system-traceability.json"
EXAMPLE_MATRIX = ROOT / "docs" / "example-coverage-matrix.json"
BIN = ROOT / ".build" / "release" / "bunchou"
STYLE = ROOT / "examples" / "styles"
DPI = int(os.environ.get("SYSTEM_VERIFY_DPI", "120"))


def run(cmd: list[str], *, cwd: Path | None = None) -> tuple[int, str]:
    try:
        out = subprocess.check_output(
            cmd, text=True, stderr=subprocess.STDOUT, cwd=cwd or ROOT
        )
        return 0, out
    except subprocess.CalledProcessError as exc:
        return exc.returncode, exc.output


def pages_of(pdf: Path) -> int:
    code, info = run(["pdfinfo", str(pdf)])
    if code != 0:
        raise RuntimeError(f"pdfinfo failed for {pdf}")
    for line in info.splitlines():
        if line.startswith("Pages:"):
            return int(line.split(":", 1)[1].strip())
    raise RuntimeError(f"no Pages in pdfinfo for {pdf}")


def typeset(manuscript: Path, pdf: Path, style_path: bool) -> int:
    cmd = [str(BIN), str(manuscript), "-o", str(pdf)]
    if style_path:
        cmd[2:2] = ["--style-path", str(STYLE)]
    return run(cmd)[0]


@dataclass
class Preflight:
    ok: bool
    pages: int = 0
    embedded_fonts: bool = True
    selectable_text: bool = True
    replacement_char: bool = False
    media_a4: bool = False
    trim_a4: bool = False
    media_box: str = ""
    trim_box: str = ""
    errors: list[str] = field(default_factory=list)


def trim_is_a4(boxed: str) -> bool:
    m = re.search(
        r"TrimBox:\s+([\d.+-]+)\s+([\d.+-]+)\s+([\d.+-]+)\s+([\d.+-]+)", boxed
    )
    if not m:
        return False
    w = float(m.group(3)) - float(m.group(1))
    h = float(m.group(4)) - float(m.group(2))
    return abs(w - 595.28) < 0.06 and abs(h - 841.89) < 0.06


def preflight_pdf(pdf: Path) -> Preflight:
    pf = Preflight(ok=True)
    if not pdf.is_file():
        pf.ok = False
        pf.errors.append("missing pdf")
        return pf
    try:
        pf.pages = pages_of(pdf)
    except RuntimeError as exc:
        pf.ok = False
        pf.errors.append(str(exc))
        return pf
    _, fonts = run(["pdffonts", str(pdf)])
    _, info = run(["pdfinfo", str(pdf)])
    _, boxed = run(["pdfinfo", "-box", str(pdf)])
    _, text = run(["pdftotext", "-layout", str(pdf), "-"])
    for line in fonts.splitlines():
        if not line or line.startswith("name") or "---" in line:
            continue
        parts = line.split()
        if len(parts) < 6:
            continue
        emb, sub = parts[-4], parts[-3]
        if emb != "yes":
            pf.embedded_fonts = False
            pf.errors.append(f"font not embedded: {line.strip()}")
        if "CID" in line and sub == "no":
            pf.embedded_fonts = False
            pf.errors.append(f"CID font subset no: {line.strip()}")
    pf.selectable_text = len(text.strip()) > 2
    pf.replacement_char = "\ufffd" in text
    pf.media_a4 = "595.28 x 841.89" in info
    pf.trim_a4 = trim_is_a4(boxed)
    for line in boxed.splitlines():
        if line.startswith("MediaBox:"):
            pf.media_box = line.split(":", 1)[1].strip()
        if line.startswith("TrimBox:"):
            pf.trim_box = line.split(":", 1)[1].strip()
    if "MediaBox:" not in boxed or "TrimBox:" not in boxed:
        pf.ok = False
        pf.errors.append("missing MediaBox or TrimBox")
    if not pf.embedded_fonts:
        pf.ok = False
    if not pf.selectable_text:
        pf.ok = False
        pf.errors.append("empty pdftotext")
    if pf.replacement_char:
        pf.ok = False
        pf.errors.append("U+FFFD in extracted text")
    return pf


def rasterize_all_pages(pdf: Path, out_dir: Path) -> list[str]:
    out_dir.mkdir(parents=True, exist_ok=True)
    prefix = out_dir / "page"
    for old in out_dir.glob("page-*.png"):
        old.unlink()
    code, _ = run(
        ["pdftoppm", "-png", "-r", str(DPI), str(pdf), str(prefix)]
    )
    if code != 0:
        return []
    return sorted(str(p) for p in out_dir.glob("page-*.png"))


def fault_layer(kind: str) -> str:
    return {
        "typeset": "Parser",
        "preflight": "PDFWriter",
        "coverage": "Typesetter",
        "observe": "Typesetter",
        "verify_paper": "Typesetter",
        "house_smoke": "Typesetter",
        "math": "Parser",
        "tikz": "Parser",
        "uml": "Parser",
    }.get(kind, "Typesetter")


def profile_of(manuscript: Path) -> str:
    text = manuscript.read_text(encoding="utf-8")
    if not text.startswith("---"):
        return "article"
    end = text.find("\n---", 3)
    block = text[3:end] if end != -1 else text[3:]
    for line in block.splitlines():
        if line.startswith("profile:"):
            return line.split(":", 1)[1].strip().strip("\"'")
    return "article"


def columns_of(manuscript: Path) -> int:
    profile = profile_of(manuscript)
    for candidate in (
        STYLE / f"{profile}.json",
        ROOT / "Sources" / "BunchouCore" / "DocumentClasses" / f"{profile}.json",
        ROOT / "Sources" / "BunchouCore" / "DocumentClasses" / "article.json",
    ):
        if candidate.is_file():
            data = json.loads(candidate.read_text(encoding="utf-8"))
            return int(data.get("defaultColumns") or 1)
    return 1


def unique_corpus_manuscripts() -> list[tuple[str, bool]]:
    matrix = json.loads(EXAMPLE_MATRIX.read_text(encoding="utf-8"))
    trace = json.loads(TRACE.read_text(encoding="utf-8"))
    seen: dict[str, bool] = {}
    for row in matrix["rows"]:
        ms = row["manuscript"]
        seen[ms] = bool(row.get("stylePath", True))
    for ms in matrix.get("keep_existing", []):
        seen.setdefault(ms, True)
    for entry in trace.get("geometry_profiles", []):
        seen[entry["manuscript"]] = bool(entry.get("style_path", True))
    for entry in trace.get("gallery_typeset", []):
        seen[entry["manuscript"]] = bool(entry.get("style_path", True))
    for entry in trace.get("items", []):
        seen.setdefault(entry["manuscript"], True)
    return sorted((ms, sp) for ms, sp in seen.items())


def gate_subprocess(
    name: str, cmd: list[str], manifest: dict, kind: str
) -> bool:
    t0 = time.monotonic()
    code, out = run(cmd)
    ok = code == 0
    manifest["gates"].append(
        {
            "name": name,
            "cmd": cmd,
            "exit": code,
            "ok": ok,
            "fault_layer": fault_layer(kind),
            "seconds": round(time.monotonic() - t0, 2),
            "tail": out.splitlines()[-12:] if out else [],
        }
    )
    return ok


def main() -> int:
    run_id = os.environ.get("RUN_ID") or f"system-{int(time.time())}"
    proof = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "output" / "verify-proof" / run_id
    proof.mkdir(parents=True, exist_ok=True)
    pdf_dir = proof / "pdfs"
    png_root = proof / "png"
    pdf_dir.mkdir(exist_ok=True)
    png_root.mkdir(exist_ok=True)

    if not BIN.is_file():
        print("FAIL missing release binary; run: swift build -c release", file=sys.stderr)
        return 1

    manifest: dict = {
        "run_id": run_id,
        "proof_dir": str(proof),
        "dpi": DPI,
        "manuscripts": [],
        "gates": [],
        "ok": True,
    }

    failed = 0
    for ms_rel, style_path in unique_corpus_manuscripts():
        ms = ROOT / ms_rel
        stem = Path(ms_rel).stem
        pdf = pdf_dir / f"{stem}.pdf"
        entry: dict = {
            "manuscript": ms_rel,
            "style_path": style_path,
            "pdf": str(pdf.relative_to(proof)),
        }
        if not ms.is_file():
            entry["ok"] = False
            entry["fault_layer"] = fault_layer("typeset")
            entry["error"] = "missing manuscript"
            manifest["manuscripts"].append(entry)
            manifest["ok"] = False
            failed += 1
            continue
        if typeset(ms, pdf, style_path) != 0:
            entry["ok"] = False
            entry["fault_layer"] = fault_layer("typeset")
            entry["error"] = "typeset exit != 0"
            manifest["manuscripts"].append(entry)
            manifest["ok"] = False
            failed += 1
            continue
        pf = preflight_pdf(pdf)
        entry["preflight"] = asdict(pf)
        pngs = rasterize_all_pages(pdf, png_root / stem)
        entry["png_count"] = len(pngs)
        entry["png_dir"] = str((png_root / stem).relative_to(proof))
        if pf.pages and len(pngs) != pf.pages:
            pf.ok = False
            pf.errors.append(f"png {len(pngs)} != pages {pf.pages}")
            entry["preflight"] = asdict(pf)
        vertical = "vertical" in stem or stem.startswith("coverage-vertical") or stem.startswith("torture-vertical")
        columns = columns_of(ms)
        geom_path = proof / "geometry" / f"{stem}.json"
        geom_path.parent.mkdir(exist_ok=True)
        geom_cmd = [
            sys.executable,
            str(ROOT / "tools/probe_pdf_geometry.py"),
            str(pdf),
            "--json",
            str(geom_path),
            "--columns",
            str(columns),
        ]
        if vertical:
            geom_cmd.append("--vertical")
        geom_code, geom_out = run(geom_cmd)
        entry["geometry"] = {
            "ok": geom_code == 0,
            "path": str(geom_path.relative_to(proof)),
            "tail": geom_out.splitlines()[-8:],
        }
        entry["ok"] = pf.ok and len(pngs) == pf.pages and geom_code == 0
        if not entry["ok"]:
            entry["fault_layer"] = fault_layer("preflight" if not pf.ok else "observe")
            manifest["ok"] = False
            failed += 1
        manifest["manuscripts"].append(entry)

    coverage_scratch = proof / "coverage-scratch"
    coverage_scratch.mkdir(exist_ok=True)
    paper_pdf = pdf_dir / "paper-sample.pdf"
    case_pdf = pdf_dir / "case-c.pdf"
    if not paper_pdf.is_file():
        typeset(ROOT / "examples/paper-sample.bch", paper_pdf, True)
    if not case_pdf.is_file():
        typeset(ROOT / "examples/case-c.bch", case_pdf, True)

    observe_json = proof / "observe.json"
    observe_render = proof / "observe-png"
    observe_render.mkdir(exist_ok=True)
    if not gate_subprocess(
        "observe_paper",
        [
            sys.executable,
            str(ROOT / "tools/observe_paper.py"),
            "--json",
            str(observe_json),
            "--paper",
            str(paper_pdf),
            "--case-c",
            str(case_pdf),
            "--render-dir",
            str(observe_render),
        ],
        manifest,
        "observe",
    ):
        manifest["ok"] = False
        failed += 1

    for gate in (
        ("house_style_smoke", ["./tools/run_house_style_smoke.sh"], "house_smoke"),
        (
            "verify_example_coverage",
            [
                sys.executable,
                str(ROOT / "tools/verify_example_coverage.py"),
                str(coverage_scratch),
            ],
            "coverage",
        ),
        (
            "verify_paper",
            [sys.executable, str(ROOT / "tools/verify_paper.py"), str(paper_pdf)],
            "verify_paper",
        ),
        ("math_verify", ["./tools/run_math_verify.sh"], "math"),
        ("tikz_verify", ["./tools/run_tikz_verify.sh"], "tikz"),
        ("uml_verify", ["./tools/run_uml_verify.sh"], "uml"),
        (
            "measure_jlreq",
            [sys.executable, str(ROOT / "tools/measure_jlreq.py"), "--skip-build", "--out", str(proof / "jlreq")],
            "coverage",
        ),
        (
            "check_jlreq_oracles",
            [sys.executable, str(ROOT / "tools/check_jlreq_oracles.py"), str(proof / "jlreq" / "measure.json")],
            "coverage",
        ),
    ):
        if not gate_subprocess(gate[0], gate[1], manifest, gate[2]):
            manifest["ok"] = False
            failed += 1

    house_scratch = Path(os.environ.get("TMPDIR", "/tmp")) / f"bunchou-house-smoke-{run_id}"
    house_png = png_root / "house-style"
    house_pdf_dir = pdf_dir / "house-style"
    house_pdf_dir.mkdir(exist_ok=True)
    house_pages = 0
    if house_scratch.is_dir():
        for pdf in sorted(house_scratch.glob("*.pdf")):
            dest = house_pdf_dir / pdf.name
            dest.write_bytes(pdf.read_bytes())
            png_dir = house_png / pdf.stem
            pngs = rasterize_all_pages(dest, png_dir)
            house_pages += len(pngs)
            pf = preflight_pdf(dest)
            geom_path = proof / "geometry" / f"house-{pdf.stem}.json"
            geom_path.parent.mkdir(exist_ok=True)
            house_ms = ROOT / "examples" / f"{pdf.stem}.bch"
            columns = columns_of(house_ms) if house_ms.is_file() else 1
            geom_code, geom_out = run(
                [
                    sys.executable,
                    str(ROOT / "tools/probe_pdf_geometry.py"),
                    str(dest),
                    "--json",
                    str(geom_path),
                    "--columns",
                    str(columns),
                ]
            )
            entry = {
                "manuscript": f"house-style:{pdf.stem}",
                "pdf": str(dest.relative_to(proof)),
                "preflight": asdict(pf),
                "png_count": len(pngs),
                "png_dir": str(png_dir.relative_to(proof)),
                "geometry": {"ok": geom_code == 0, "path": str(geom_path.relative_to(proof)), "tail": geom_out.splitlines()[-4:]},
                "ok": pf.ok and geom_code == 0 and (pf.pages == 0 or len(pngs) == pf.pages),
            }
            if not entry["ok"]:
                entry["fault_layer"] = fault_layer("preflight" if not pf.ok else "observe")
                manifest["ok"] = False
                failed += 1
            manifest["manuscripts"].append(entry)
    manifest["house_style_pages"] = house_pages

    manifest["summary"] = {
        "manuscripts": len(manifest["manuscripts"]),
        "manuscript_failures": sum(1 for m in manifest["manuscripts"] if not m.get("ok")),
        "gate_failures": sum(1 for g in manifest["gates"] if not g["ok"]),
    }
    (proof / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8"
    )

    print(f"proof: {proof}")
    print(f"manifest: {proof / 'manifest.json'}")
    print(
        "summary:",
        manifest["summary"],
        "overall:",
        "PASS" if manifest["ok"] else "FAIL",
    )
    return 1 if failed or not manifest["ok"] else 0


if __name__ == "__main__":
    sys.exit(main())