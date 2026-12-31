#!/usr/bin/env python3
"""Stage-2 CLI campaign: typeset all 82 matrix rows, raster every page, check paint rows."""
from __future__ import annotations

import json
import re
import subprocess
import sys
import zlib
from pathlib import Path

PAINT_REQUIRE = {
    "path-shade-axial": "shading",
    "path-shadedraw": "shading",
    "lib-shadings": "shading",
    "path-pattern-fill": "pattern",
    "lib-patterns": "pattern",
    "lib-patterns-meta": "pattern",
    "lib-fadings": "soft_mask",
    "path-clip-mask": "clip",
}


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
        "shading": "/ShadingType" in text or "/Type /Shading" in text or re.search(r"\bsh\b", text) is not None,
        "pattern": "/PatternType" in text or ("/Pattern" in text and "scn" in text),
        "soft_mask": "/SMask" in text,
        "clip": re.search(r"W\s*\*?\s*n", text) is not None,
    }


def page_count(pdf: Path) -> int:
    proc = subprocess.run(["pdfinfo", str(pdf)], capture_output=True, text=True, check=True)
    for line in proc.stdout.splitlines():
        if line.startswith("Pages:"):
            return int(line.split()[1])
    raise RuntimeError(f"no Pages in pdfinfo for {pdf}")


def raster_all(pdf: Path, dest: Path) -> list[Path]:
    dest.mkdir(parents=True, exist_ok=True)
    prefix = dest / "page"
    subprocess.check_call(["pdftoppm", "-png", "-r", "120", str(pdf), str(prefix)])
    pages = sorted(dest.glob("page*.png"))
    return pages


def read_png_rgb(png: Path) -> tuple[int, int, bytes]:
    data = png.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise RuntimeError(f"not a PNG: {png}")
    pos = 8
    width = height = 0
    bit_depth = color_type = 0
    idat = bytearray()
    while pos < len(data):
        length = int.from_bytes(data[pos : pos + 4], "big")
        tag = data[pos + 4 : pos + 8]
        chunk = data[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if tag == b"IHDR":
            width = int.from_bytes(chunk[0:4], "big")
            height = int.from_bytes(chunk[4:8], "big")
            bit_depth = chunk[8]
            color_type = chunk[9]
        elif tag == b"IDAT":
            idat.extend(chunk)
        elif tag == b"IEND":
            break
    if bit_depth != 8 or color_type not in (2, 6):
        raise RuntimeError(f"unsupported PNG {png} depth={bit_depth} type={color_type}")
    raw = zlib.decompress(bytes(idat))
    bpp = 3 if color_type == 2 else 4
    stride = width * bpp
    rows = []
    i = 0
    prev = bytearray(stride)
    for _ in range(height):
        filt = raw[i]
        i += 1
        row = bytearray(raw[i : i + stride])
        i += stride
        if filt == 1:
            for x in range(stride):
                left = row[x - bpp] if x >= bpp else 0
                row[x] = (row[x] + left) & 255
        elif filt == 2:
            for x in range(stride):
                row[x] = (row[x] + prev[x]) & 255
        elif filt == 3:
            for x in range(stride):
                left = row[x - bpp] if x >= bpp else 0
                row[x] = (row[x] + ((left + prev[x]) // 2)) & 255
        elif filt == 4:
            for x in range(stride):
                a = row[x - bpp] if x >= bpp else 0
                b = prev[x]
                c = prev[x - bpp] if x >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                row[x] = (row[x] + pr) & 255
        elif filt != 0:
            raise RuntimeError(f"bad PNG filter {filt} in {png}")
        if bpp == 4:
            rgb = bytearray()
            for x in range(0, stride, 4):
                rgb.extend(row[x : x + 3])
            rows.append(bytes(rgb))
        else:
            rows.append(bytes(row))
        prev = row
    return width, height, b"".join(rows)


def ink_bbox_png(png: Path) -> tuple[int, int, int, int] | None:
    w, h, rgb = read_png_rgb(png)
    minx, miny, maxx, maxy = w, h, -1, -1
    for y in range(h):
        row = y * w * 3
        for x in range(w):
            i = row + x * 3
            r, g, b = rgb[i], rgb[i + 1], rgb[i + 2]
            if r < 250 or g < 250 or b < 250:
                if x < minx:
                    minx = x
                if y < miny:
                    miny = y
                if x > maxx:
                    maxx = x
                if y > maxy:
                    maxy = y
    if maxx < 0:
        return None
    return minx, miny, maxx, maxy


def figure_ink_width_cm(png: Path, dpi: float) -> float | None:
    w, h, rgb = read_png_rgb(png)
    best = 0
    for y in range(h):
        row = y * w * 3
        run = 0
        for x in range(w):
            i = row + x * 3
            ink = rgb[i] < 250 or rgb[i + 1] < 250 or rgb[i + 2] < 250
            if ink:
                run += 1
                if run > best:
                    best = run
            else:
                run = 0
    if best == 0:
        return None
    return best * 2.54 / dpi


def color_span(png: Path) -> int:
    w, h, rgb = read_png_rgb(png)
    colors: set[tuple[int, int, int]] = set()
    for y in range(0, h, 2):
        row = y * w * 3
        for x in range(0, w, 2):
            i = row + x * 3
            r, g, b = rgb[i], rgb[i + 1], rgb[i + 2]
            if r < 250 or g < 250 or b < 250:
                colors.add((r // 16, g // 16, b // 16))
    return len(colors)


def write_row_manuscript(path: Path, case: dict, matrix_id: str) -> None:
    math = (case.get("math_source") or "").strip()
    pic = (case.get("picture_source") or "").strip()
    lines = [
        "---",
        "profile: article-2col-tight",
        "title: 行確認",
        "title-en: Row check",
        "authors:",
        "  - name: 観測 花子",
        "abstract: 一行の図を PDF に載せる。",
        "keywords: [図形]",
        "---",
        "= 行",
        "",
        "```bunchou-figure",
        f"id: {matrix_id}",
    ]
    if math:
        lines.append("diagram:")
        lines.extend(math.splitlines())
    else:
        lines.append("picture:")
        lines.extend(pic.splitlines() or [pic])
    lines.append(f"caption: {matrix_id}")
    lines.append(f"caption-en: {case['id']}")
    lines.append("```")
    lines.append("")
    path.write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    root = repo_root()
    proof = root / "output" / "verify-proof" / "tikz-conformance"
    pdf_dir = proof / "pdfs"
    png_dir = proof / "png"
    row_dir = proof / "rows"
    crop_dir = proof / "crops"
    for d in (pdf_dir, png_dir, row_dir, crop_dir):
        d.mkdir(parents=True, exist_ok=True)

    subprocess.check_call([sys.executable, str(root / "tools" / "gen_tikz_cli_manuscript.py")], cwd=root)
    binary = root / ".build" / "release" / "bunchou"
    if not binary.is_file():
        subprocess.check_call(["swift", "build", "-c", "release"], cwd=root)

    manuscript = root / "examples" / "coverage-tikz.bch"
    cli_pdf = pdf_dir / "coverage-tikz.pdf"
    proc = subprocess.run(
        [str(binary), str(manuscript), "--style-path", str(root / "examples" / "styles"), "-o", str(cli_pdf)],
        cwd=root,
        capture_output=True,
        text=True,
    )
    (proof / "cli-coverage.log").write_text(proc.stdout + proc.stderr)
    if proc.returncode != 0:
        print(proc.stderr, file=sys.stderr)
        print("tikz_cli_campaign: CLI failed on coverage-tikz.bch", file=sys.stderr)
        return 1

    pages = page_count(cli_pdf)
    rasters = raster_all(cli_pdf, png_dir / "coverage-tikz")
    if len(rasters) != pages:
        print(f"tikz_cli_campaign: raster count {len(rasters)} != pages {pages}", file=sys.stderr)
        return 1

    text = subprocess.run(["pdftotext", str(cli_pdf), "-"], capture_output=True, text=True, check=True).stdout
    matrix = json.loads((root / "docs" / "tikz-coverage-matrix.json").read_text())
    manifest = json.loads((root / "fixtures" / "tikz-corpus" / "manifest.json").read_text())
    by_id = {c["id"]: c for c in manifest["cases"]}
    missing_ids = [item["id"] for item in matrix["items"] if item["id"] not in text]
    if missing_ids:
        print("tikz_cli_campaign: captions missing " + ", ".join(missing_ids), file=sys.stderr)
        return 1

    flags = probe_pdf(cli_pdf.read_bytes())
    paint_errors: list[str] = []
    for cid, key in PAINT_REQUIRE.items():
        if not flags.get(key, False):
            paint_errors.append(f"coverage PDF missing {key} for {cid}")

    row_report = []
    for item in matrix["items"]:
        cid = item["test_id"]
        case = by_id[cid]
        ms = row_dir / f"{item['id']}.bch"
        write_row_manuscript(ms, case, item["id"])
        row_pdf = pdf_dir / f"{item['id']}.pdf"
        r = subprocess.run(
            [str(binary), str(ms), "--style-path", str(root / "examples" / "styles"), "-o", str(row_pdf)],
            cwd=root,
            capture_output=True,
            text=True,
        )
        row = {"matrix_id": item["id"], "corpus_id": cid, "cli_exit": r.returncode}
        if r.returncode != 0:
            row["error"] = r.stderr.strip()
            row_report.append(row)
            paint_errors.append(f"{item['id']}: CLI exit {r.returncode}: {r.stderr.strip()}")
            continue
        row_png = raster_all(row_pdf, png_dir / item["id"])
        row["pages"] = page_count(row_pdf)
        row["rasters"] = len(row_png)
        if row["rasters"] != row["pages"]:
            paint_errors.append(f"{item['id']}: raster mismatch")
        if cid in PAINT_REQUIRE:
            row_flags = probe_pdf(row_pdf.read_bytes())
            need = PAINT_REQUIRE[cid]
            row["paint"] = row_flags
            if not row_flags.get(need, False):
                paint_errors.append(f"{item['id']}: Bunchou PDF missing {need}")
            if need == "pattern":
                text = pdf_search_text(row_pdf.read_bytes())
                if "/Pattern cs" not in text:
                    paint_errors.append(f"{item['id']}: pattern fill does not select the Pattern color space")
            ref_pdf = root / "fixtures" / "tikz-corpus" / "reference-pdf" / f"{cid}.pdf"
            if ref_pdf.is_file() and row_png:
                ref_png_dir = crop_dir / f"{cid}-ref"
                sut_png_dir = crop_dir / f"{cid}-sut"
                raster_all(ref_pdf, ref_png_dir)
                raster_all(row_pdf, sut_png_dir)
                ref_png = next(iter(sorted(ref_png_dir.glob("page*.png"))), None)
                sut_png = next(iter(sorted(sut_png_dir.glob("page*.png"))), None)
                if ref_png and sut_png:
                    ref_box = ink_bbox_png(ref_png)
                    sut_box = ink_bbox_png(sut_png)
                    row["ref_ink"] = ref_box
                    row["sut_ink"] = sut_box
                    if cid in ("path-shade-axial", "path-shadedraw", "lib-shadings", "lib-fadings"):
                        span = color_span(sut_png)
                        row["sut_color_span"] = span
                        if span >= 0 and span < 2:
                            paint_errors.append(f"{item['id']}: shade/fading crop has no color span")
                    if cid == "path-clip-mask" and sut_png:
                        sut_w_cm = figure_ink_width_cm(sut_png, dpi=120)
                        row["clip_sut_w_cm"] = sut_w_cm
                        if sut_w_cm is None or sut_w_cm > 1.25:
                            paint_errors.append(
                                f"{item['id']}: clip figure ink width {sut_w_cm} cm exceeds 1.25 cm"
                            )
        row_report.append(row)

    report = {
        "cli_pdf": str(cli_pdf),
        "pages": pages,
        "rasters": len(rasters),
        "paint_flags": flags,
        "rows": row_report,
        "errors": paint_errors,
    }
    (proof / "manifest.json").write_text(json.dumps(report, indent=2) + "\n")
    if paint_errors:
        print("tikz_cli_campaign: FAILED", file=sys.stderr)
        for e in paint_errors:
            print(f"  - {e}", file=sys.stderr)
        return 1
    print(f"tikz_cli_campaign: OK pages={pages} rasters={len(rasters)} rows={len(row_report)}")
    print(f"proof {proof}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
