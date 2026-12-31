# JLREQ pre-implementation gaps

Requirement source: W3C NOTE-jlreq-20200811, corpus `~/Documents/jlreq-corpus`.
Oracle: PDF content-stream paint positions from `tools/measure_jlreq.py`. Pixel equality is not used.
Baseline artifacts: `.audit/jlreq-baseline/measure.json`.

Paint gap is the distance between consecutive glyph origins, in em of the first glyph. Half-width punctuation can hide aki because opening brackets paint with a negative offset.

## Corpus checks

`source/manifest.json` and the corpus checks passed before measurement. Edition NOTE-jlreq-20200811. NOTE HTML sha256 `cfb1def5bf1594d59080a26d8d03c2670bb3116490ab57ef6e131b166a7c832f`.

## Measured matches

| ID | Manuscript | Bunchou | jlreq.cls | Status |
| --- | --- | --- | --- | --- |
| cl-19 × cl-19 solid | spacing-pairs | 1.0 em | 1.0 em | match |
| cell-t1-cl-19-cl-01 | spacing-pairs `字「` | 1.0 em | 1.0 em | match |
| cell-t1-cl-02-cl-19 | spacing-pairs `」漢` | 1.0 em | 1.0 em | match |
| cell-t1-cl-02-cl-01 | spacing-pairs `」「` | 0.5 em | 0.5 em | match |
| cell-t1-cl-01-cl-01 | spacing-pairs `「「` | 0.5 em | 0.5 em | match |
| cell-t1-cl-06-cl-19 | spacing-pairs `。漢` | 1.0 em | 1.0 em | match |
| cell-t1-cl-07-cl-19 | spacing-pairs `、漢` | 1.0 em | 1.0 em | match |
| cell-t1-cl-05-cl-19 | spacing-pairs `・漢` | 1.0 em | 1.0 em | match |
| cell-t1-cl-19-cl-27 | spacing-pairs `字L` | 1.2505 em | 1.25 em | match |
| table 1 line-head × cl-06 | kinsoku-period | line 2 starts `漢` | same wrap | match |
| table 1 line-head × cl-07 | kinsoku-comma | line 2 starts `漢` | same wrap | match |
| mono ruby | ruby-mono | `かん` over `漢`, dy 9.66 pt | ruby stripped in the TeX lane | observed |
| group ruby | ruby-group | `かんじ` over `漢字` | ruby stripped | observed |
| kenten | kenten | two marks over `圏点` | n/a | observed |
| warichu | warichu | two rows of five half-size glyphs | warichu stripped | observed |
| tate-chu-yoko | tatechuyoko | digits `487` at 8.92 pt in vertical body | skipped | observed |
| running head and folio | furniture | band `測定誌 Vol.1 No.1`, folio `i` | skipped | observed |
| heading and note | heading-note | numbered heading, raised mark, footnote at y 78.87 | skipped | observed |

## Measured gaps

| ID | Manuscript | Expected | Bunchou now | jlreq.cls | Status |
| --- | --- | --- | --- | --- | --- |
| table 1 cl-01 × line-end | line-end-open | `「` must not end a line | first body line ends with `「` | first line ends `漢`, next starts `「` | gap |
| fig2_5_1 paragraph indent | kihon-hanmen | first line starts 1 em after later lines | both lines start at x 70.87; first line holds 42 glyphs | first line x 83.192, later lines 72.731 | gap |
| fig2_3_25 / fig2_3_26 jukugo hang | ruby-jukugo-short, ruby-jukugo-long | keep jukugo attachment and hang a 3-kana reading | any reading of 3 or more kana falls back to group ruby | ruby stripped | gap |
| Appendix A U+0028 | paren-ascii | cl-01 in Japanese text | classified western; `字(` paint gap 1.2495 em | 1.25 em | gap against Appendix A |
| Appendix A classes missing from `CharClass` | classify | cl-14, cl-17, cl-18, cl-20 to cl-26, cl-28 to cl-30 exist as classes | collapsed 18-class enum | n/a | gap |
| table 1 cells beyond the current if-chain | Spacing.glue | cells such as cl-04, cl-12, cl-13, cl-24, cl-25 | simplified punctuation rules | n/a | gap |

## Observed, not yet a gap verdict

| ID | Observation |
| --- | --- |
| table 1 line-head × cl-01 note 17 | Line 2 starts with `「`. Paint origin is 0.5 em left of the body origin. Preferred spacing is zero. |
| table 1 cl-02 × line-end note 2 | First line ends with `」` on Bunchou and jlreq. Preferred line-end spacing is a half em. |
| U+FF08 | Not an Appendix A UCS. Bunchou and jlreq both set `字（` at 1.0 em, the same as `「`. |
| hanging punctuation fig2_54 | Bunchou wraps the comma. jlreq with `hanging_punctuation` ends the first line with `、`. NOTE presents hanging as optional. |
| justify-adjust | First line paint gaps stay between 1.0 and 1.006 em. Table 6 expansion is barely used on this short paragraph. |
| kihon line gap | Body baselines differ by 16.5 pt at 10.5 pt type. |

## jlreq.cls as a pseudo-oracle

Noto Serif JP plus `jlreq.cls` matches Bunchou on the measured Japanese punctuation paint gaps and on period and comma kinsoku. It disagrees with Bunchou on line-end opening brackets and paragraph indent, and those jlreq results match NOTE. The TeX lane in `measure_jlreq.py` currently strips ruby, kenten, and warichu, so it is not an oracle for those figures. Use jlreq for plain Japanese spacing, kinsoku, and indent. Do not use it for ruby geometry until the TeX lane emits ruby.

## Out of this implementation

Preference items stay unimplemented. See `docs/jlreq-open-choices.md`.
