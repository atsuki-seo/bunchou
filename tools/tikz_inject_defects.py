#!/usr/bin/env python3
"""Inject one defect per repaired gate and require the matching oracle to fail."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def run(cmd: list[str], cwd: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)


def main() -> int:
    root = repo_root()
    sys.path.insert(0, str(root / "tools"))
    import tikz_cli_campaign as camp

    report: list[str] = []
    failed = 0
    paint = root / "Sources" / "BunchouCore" / "Picture" / "PicturePaint.swift"
    writer = root / "Sources" / "BunchouPDF" / "PDFWriter.swift"
    measure = root / "Sources" / "BunchouCore" / "Picture" / "PictureMeasure.swift"
    backups = {p: p.read_text() for p in (paint, writer, measure)}

    def restore() -> None:
        for path, text in backups.items():
            path.write_text(text)

    def rebuild() -> bool:
        return run(["swift", "build", "-c", "release"], root).returncode == 0

    try:
        needle = "clipStack.append(pts.map { (x: xPt($0.x), y: yPt($0.y)) })"
        if needle not in backups[paint]:
            report.append("clip inject: needle missing")
            failed += 1
        else:
            paint.write_text(backups[paint].replace(needle, "_ = pts // injected drop clip"))
            if not rebuild():
                report.append("clip inject: build failed")
                failed += 1
            else:
                row = root / "output/verify-proof/tikz-conformance/rows/TZ-P11.bch"
                pdf = Path("/tmp/tikz-inject-clip.pdf")
                ts = run(
                    [
                        str(root / ".build/release/bunchou"),
                        str(row),
                        "--style-path",
                        str(root / "examples/styles"),
                        "-o",
                        str(pdf),
                    ],
                    root,
                )
                flags = camp.probe_pdf(pdf.read_bytes()) if pdf.is_file() else {}
                if ts.returncode == 0 and flags.get("clip"):
                    report.append("clip inject: oracle stayed green")
                    failed += 1
                else:
                    report.append("clip inject: oracle red as required")
        restore()

        legal = 'content += "/Pattern cs /\\(name) scn\\n"'
        illegal = 'content += "/\\(name) cs /\\(name) scn\\n"'
        if legal not in backups[writer]:
            report.append("pattern inject: needle missing")
            failed += 1
        else:
            writer.write_text(backups[writer].replace(legal, illegal))
            if not rebuild():
                report.append("pattern inject: build failed")
                failed += 1
            else:
                row = root / "output/verify-proof/tikz-conformance/rows/TZ-P14.bch"
                pdf = Path("/tmp/tikz-inject-pattern.pdf")
                ts = run(
                    [
                        str(root / ".build/release/bunchou"),
                        str(row),
                        "--style-path",
                        str(root / "examples/styles"),
                        "-o",
                        str(pdf),
                    ],
                    root,
                )
                text = camp.pdf_search_text(pdf.read_bytes()) if pdf.is_file() else ""
                bad = "/P1 cs" in text or "/Pattern cs" not in text
                if ts.returncode == 0 and not bad:
                    report.append("pattern inject: oracle stayed green")
                    failed += 1
                else:
                    report.append("pattern inject: oracle red as required")
        restore()

        old = "return PictureLower.lower(picture).bbox"
        new = "var bbox = PictureLower.lower(picture).bbox; bbox.maxX += 1.0; return bbox"
        if old not in backups[measure]:
            report.append("page-size inject: needle missing")
            failed += 1
        else:
            measure.write_text(backups[measure].replace(old, new))
            oracle = run([sys.executable, str(root / "tools/tikz_live_oracle.py")], root)
            if oracle.returncode == 0:
                report.append("page-size inject: oracle stayed green")
                failed += 1
            else:
                report.append("page-size inject: oracle red as required")
        restore()
    finally:
        restore()
        rebuild()

    out = root / ".audit" / "tikz-inject-defects.txt"
    out.parent.mkdir(exist_ok=True)
    out.write_text("\n".join(report) + "\n")
    print("\n".join(report))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
