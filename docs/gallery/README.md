# Style gallery index

First-page PNG previews live beside this file (`*.png`). Regenerate them with `./tools/render_gallery.sh` (see [DEVELOPING.md](../../DEVELOPING.md)). Typeset commands assume a release build at `.build/release/bunchou` and `--style-path examples/styles` for reference classes.

| Preview | Layout axis | Manuscript | Document class | Typeset | Verification |
| --- | --- | --- | --- | --- | --- |
| [paper-sample.png](paper-sample.png) | Horizontal jlreq, two-column tight (abstract, keywords, JA/EN title block) | [examples/paper-sample.bch](../../examples/paper-sample.bch) | [examples/styles/article-2col-tight.json](../../examples/styles/article-2col-tight.json) | `.build/release/bunchou examples/paper-sample.bch --style-path examples/styles -o output/paper-sample.pdf` | `python3 tools/verify_paper.py output/paper-sample.pdf` |
| [article-2col-compact.png](article-2col-compact.png) | Horizontal jlreq, two-column compact metrics | [examples/article-2col-compact-repr.bch](../../examples/article-2col-compact-repr.bch) | [examples/styles/article-2col-compact.json](../../examples/styles/article-2col-compact.json) | `.build/release/bunchou examples/article-2col-compact-repr.bch --style-path examples/styles -o output/article-2col-compact-repr.pdf` | `tools/run_house_style_smoke.sh` (batch) |
| [english-western-2col.png](english-western-2col.png) | Horizontal western profile, `language: en`, two-column tight | [examples/english-paper-sample.bch](../../examples/english-paper-sample.bch) | [examples/styles/article-2col-tight.json](../../examples/styles/article-2col-tight.json) | `.build/release/bunchou examples/english-paper-sample.bch --style-path examples/styles -o output/english-paper-sample.pdf` | — |
| [article-sugaku-1col.png](article-sugaku-1col.png) | Horizontal one-column (Sugaku reference profile) | [examples/article-repr.bch](../../examples/article-repr.bch) | [examples/styles/article-sugaku.json](../../examples/styles/article-sugaku.json) | `.build/release/bunchou examples/article-repr.bch --style-path examples/styles -o output/article-repr.pdf` | `tools/run_house_style_smoke.sh` (batch) |
| [vertical-reference.png](vertical-reference.png) | Vertical `blockProgression`, mixed language | [examples/vertical-reference-repr.bch](../../examples/vertical-reference-repr.bch) | [examples/styles/article-1col-vertical.json](../../examples/styles/article-1col-vertical.json) | `.build/release/bunchou examples/vertical-reference-repr.bch --style-path examples/styles -o output/vertical-reference-repr.pdf` | `tools/verify_vertical_profile_execution_plan.sh` |
| [journal-smoke.png](journal-smoke.png) | Front matter, folio streams, running marks, page bands (journal tight class) | [examples/article-2col-tight-journal-smoke.bch](../../examples/article-2col-tight-journal-smoke.bch) | [examples/styles/article-2col-tight-journal.json](../../examples/styles/article-2col-tight-journal.json) | `.build/release/bunchou examples/article-2col-tight-journal-smoke.bch --style-path examples/styles -o output/journal-smoke.pdf` | — |

## Related manuscripts (not in the PNG set)

These appear in [examples/README.md](../../examples/README.md) when you need ruby and conference furniture without journal folio smoke:

| Manuscript | Class | Typeset |
| --- | --- | --- |
| [examples/case-c.bch](../../examples/case-c.bch) | `article-2col` | `.build/release/bunchou examples/case-c.bch --style-path examples/styles -o output/case-c.pdf` |

Legacy one-file sources [examples/english-paper-sample.txt](../../examples/english-paper-sample.txt) and [examples/vertical-reference-repr.txt](../../examples/vertical-reference-repr.txt) mirror the `.bch` gallery manuscripts for migration tests.

Bundled `article` (no `--style-path`) is documented in [DEVELOPING.md](../../DEVELOPING.md); use [examples/layout-fill-article.txt](../../examples/layout-fill-article.txt) for a one-column probe on the shipped class.