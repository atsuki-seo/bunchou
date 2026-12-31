# JLREQ after implementation

Requirement source: W3C NOTE-jlreq-20200811.
Oracle: `tools/measure_jlreq.py` PDF paint positions.
Artifacts: `.audit/jlreq-after/measure.json`.

## Closed gaps

| ID | Before | After |
| --- | --- | --- |
| Table 1 cl-01 × line-end | first body line ended with `「` | first line ends with `漢`, next line starts with `「` |
| fig2_5_1 paragraph indent | both lines started at x 70.87 | first line x 81.37, later lines 70.87 |
| fig2_3_25 jukugo hang | reading of 3 or more kana fell back to group ruby | each base keeps its own reading and a three-kana reading hangs |
| Appendix A U+0028 | classified western; `字(` paint gap 1.2495 em | classified cl-01; paint gap 1.0 em |
| Appendix A classes | 18-class enum | cl-01 through cl-30 plus space |
| Table 1 cells | simplified punctuation rules | generated Appendix B, C, D, and E cells |
| Latin line breaks | a Japanese profile treated U+0020 as cl-26 and never broke after the space | a long Latin line wraps at spaces |
| Western-run ASCII punctuation | U+002C and U+002E became cl-07 and cl-06, so `Knuth,` used a half-em Japanese comma | comma and period in a Latin run stay cl-27 and sit on the preceding letter |

## Still observed, not a product fork

| ID | Observation |
| --- | --- |
| Note 17 | `「` paint origin is 0.5 em left of the unindented body origin. Preferred spacing is zero. |
| Note 2 | First line of `line-end-close` ends with `」`. |
| U+0028 versus jlreq.cls | Bunchou paint gap is 1.0 em. jlreq.cls with Noto Serif JP stays 1.25 em. Appendix A is the requirement source. |
| Hanging punctuation | Default remains wrap. See [jlreq-open-choices.md](jlreq-open-choices.md). |
| Table 6 expansion | `justify-adjust` still fills the measure. Table 6 supplies stretch on solid ideograph pairs. |

Preference items stay unimplemented.
