# Bunchou

A horizontal Japanese typesetting system in Swift. Pass a manuscript and it writes a PDF.

```bash
swift build -c release
.build/release/bunchou examples/paper-sample.txt -o output/paper-sample.pdf
```

Place `NotoSerifJP-Regular.otf` and `NotoSansJP-Regular.otf` in `fonts/`, or pass `--font` for the Japanese serif. Latin Modern and Latin Modern Math are read from TeX Live. The Japanese font files are not stored in this repository.

Layout decisions live in `BunchouCore`. PDF writing lives in `BunchouPDF`. The layout stage does not depend on PDF output.

Document class defaults live as JSON under `Sources/BunchouCore/DocumentClasses/`. Add a new `*.json` file and rebuild; `StyleRegistry` loads every file in that folder. See `docs/document-class-spec.md`.

The manuscript uses `key: value` fields, `#` headings, `$...$` and `$$...$$` math, and `:::` blocks. Style names are generic document classes: `jp-journal-2col`, `jp-conference-2col`, `jp-math-article`, `jp-physics-article`, and `letter-article`. Legacy names `journal`, `taikai`, `sugaku`, and `jps` still resolve to those bundles. You may omit `style:` when `bunchou.toml` sets `default_style` or when you pass `--style`; otherwise Bunchou errors after resolve. Priority is manuscript `style:` > `--style` > `bunchou.toml` > error. `jp-math-article` selects per-section theorem numbering. `jp-physics-article` selects the physics society body size and leading. `letter-article` selects US Letter paper and one-column body tokens. Optional `font-size` and `line-height` override the body size and leading. Each value must be a positive number with `pt`, as in `font-size: 10.5pt`. After those values are resolved, Bunchou rejects the manuscript when the Japanese ink height is at least the leading. `## 謝辞` and `## 付録` start those blocks. A figure with `span: true` is set at the top of a two-column page. See `examples/paper-sample.txt`, `examples/journal-repr.txt`, and `examples/letter-article-sample.txt`.

The current scope is horizontal setting: ruby, emphasis dots, headings, footnotes, tables, journal and national-convention titles, figures, noad mathematics, listings, algorithms, commutative diagrams, and references. Running heads, page numbers, endnotes, warichu, and tables split across pages are not included.

```bash
.build/release/bunchou examples/case-c.txt -o output/case-c.pdf
python3 tools/verify_paper.py output/paper-sample.pdf
python3 tools/observe_paper.py
python3 tools/measure_house.py output/paper-sample.pdf
python3 tools/measure_house.py --layout jp-journal-2col path/to/kana-journal.pdf
python3 tools/measure_house.py --layout jp-journal-2col --size 10.5 --leading 14.882 path/to/override.pdf
python3 tools/measure_house.py --layout letter-article output/letter-article-sample.pdf
python3 tools/measure_house.py --layout letter-article --reference https://bitcoin.org/bitcoin.pdf
```

