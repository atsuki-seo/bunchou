# Bunchou

A horizontal Japanese typesetting system in Swift. Pass a manuscript and it writes a PDF.

```bash
swift build -c release
.build/release/bunchou examples/paper-sample.txt -o output/paper-sample.pdf
```

Place `NotoSerifJP-Regular.otf` and `NotoSansJP-Regular.otf` in `fonts/`, or pass `--font` for the Japanese serif. Latin Modern and Latin Modern Math are read from TeX Live. The Japanese font files are not stored in this repository.

Layout decisions live in `BunchouCore`. PDF writing lives in `BunchouPDF`. The layout stage does not depend on PDF output.

The manuscript uses `key: value` fields, `#` headings, `$...$` and `$$...$$` math, and `:::` blocks. See `examples/paper-sample.txt`.

The current scope is horizontal setting: ruby, emphasis dots, headings, footnotes, tables, journal and national-convention titles, figures, noad mathematics, listings, algorithms, commutative diagrams, and references. Running heads, page numbers, endnotes, warichu, and tables split across pages are not included.

```bash
.build/release/bunchou examples/case-c.txt -o output/case-c.pdf
python3 tools/verify_paper.py output/paper-sample.pdf
python3 tools/observe_paper.py
```

