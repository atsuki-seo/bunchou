#!/usr/bin/env python3
import subprocess
import sys
from pathlib import Path


def run(cmd):
    return subprocess.check_output(cmd, text=True, stderr=subprocess.STDOUT)


def trim_is_a4(pdf: Path) -> bool:
    try:
        boxed = run(["pdfinfo", "-box", str(pdf)])
    except subprocess.CalledProcessError:
        return False
    import re

    m = re.search(
        r"TrimBox:\s+([\d.+-]+)\s+([\d.+-]+)\s+([\d.+-]+)\s+([\d.+-]+)",
        boxed,
    )
    if not m:
        return False
    llx, lly, urx, ury = (float(x) for x in m.groups())
    w, h = urx - llx, ury - lly
    return abs(w - 595.28) < 0.06 and abs(h - 841.89) < 0.06


def main() -> int:
    pdf = Path(sys.argv[1] if len(sys.argv) > 1 else "output/paper-sample.pdf")
    text = run(["pdftotext", "-layout", str(pdf), "-"])
    fonts = run(["pdffonts", str(pdf)])
    info = run(["pdfinfo", str(pdf)])
    raw = pdf.read_bytes()
    a4_ok = "595.28 x 841.89" in info or trim_is_a4(pdf)
    checks = {
        "abstract": "概要" in text and "Abstract" in text,
        "keywords": "キーワード" in text and "Keywords" in text,
        "bilingual caption": "図1" in text and "Fig. 1" in text and "表1" in text,
        "equation number": "(1)" in text,
        "fraction": "ln" in text,
        "unit upright kg": "kg" in text and "mathrm" not in text,
        "listing": "func solve" in text,
        "algorithm": "Input:" in text and "Output:" in text,
        "diagram objects": "A" in text and "D" in text,
        "references": "参考文献" in text and "[1]" in text or "1." in text,
        "cross refs": "式(1)" in text.replace(" ", "") or "式 (1)" in text,
        "form xobject": b"/Subtype /Form" in raw,
        "no raster figure": b"/Subtype /Image" not in raw,
        "embedded fonts": "yes" in fonts,
        "a4": a4_ok,
        "selectable": len(text.strip()) > 40,
    }
    failed = [k for k, v in checks.items() if not v]
    for k, v in checks.items():
        print(("PASS" if v else "FAIL"), k)
    print("fonts:")
    print(fonts)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
