# Examples

Manuscripts under this directory typeset with the release CLI and optional reference document classes in [styles/](styles/). Syntax and class fields are specified in [docs/document-class-spec.md](../docs/document-class-spec.md).

Build the CLI once from the repository root:

```bash
swift build -c release
```

Most rows below need `--style-path examples/styles` because classes other than bundled `article` live only under [styles/](styles/). Manuscripts name a class with YAML front matter `profile:` (or a `style:` key in legacy one-file manuscripts).

Output PDFs are written under `output/` by convention (`output/` is gitignored).

## Task index

| Goal | Manuscript | Class (`profile` / `style:`) | Stylesheet | Typeset | Verification |
| --- | --- | --- | --- | --- | --- |
| README quick start; bilingual journal sample (math, floats, fonts) | [paper-sample.bch](paper-sample.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/paper-sample.bch --style-path examples/styles -o output/paper-sample.pdf` | `python3 tools/verify_paper.py output/paper-sample.pdf` |
| Conference case C (ruby, table caption, kenten) | [case-c.bch](case-c.bch) | `article-2col` | [styles/article-2col.json](styles/article-2col.json) | `.build/release/bunchou examples/case-c.bch --style-path examples/styles -o output/case-c.pdf` | `python3 tools/observe_paper.py` (case-c rows; see [DEVELOPING.md](../DEVELOPING.md)) |
| Journal smoke (twoside folio, running mark, page bands) | [article-2col-tight-journal-smoke.bch](article-2col-tight-journal-smoke.bch) | `article-2col-tight-journal` | [styles/article-2col-tight-journal.json](styles/article-2col-tight-journal.json) | `.build/release/bunchou examples/article-2col-tight-journal-smoke.bch --style-path examples/styles -o output/journal-smoke.pdf` | — |
| House-style reference profile (tight two-column) | [article-2col-tight-repr.bch](article-2col-tight-repr.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/article-2col-tight-repr.bch --style-path examples/styles -o output/article-2col-tight-repr.pdf` | `tools/run_house_style_smoke.sh` (batch) |
| House-style reference profile (compact two-column) | [article-2col-compact-repr.bch](article-2col-compact-repr.bch) | `article-2col-compact` | [styles/article-2col-compact.json](styles/article-2col-compact.json) | `.build/release/bunchou examples/article-2col-compact-repr.bch --style-path examples/styles -o output/article-2col-compact-repr.pdf` | `tools/run_house_style_smoke.sh` (batch) |
| Sugaku-style theorem profile | [article-repr.bch](article-repr.bch) | `article-sugaku` | [styles/article-sugaku.json](styles/article-sugaku.json) | `.build/release/bunchou examples/article-repr.bch --style-path examples/styles -o output/article-repr.pdf` | `tools/run_house_style_smoke.sh` (batch) |
| Layout fill probe (tight column metrics) | [layout-fill-article-2col-tight.bch](layout-fill-article-2col-tight.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/layout-fill-article-2col-tight.bch --style-path examples/styles -o output/layout-fill-tight.pdf` | `python3 tools/measure_house.py --layout article-2col-tight output/layout-fill-tight.pdf` |
| Layout fill probe (compact column metrics) | [layout-fill-article-2col-compact.bch](layout-fill-article-2col-compact.bch) | `article-2col-compact` | [styles/article-2col-compact.json](styles/article-2col-compact.json) | `.build/release/bunchou examples/layout-fill-article-2col-compact.bch --style-path examples/styles -o output/layout-fill-compact.pdf` | `python3 tools/measure_house.py --layout article-2col-compact output/layout-fill-compact.pdf` |
| Two-page conference submission (trim A4, size cap) | [article-taikai-2pp.bch](article-taikai-2pp.bch) | `article-2col` | [styles/article-2col.json](styles/article-2col.json) | `.build/release/bunchou examples/article-taikai-2pp.bch --style-path examples/styles -o output/article-taikai-2pp.pdf` | `tools/run_house_style_smoke.sh` (page count and font checks) |
| Figures, math, and bibliography on tight profile | [with-extras.bch](with-extras.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/with-extras.bch --style-path examples/styles -o output/with-extras.pdf` | — |
| Western two-column (`language: en`) on tight metrics | [english-paper-sample.bch](english-paper-sample.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/english-paper-sample.bch --style-path examples/styles -o output/english-paper-sample.pdf` | — |
| Vertical reference profile | [vertical-reference-repr.bch](vertical-reference-repr.bch) | `article-1col-vertical` | [styles/article-1col-vertical.json](styles/article-1col-vertical.json) | `.build/release/bunchou examples/vertical-reference-repr.bch --style-path examples/styles -o output/vertical-reference-repr.pdf` | `tools/verify_vertical_profile_execution_plan.sh` |

Style gallery thumbnails and the same typeset commands are indexed in [docs/gallery/README.md](../docs/gallery/README.md).

Regenerate layout-fill manuscripts after class JSON changes:

```bash
python3 tools/gen_layout_fill.py --all
```

## Document classes only

JSON under [styles/](styles/) is described in [styles/README.md](styles/README.md). Bundled `article` (no `--style-path` required) is documented in [DEVELOPING.md](../DEVELOPING.md).

## Developers

Regression commands, measurement docs, and the compile pipeline (`Parser` → `Typesetter` → `PDFWriter`) stay in [DEVELOPING.md](../DEVELOPING.md). Agent-oriented proof recipes live under [.cursor/skills/verify-bunchou/features/](../.cursor/skills/verify-bunchou/features/).

## Legacy `.txt` manuscripts

Older one-file manuscripts (`english-paper-sample.txt`, `letter-sample.txt`, `table-features.txt`, and layout-fill `*.txt`) remain for migration tests. Prefer the `.bch` manuscripts above for new work.