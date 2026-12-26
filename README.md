# Bunchou

A horizontal Japanese typesetting system in Swift. Pass a manuscript and it writes a PDF.

```bash
swift build -c release
.build/release/bunchou examples/case-c.txt -o output/case-c.pdf
```

Place `NotoSerifJP-Regular.otf` in `fonts/`, or pass `--font`. The font file is not stored in this repository.

Layout decisions live in `BunchouCore`. PDF writing lives in `BunchouPDF`. The layout stage does not depend on PDF output.

The current scope is horizontal setting: ruby, emphasis dots, headings, footnotes, tables, the IPSJ title block, figures, mathematics, and references. Running heads, page numbers, endnotes, warichu, and tables split across pages are not included.

```bash
.build/release/bunchou examples/with-extras.txt -o output/with-extras.pdf
```
