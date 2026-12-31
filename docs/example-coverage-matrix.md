# Example coverage matrix

You are in the feature-to-manuscript matrix. The repository hub is [README.md](../README.md). Sibling indexes: [examples](../examples/README.md), [style gallery](gallery/README.md), [authoring grammar](authoring-grammar.md), [document class specification](document-class-spec.md), [developing notes](../DEVELOPING.md).

Machine-readable source: [`example-coverage-matrix.json`](example-coverage-matrix.json). Each row names one authoring, house-style, writing-direction, pairwise, or torture feature and the `.bch` manuscript that carries it.

Existing atomic reference manuscripts, journal smoke, and layout-fill probes stay in place. New manuscripts add readable body text, figures, and the features that those short probes leave uncovered. Out-of-scope house-style IDs stay listed in the JSON and do not require a manuscript.

Oracle: `python3 tools/verify_example_coverage.py`. The oracle typesets each row, searches `pdftotext` output (plain and `-layout`) for the row needles, rejects U+FFFD, and checks optional `minPages` plus caption-order observation points. Fail-closed manuscripts: `python3 tools/verify_fail_closed.py`. That check requires a non-zero exit and no PDF.

## Roles

| Role | Manuscripts |
| --- | --- |
| Atomic / smoke (kept) | `paper-sample.bch`, `case-c.bch`, `*-repr.bch`, `article-2col-tight-journal-smoke.bch`, `english-paper-sample.bch`, `vertical-reference-repr.bch`, `article-taikai-2pp.bch`, `with-extras.bch` |
| Layout fill (kept) | `layout-fill-article-2col-tight.bch`, `layout-fill-article-2col-compact.bch` |
| Coverage | `coverage-journal-tight.bch`, `coverage-lists.bch`, `coverage-sugaku.bch`, `coverage-compact.bch`, `coverage-conference.bch`, `coverage-vertical.bch`, `coverage-western.bch`, `coverage-letter.bch`, `coverage-article-ua.bch`, `coverage-journal-furniture.bch`, `coverage-tikz.bch`, `coverage-uml.bch` |
| Torture | `torture-page-boundary.bch`, `torture-vertical-boundary.bch` |

## Authoring grammar

| Feature | Manuscript |
| --- | --- |
| Front matter, bilingual title block | `coverage-journal-tight.bch` |
| Headings, back matter | `coverage-journal-tight.bch` |
| Ruby, kenten, warichu, footnote, endnote | `coverage-journal-tight.bch` |
| Inline math, display math, align, cases, diagram | `coverage-journal-tight.bch` |
| Figure, table, spanning figure, spanning table | `coverage-journal-tight.bch` |
| Theorem, lemma, definition, proof | `coverage-journal-tight.bch`, `coverage-sugaku.bch` |
| Listing, algorithm | `coverage-journal-tight.bch` |
| `bunchou-align` | `coverage-journal-tight.bch` |
| Citation and xref | `coverage-journal-tight.bch` |
| Fail-closed parse, figure path, xref, label, and citation errors | `fixtures/fail-closed/*.bch` |
| Itemize / enumerate / description lists, nested, tight/loose, continuation, JA hanging, JA kinsoku | `coverage-lists.bch` |
| Vertical embedded list | `coverage-vertical.bch` |
| Tate-chu-yoko, vertical ruby / kenten / warichu / footnote | `coverage-vertical.bch` |
| Bundled `article` with no `profile` | `coverage-article-ua.bch` |
| Math constructs on a CLI manuscript | `coverage-math.bch` |
| Picture / TikZ figures on a CLI manuscript | `coverage-tikz.bch` |
| UML figures on a CLI manuscript | `coverage-uml.bch` |

## House-style matrix (in-scope IDs)

| ID | Manuscript |
| --- | --- |
| J1, J11 | `article-2col-tight-repr.bch` |
| J7, L2 | `case-c.bch` |
| S1–S4 | `coverage-sugaku.bch` |
| P1, P2 | `coverage-compact.bch` |
| T9 | `coverage-conference.bch` |
| W1 | `coverage-letter.bch` |
| W2, W3 | `coverage-western.bch` |
| Journal bands | `article-2col-tight-journal-smoke.bch`, `coverage-journal-furniture.bch` |

## Pairwise: profile × writing direction × float

Each in-scope profile is paired with its native writing direction and at least one float. Impossible pairs (a horizontal class set vertical, or the reverse) are omitted.

| Profile | Direction | Float | Manuscript |
| --- | --- | --- | --- |
| `article-2col-tight` | horizontal | figure | `paper-sample.bch`, `coverage-journal-tight.bch` |
| `article-2col-tight` | horizontal | table | `coverage-journal-tight.bch` |
| `article-2col-tight` | horizontal | spanning figure | `coverage-journal-tight.bch` |
| `article-2col-tight` | horizontal | listing | `coverage-journal-tight.bch` |
| `article-2col-tight` | horizontal | notes + floats at page ends | `torture-page-boundary.bch` |
| `article-2col-compact` | horizontal | figure | `coverage-compact.bch` |
| `article-2col-compact` | horizontal | table | `coverage-compact.bch` |
| `article-sugaku` | horizontal | figure | `coverage-sugaku.bch` |
| `article-sugaku` | horizontal | table | `coverage-sugaku.bch` |
| `article-2col` | horizontal | ruby | `coverage-conference.bch`, `case-c.bch` |
| `article-2col` | horizontal | figure | `coverage-conference.bch` |
| `article-2col` | horizontal | table | `coverage-conference.bch` |
| `article-1col-vertical` | vertical | table | `vertical-reference-repr.bch`, `coverage-vertical.bch` |
| `article-1col-vertical` | vertical | figure | `coverage-vertical.bch` |
| `article-1col-vertical` | vertical | listing | `coverage-vertical.bch` |
| `article-1col-vertical` | vertical | notes + floats at page ends | `torture-vertical-boundary.bch` |
| western `language: en` on tight | horizontal | figure | `coverage-western.bch` |
| western `language: en` on tight | horizontal | table | `coverage-western.bch` |
| `letter` | horizontal | figure | `coverage-letter.bch` |
| `letter` | horizontal | table | `coverage-letter.bch` |
| bundled `article` | horizontal | figure | `coverage-article-ua.bch` |
| `article-2col-tight-journal` | horizontal | page bands | `article-2col-tight-journal-smoke.bch` |
| `article-2col-tight-journal` | horizontal | readable multi-page body | `coverage-journal-furniture.bch` |

## Gallery crop proposal

`tools/render_gallery.sh` still rasterizes page 1. Pages that show the named features, after typesetting, are:

| Manuscript | Feature-visible pages | Why |
| --- | --- | --- |
| `coverage-lists.bch` | 1 all list features (itemize through JA kinsoku) | Single-page readable specimen for the gallery row |
| `coverage-journal-tight.bch` | 1 ruby, warichu, notes, math; 2 figure and table; 3 spanning floats; 4 theorems, listing, diagram | Page 1 is the first-page preview; later pages carry the floats |
| `coverage-vertical.bch` | 2 mixed body; 3 tate-chu-yoko, ruby, kenten, warichu; 8 table; 9 figure | Page 1 currently holds the title block and heading |
| `coverage-sugaku.bch` | 1 theorems and proofs; 2 figure and table | |
| `coverage-compact.bch` | 1 body, figure, table | |
| `coverage-conference.bch` | 1 ruby, kenten, footnote, figure, table | |
| `coverage-western.bch` | 1 English body, figure, table | |
| `coverage-journal-furniture.bch` | 1 title and bands; 2–3 running head `減衰振動` and receipt band | Readable body now spans three pages |
| `torture-page-boundary.bch` | 2 split table; 3 spanning figure, notes, closing marker | |
| `torture-vertical-boundary.bch` | 3 ruby, kenten, warichu; 7 table; 9 figure; 12–13 notes | Page 1 is the title block |
| `vertical-reference-repr.bch` | 2 body after a heading-only first page, if page 1 still shows only the heading | |

These page numbers are a proposal only. The gallery script and first-page policy stay unchanged.
