# Examples

You are in the manuscript index. The repository hub is [README.md](../README.md). Sibling indexes: [style gallery](../docs/gallery/README.md), [example coverage matrix](../docs/example-coverage-matrix.md), [authoring grammar](../docs/authoring-grammar.md), [document class specification](../docs/document-class-spec.md), [developing notes](../DEVELOPING.md).

Manuscripts under this directory typeset with the release CLI and optional reference document classes in [styles/](styles/). Syntax and class fields are specified in [docs/document-class-spec.md](../docs/document-class-spec.md).

Build the CLI once from the repository root:

```bash
swift build -c release
```

Most rows below need `--style-path examples/styles` because classes other than bundled `article` live only under [styles/](styles/). Manuscripts name a class with YAML front matter `profile:`.

Output PDFs are written under `output/` by convention (`output/` is gitignored).

## Task index

| Goal | Manuscript | Class (`profile` / `style:`) | Stylesheet | Typeset | Verification |
| --- | --- | --- | --- | --- | --- |
| README quick start; multi-page journal sample (ruby, notes, math, floats, readable body) | [coverage-journal-tight.bch](coverage-journal-tight.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf` | `python3 tools/verify_paper.py output/coverage-journal-tight.pdf` |
| List containers (itemize, enumerate, description, nested, tight/loose, hanging, kinsoku) | [coverage-lists.bch](coverage-lists.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/coverage-lists.bch --style-path examples/styles -o output/coverage-lists.pdf` | `python3 tools/verify_example_coverage.py` |
| House-style smoke baseline (compact bilingual journal sample) | [paper-sample.bch](paper-sample.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/paper-sample.bch --style-path examples/styles -o output/paper-sample.pdf` | `python3 tools/verify_paper.py output/paper-sample.pdf` |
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
| Sugaku coverage (theorems, figure, table) | [coverage-sugaku.bch](coverage-sugaku.bch) | `article-sugaku` | [styles/article-sugaku.json](styles/article-sugaku.json) | `.build/release/bunchou examples/coverage-sugaku.bch --style-path examples/styles -o output/coverage-sugaku.pdf` | `python3 tools/verify_example_coverage.py` |
| Compact coverage (italic quantities, figure, table) | [coverage-compact.bch](coverage-compact.bch) | `article-2col-compact` | [styles/article-2col-compact.json](styles/article-2col-compact.json) | `.build/release/bunchou examples/coverage-compact.bch --style-path examples/styles -o output/coverage-compact.pdf` | `python3 tools/verify_example_coverage.py` |
| Conference coverage (ruby, kenten, footnote, floats) | [coverage-conference.bch](coverage-conference.bch) | `article-2col` | [styles/article-2col.json](styles/article-2col.json) | `.build/release/bunchou examples/coverage-conference.bch --style-path examples/styles -o output/coverage-conference.pdf` | `python3 tools/verify_example_coverage.py` |
| Vertical coverage (mixed text, tate-chu-yoko, warichu, floats) | [coverage-vertical.bch](coverage-vertical.bch) | `article-1col-vertical` | [styles/article-1col-vertical.json](styles/article-1col-vertical.json) | `.build/release/bunchou examples/coverage-vertical.bch --style-path examples/styles -o output/coverage-vertical.pdf` | `python3 tools/verify_example_coverage.py` |
| Western coverage (`language: en`, figure, table) | [coverage-western.bch](coverage-western.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/coverage-western.bch --style-path examples/styles -o output/coverage-western.pdf` | `python3 tools/verify_example_coverage.py` |
| Letter coverage (one-column western leading) | [coverage-letter.bch](coverage-letter.bch) | `letter` | [styles/letter.json](styles/letter.json) | `.build/release/bunchou examples/coverage-letter.bch --style-path examples/styles -o output/coverage-letter.pdf` | `python3 tools/verify_example_coverage.py` |
| Bundled `article` UA default | [coverage-article-ua.bch](coverage-article-ua.bch) | *(omitted)* | bundled `article` | `.build/release/bunchou examples/coverage-article-ua.bch -o output/coverage-article-ua.pdf` | `python3 tools/verify_example_coverage.py` |
| Journal furniture coverage (readable multi-page body) | [coverage-journal-furniture.bch](coverage-journal-furniture.bch) | `article-2col-tight-journal` | [styles/article-2col-tight-journal.json](styles/article-2col-tight-journal.json) | `.build/release/bunchou examples/coverage-journal-furniture.bch --style-path examples/styles -o output/coverage-journal-furniture.pdf` | `python3 tools/verify_example_coverage.py` |
| Horizontal page-boundary torture | [torture-page-boundary.bch](torture-page-boundary.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/torture-page-boundary.bch --style-path examples/styles -o output/torture-page-boundary.pdf` | `python3 tools/verify_example_coverage.py` |
| Vertical page-boundary torture | [torture-vertical-boundary.bch](torture-vertical-boundary.bch) | `article-1col-vertical` | [styles/article-1col-vertical.json](styles/article-1col-vertical.json) | `.build/release/bunchou examples/torture-vertical-boundary.bch --style-path examples/styles -o output/torture-vertical-boundary.pdf` | `python3 tools/verify_example_coverage.py` |
| Math coverage (roots, scripts, matrices, cases) | [coverage-math.bch](coverage-math.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/coverage-math.bch --style-path examples/styles -o output/coverage-math.pdf` | `python3 tools/verify_example_coverage.py` |
| Picture / TikZ coverage (CLI figure `picture:`) | [coverage-tikz.bch](coverage-tikz.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/coverage-tikz.bch --style-path examples/styles -o output/coverage-tikz.pdf` | `python3 tools/verify_example_coverage.py` |
| UML coverage (CLI figure `uml:`) | [coverage-uml.bch](coverage-uml.bch) | `article-2col-tight` | [styles/article-2col-tight.json](styles/article-2col-tight.json) | `.build/release/bunchou examples/coverage-uml.bch --style-path examples/styles -o output/coverage-uml.pdf` | `python3 tools/verify_example_coverage.py` |

Feature-to-manuscript rows live in [docs/example-coverage-matrix.md](../docs/example-coverage-matrix.md).

Style gallery thumbnails and the same typeset commands are indexed in [docs/gallery/README.md](../docs/gallery/README.md).

Regenerate layout-fill manuscripts after class JSON changes:

```bash
python3 tools/gen_layout_fill.py --all
```

## Document classes only

JSON under [styles/](styles/) is described in [styles/README.md](styles/README.md). Bundled `article` (no `--style-path` required) is documented in [DEVELOPING.md](../DEVELOPING.md).

## Developers

Regression commands, measurement docs, and the compile pipeline (`Parser` → `Typesetter` → `PDFWriter`) stay in [DEVELOPING.md](../DEVELOPING.md). Feature-level proof recipes live under [.cursor/skills/verify-bunchou/features/](../.cursor/skills/verify-bunchou/features/). The item-level system campaign is [.cursor/skills/coverage-system-campaign/SKILL.md](../.cursor/skills/coverage-system-campaign/SKILL.md).

## Flat `.txt` manuscripts

One-file manuscripts (`english-paper-sample.txt`, `letter-sample.txt`, `table-features.txt`, and layout-fill `*.txt`) remain as migration inputs. `Parser.parse` rejects a file that does not start with `---`. Prefer the `.bch` manuscripts above for new work.