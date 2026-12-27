# Page band placement judgment

Bands use kihon-, media-, or trim-relative anchors (`marginTop`, `pageTop`, `trimTop`, …). The basic text frame (`KihonFrame`) comes only from class margins and column geometry; `band-<slot>:` literals and class `source` slots are painted in the margin bands at `flushPage` and do not reserve space inside kihon.

## Kihon invariant

Regression: `bandLiteralsDoNotShiftFirstBodyHeadingY` compares the layout Y of the first body heading glyph (`# 印`) on `article-2col-tight` with and without `band-top-center` / `band-bottom-left` literals; the delta must be below 0.01 pt.

Historical PDF measure (legacy `header:` / `footer:` era, `pdftotext -bbox`, first body token `方法`): `yMin` 215.8896 pt with and without band text — bands did not reserve kihon space.

## Trim and page-box anchors

`PageBoxSet` (media / trim / bleed, pt) is derived from the class (`pageWidthPt` / `pageHeightPt`, `contract.submissionTrim` / `contract.finalTrim`) and manuscript `trim:`.

| `trim:` | Page-box anchor basis for `pageTop` / `pageBottom` / `pageLeft` / `pageRight` |
| --- | --- |
| `submission` | Class **media** edges |
| `final` | Active **trim** edges (same as layout paper after `StyleResolution`) |

Explicit `trimTop`, `trimBottom`, `trimLeft`, `trimRight` references always use the trim box. Kihon-relative `marginTop` / `marginBottom` are unchanged by `trim:` (regression `marginTopBandsIgnoreTrimPaperSwitch`).

## Adopted design choices (experiments)

| Question | Choice | Reason |
| --- | --- | --- |
| Running mark text | Last resolved `#` (level 1) heading label from `headingRules.format` | Matches TeX `\leftmark` shipout: mark updates on `#`, appears in bands from the **next** flushed page |
| Bleed default | `3` mm beyond trim on each side | Common print default; `PageBoxSet.bleedMM`; PDF `BleedBox` equals expanded `MediaBox` |
| Submission vs final anchors | Media for submission, trim for `trim: final` only | Submission manuscripts stay on submission trim; final journal trim uses trim edges without redefining slot names |

Legacy top-level `runningHead` / `runningHeadSource` JSON stays forbidden; running text uses `slots.<name>.source: runningMark` only.