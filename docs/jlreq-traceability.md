# JLREQ traceability

Requirement source: W3C NOTE-jlreq-20200811 in `~/Documents/jlreq-corpus`.
Machine-readable rows: [jlreq-traceability.json](jlreq-traceability.json).

Official product promise stays `platform_closure_ids` in [house-style-execution-plan.json](house-style-execution-plan.json). The rows below are JLREQ measurements greened in this work. Adding them to `platform_closure_ids` is a separate choice. See [jlreq-open-choices.md](jlreq-open-choices.md).

Oracle commands:

```bash
python3 tools/measure_jlreq.py --skip-build --out .audit/jlreq-after
python3 tools/check_jlreq_oracles.py .audit/jlreq-after/measure.json
```

The oracle reads PDF content-stream paint positions. It does not use `pdftotext` for spacing or ruby. Pixel equality is not used. `jlreq.cls` with Noto Serif JP is a partial oracle for spacing, kinsoku, and indent.

| ID | Manuscript | Oracle |
| --- | --- | --- |
| Appendix A U+0028 | `fixtures/jlreq/paren-ascii.bch` | paint gap `字(` is 1.0 em |
| U+FF08 | `fixtures/jlreq/paren-fullwidth.bch` | paint gap `字（` is 1.0 em |
| Table 1 representative cells | `fixtures/jlreq/spacing-pairs.bch` | paint gaps for `字「`, `」「`, `「「`, `。漢`, `、漢`, `・漢` |
| Table 1 line-head cl-06 and cl-07 | `kinsoku-period.bch`, `kinsoku-comma.bch` | continuation lines do not start with `。` or `、` |
| Note 17 | `fixtures/jlreq/line-head-open.bch` | `「` paint origin is 0.5 em left of the unindented body origin |
| Table 1 cl-01 × line-end | `fixtures/jlreq/line-end-open.bch` | `「` does not end a line |
| fig2_5_1 | `fixtures/jlreq/kihon-hanmen.bch` | first line indents 1 em |
| fig2_3_25 | `fixtures/jlreq/ruby-jukugo-short.bch` | jukugo ruby hangs a three-kana reading |
| Mono, group, kenten, warichu, tate-chu-yoko | matching `fixtures/jlreq/*.bch` | PDF geometry |
| Headings, notes, running head, folio | `heading-note.bch`, `furniture.bch` | PDF geometry |
| Latin space break | `examples/paper-sample.bch` | a long Latin line stays inside the column |
| Western-run ASCII comma and period | `examples/paper-sample.bch` | `Knuth,` keeps a proportional Latin comma on `h` |

Unit tests `appendixAClassifiesJapaneseParenthesesAndKana` and `representativeTable1PairWidths` cover Appendix A membership and representative pair widths. `latinRunCommaStaysNextToThePrecedingLetter` and `longLatinLineBreaksAtSpaces` cover the Latin-run restore.
