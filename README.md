# Bunchou

A horizontal Japanese typesetting system in Swift. Pass a manuscript and it writes a PDF.

```bash
swift build -c release
.build/release/bunchou examples/paper-sample.txt --style-path examples/styles -o output/paper-sample.pdf
```

Place `NotoSerifJP-Regular.otf` and `NotoSansJP-Regular.otf` in `fonts/`, or pass `--font` for the Japanese serif. Latin Modern and Latin Modern Math are read from TeX Live. The Japanese font files are not stored in this repository.

Layout decisions live in `BunchouCore`. PDF writing lives in `BunchouPDF`. The layout stage does not depend on PDF output.

The engine ships one document class, `article`, as JSON under `Sources/BunchouCore/DocumentClasses/`. Additional classes are JSON files on a `--style-path` directory (see `examples/styles/` for reference sheets and `docs/document-class-spec.md`).

The manuscript uses `key: value` fields, `#` headings, `$...$` and `$$...$$` math, and `:::` blocks. You may omit `style:`; Bunchou then uses the UA default page setup (the same tokens as bundled `article`). To use another class, set `style:` to a name defined in your stylesheet directory and pass `--style-path`. You may also rely on `bunchou.toml` `default_style` or `--style`. Priority is manuscript `style:` > `--style` > `bunchou.toml` > UA default. Unknown `style:` names still error at resolve. Optional `font-size` and `line-height` override the body size and leading. Each value must be a positive number with `pt`, as in `font-size: 10.5pt`. After those values are resolved, Bunchou rejects the manuscript when the Japanese ink height is at least the leading. `## 謝辞` and `## 付録` start those blocks. A figure with `span: true` is set at the top of a two-column page.

The current scope is horizontal setting: ruby, emphasis dots, headings, footnotes, configurable endnotes and warichu (class `notes` in JSON, preamble overrides), tables (including row splits with repeated header rows), structured title blocks, figures (image paths or `diagram:` / `source:` MathDraw), noad mathematics, listings, algorithms, commutative diagrams with optional `\draw` / `\node` overlays, references, and per-class `pageStyle`. Furniture defaults are measured from legacy TeX classes (`docs/page-furniture-measure.md`).

```bash
.build/release/bunchou examples/paper-sample.txt --style-path examples/styles -o output/paper-sample.pdf
.build/release/bunchou examples/case-c.txt --style-path examples/styles -o output/case-c.pdf
python3 tools/verify_paper.py output/paper-sample.pdf
python3 tools/observe_paper.py
python3 tools/measure_house.py output/paper-sample.pdf
python3 tools/measure_house.py --layout article-2col-tight path/to/kana-fill.pdf
```