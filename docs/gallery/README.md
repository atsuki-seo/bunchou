# Style gallery index

You are in the page-one PNG index. The repository hub is [README.md](../../README.md). Sibling indexes: [examples](../../examples/README.md), [example coverage matrix](../example-coverage-matrix.md), [authoring grammar](../authoring-grammar.md), [document class specification](../document-class-spec.md), [developing notes](../../DEVELOPING.md).

First-page PNG previews live beside this file (`*.png`). Regenerate them with `./tools/render_gallery.sh` (see [DEVELOPING.md](../../DEVELOPING.md)). Typeset commands use `bunchou` from an unpacked release archive. On Windows, use `bunchou.exe`. A developer checkout can substitute `.build/release/bunchou`. Reference classes still need `--style-path examples/styles`.

| Preview | Layout axis | Manuscript | Document class | Typeset | Verification |
| --- | --- | --- | --- | --- | --- |
| [paper-sample.png](paper-sample.png) | Horizontal jlreq, two-column tight (multi-page readable body, ruby, floats) | [examples/coverage-journal-tight.bch](../../examples/coverage-journal-tight.bch) | [examples/styles/article-2col-tight.json](../../examples/styles/article-2col-tight.json) | `bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf` | `python3 tools/verify_paper.py output/coverage-journal-tight.pdf` |
| [article-2col-compact.png](article-2col-compact.png) | Horizontal jlreq, two-column compact metrics | [examples/article-2col-compact-repr.bch](../../examples/article-2col-compact-repr.bch) | [examples/styles/article-2col-compact.json](../../examples/styles/article-2col-compact.json) | `bunchou examples/article-2col-compact-repr.bch --style-path examples/styles -o output/article-2col-compact-repr.pdf` | `tools/run_house_style_smoke.sh` (batch) |
| [english-western-2col.png](english-western-2col.png) | Horizontal western profile, `language: en`, two-column tight | [examples/english-paper-sample.bch](../../examples/english-paper-sample.bch) | [examples/styles/article-2col-tight.json](../../examples/styles/article-2col-tight.json) | `bunchou examples/english-paper-sample.bch --style-path examples/styles -o output/english-paper-sample.pdf` | — |
| [article-sugaku-1col.png](article-sugaku-1col.png) | Horizontal one-column (Sugaku reference profile) | [examples/article-repr.bch](../../examples/article-repr.bch) | [examples/styles/article-sugaku.json](../../examples/styles/article-sugaku.json) | `bunchou examples/article-repr.bch --style-path examples/styles -o output/article-repr.pdf` | `tools/run_house_style_smoke.sh` (batch) |
| [vertical-reference.png](vertical-reference.png) | Vertical `blockProgression`, mixed language | [examples/vertical-reference-repr.bch](../../examples/vertical-reference-repr.bch) | [examples/styles/article-1col-vertical.json](../../examples/styles/article-1col-vertical.json) | `bunchou examples/vertical-reference-repr.bch --style-path examples/styles -o output/vertical-reference-repr.pdf` | `tools/verify_vertical_profile_execution_plan.sh` |
| [journal-smoke.png](journal-smoke.png) | Front matter, folio streams, running marks, page bands (journal tight class) | [examples/article-2col-tight-journal-smoke.bch](../../examples/article-2col-tight-journal-smoke.bch) | [examples/styles/article-2col-tight-journal.json](../../examples/styles/article-2col-tight-journal.json) | `bunchou examples/article-2col-tight-journal-smoke.bch --style-path examples/styles -o output/journal-smoke.pdf` | — |
| [coverage-lists.png](coverage-lists.png) | List specimen (itemize, enumerate, description, nested, tight/loose, continuation, JA hanging and kinsoku) | [examples/coverage-lists.bch](../../examples/coverage-lists.bch) | [examples/styles/article-2col-tight.json](../../examples/styles/article-2col-tight.json) | `bunchou examples/coverage-lists.bch --style-path examples/styles -o output/coverage-lists.pdf` | `python3 tools/verify_example_coverage.py` |

## Related manuscripts (not in the PNG set)

These manuscripts are listed in [examples/README.md](../../examples/README.md) for coverage, torture, ruby, and conference layouts that are not in the page-one PNG set. Feature-to-manuscript rows are in [example-coverage-matrix.md](../example-coverage-matrix.md):

| Manuscript | Class | Typeset |
| --- | --- | --- |
| [examples/case-c.bch](../../examples/case-c.bch) | `article-2col` | `bunchou examples/case-c.bch --style-path examples/styles -o output/case-c.pdf` |
| [examples/coverage-journal-tight.bch](../../examples/coverage-journal-tight.bch) | `article-2col-tight` | `bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf` |
| [examples/coverage-sugaku.bch](../../examples/coverage-sugaku.bch) | `article-sugaku` | `bunchou examples/coverage-sugaku.bch --style-path examples/styles -o output/coverage-sugaku.pdf` |
| [examples/coverage-compact.bch](../../examples/coverage-compact.bch) | `article-2col-compact` | `bunchou examples/coverage-compact.bch --style-path examples/styles -o output/coverage-compact.pdf` |
| [examples/coverage-conference.bch](../../examples/coverage-conference.bch) | `article-2col` | `bunchou examples/coverage-conference.bch --style-path examples/styles -o output/coverage-conference.pdf` |
| [examples/coverage-vertical.bch](../../examples/coverage-vertical.bch) | `article-1col-vertical` | `bunchou examples/coverage-vertical.bch --style-path examples/styles -o output/coverage-vertical.pdf` |
| [examples/coverage-western.bch](../../examples/coverage-western.bch) | `article-2col-tight` | `bunchou examples/coverage-western.bch --style-path examples/styles -o output/coverage-western.pdf` |
| [examples/coverage-journal-furniture.bch](../../examples/coverage-journal-furniture.bch) | `article-2col-tight-journal` | `bunchou examples/coverage-journal-furniture.bch --style-path examples/styles -o output/coverage-journal-furniture.pdf` |
| [examples/coverage-letter.bch](../../examples/coverage-letter.bch) | `letter` | `bunchou examples/coverage-letter.bch --style-path examples/styles -o output/coverage-letter.pdf` |
| [examples/coverage-article-ua.bch](../../examples/coverage-article-ua.bch) | bundled `article` | `bunchou examples/coverage-article-ua.bch -o output/coverage-article-ua.pdf` |
| [examples/torture-page-boundary.bch](../../examples/torture-page-boundary.bch) | `article-2col-tight` | `bunchou examples/torture-page-boundary.bch --style-path examples/styles -o output/torture-page-boundary.pdf` |
| [examples/torture-vertical-boundary.bch](../../examples/torture-vertical-boundary.bch) | `article-1col-vertical` | `bunchou examples/torture-vertical-boundary.bch --style-path examples/styles -o output/torture-vertical-boundary.pdf` |

The PNG set still uses page 1. Feature-visible pages for the coverage manuscripts, without changing that first-page policy, are listed in [docs/example-coverage-matrix.md](../example-coverage-matrix.md).

Bundled `article` (no `--style-path`) is the default when a manuscript omits `profile:`.