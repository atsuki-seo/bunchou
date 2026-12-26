# Bunchou

A horizontal Japanese typesetting system in Swift. Pass a manuscript and it writes a PDF.

```bash
swift build -c release
.build/release/bunchou examples/paper-sample.txt -o output/paper-sample.pdf
```

Place `NotoSerifJP-Regular.otf` and `NotoSansJP-Regular.otf` in `fonts/`, or pass `--font` for the Japanese serif. Latin Modern and Latin Modern Math are read from TeX Live. The Japanese font files are not stored in this repository.

Layout decisions live in `BunchouCore`. PDF writing lives in `BunchouPDF`. The layout stage does not depend on PDF output.

The manuscript uses `key: value` fields, `#` headings, `$...$` and `$$...$$` math, and `:::` blocks. Every manuscript needs `style: journal`, `style: taikai`, `style: sugaku`, or `style: jps`. `style: sugaku` selects *Sugaku* numbering. `style: jps` selects the JPS journal body size and leading. Optional `font-size` and `line-height` override the body size and leading. Each value must be a positive number with `pt`, as in `font-size: 10.5pt`. After those values are resolved, Bunchou rejects the manuscript when the Japanese ink height is at least the leading. `## 謝辞` and `## 付録` start those blocks. A figure with `span: true` is set at the top of a two-column page. See `examples/paper-sample.txt` and `examples/journal-repr.txt`.

The current scope is horizontal setting: ruby, emphasis dots, headings, footnotes, tables, journal and national-convention titles, figures, noad mathematics, listings, algorithms, commutative diagrams, and references. Running heads, page numbers, endnotes, warichu, and tables split across pages are not included.

```bash
.build/release/bunchou examples/case-c.txt -o output/case-c.pdf
python3 tools/verify_paper.py output/paper-sample.pdf
python3 tools/observe_paper.py
python3 tools/measure_house.py output/paper-sample.pdf
python3 tools/measure_house.py --layout journal path/to/kana-journal.pdf
python3 tools/measure_house.py --layout journal --size 10.5 --leading 14.882 path/to/override.pdf
```

