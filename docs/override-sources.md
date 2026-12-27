# Author-override sources

Primary sources were read on 2026-12-27 from `/tmp/bunchou-primary`. `docs/kihon-hanmen-*.md` was opened only after this pass.

Units:

- Character size is the Japanese em square, the PDF `Tf` size. Ink height is the `pdftotext -bbox` height of a body line.
- Leading is the baseline-to-baseline distance.
- Line gap is leading minus character size.
- Line take is the number of body lines reserved for a heading or a display formula.
- PDF pt = TeX pt × 72/72.27. pTeX `H` and `h` are 0.25 mm, 0.708661 PDF pt.

## IPSJ Journal

`ipsj.cls` v4.1, kit `ipsj_v4-1.zip`, `jsample.pdf` 10 A4 pages, 2025-02-05, dvipdfmx.

- `\JQ=0.7392507pt` and `\Q=0.71144pt` are different dimensions. `\h=0.25mm`.
- Japanese `\normalsize` is `{13\JQ}{21H}`. The comment `13Q x 21H` does not match the code.
- `13\JQ` is 9.610 TeX pt and 9.574 PDF pt. `13\Q` is 9.214 PDF pt. `jsample.pdf` Tf counts include both 9.574 and 9.213.
- Japanese `\small` is `{12\JQ}{20H}`: 8.838 PDF pt on 14.173 PDF pt.
- Japanese `\footnotesize` is `{11\JQ}{18H}`: 8.101 PDF pt on 12.756 PDF pt.
- `\section` uses `\fontsize{16\JQ}{21\h}`: 11.784 PDF pt on 14.882 PDF pt. `jsample.pdf` also contains Tf 11.339, which is `16\Q`.
- Abstract uses `\fontsize{12\JQ}{18\h}`: 8.838 PDF pt on 12.756 PDF pt. `jsample.pdf` page 1 abstract ink is 8.50 pt. Consecutive abstract baselines differ by 12.756 pt.
- Captions use `\footnotesize`. `jsample.pdf` Japanese caption ink is 7.80 pt. Caption Tf 8.101 appears 48 times.
- References use `\small\baselineskip15\h`: 8.838 PDF pt on 10.630 PDF pt. `jsample.pdf` page 7 list ink is 8.50 pt for Japanese and 7.85 pt for Latin. `[1]` to `[2]` is 21.9 pt because the first entry wraps.
- `\topskip=1\Cht`. Japanese journal `\columnsep` is 8 mm.
- `jsample.pdf` page 2 body leading is 14.882 pt. Full kana lines hold 26 glyphs. Body ink is 9.21 pt.
- Published IPSJ Journal Vol.65 No.12, `IPSJ-JNL6512014.pdf`, uses the same 9.574 pt and 14.882 pt body.
- Word-processor copy in the manuscript guide is 24 characters × 26 lines. That count is not the LaTeX sample.

## Sugaku

`sugaku.cls` 2026/12/02 v1.0t and `sample.pdf`, 2 A4 pages, 2021-09-03.

- `\Jpt=1.03927pt`. `\normalsize` is `{9\Jpt}{23H}` with `\lineskiplimit4H` and `\lineskip=\lineskiplimit`.
- `9\Jpt` is 9.353 TeX pt and 9.318 PDF pt. `23H` is 16.299 PDF pt. `4H` is 2.835 PDF pt.
- `\small` is `{8\Jpt}{15H}`. Caption font is `\small`.
- Class paper is B5, 182 mm × 257 mm. `\textwidth` is `45\Cwd`. `\textheight` is 38 lines.
- `sample.pdf` box lines have leading 16.300 pt. A full box line holds 44 `□` glyphs plus a line number. Sample Tf sizes include 9.691, 8.966, and 8.614. The class size 9.318 does not appear in that Tf list.
- Published *Sugaku* 76(4), after Ghostscript rewrite, has Tf 9.691 as the most common size, leading about 16.30 pt, and full lines of 44 to 45 glyphs. Page size after rewrite is 595 × 842.
- The notes `sugaku-kitei.pdf` tell non-TeX copy to use 44 characters × 38 lines. TeX copy uses the class file.

## JPS journal

April 2024 `toukou-kitei.pdf`, section 2.1: A4 horizontal copy. Two-column printed pages are about 26 characters × 49 lines × 2 columns. Three-column pages are about 17 × 51 × 3. That is a printed-page guide.

Published *Butsuri* 79(12) page 2: Tf 9.0 pt is the body size after 7.0 pt. Leading 14.80 pt. Longest measured kana line on that page is 27 glyphs. Page 3 left column leading is 14.80 pt.

## National Convention

89th convention manuscript HTML: A4, two columns, two pages, margins 30/25/20/20 mm, column gap 7 mm. The live page does not give a character-by-line count or a leading.

`ipsjguide.pdf` is 1 page, 595×842 pt, 2002-10-09, 42,889 bytes. Body Tf 10.5 pt. Title Tf 16.02 pt. Author marks 7.02 pt. English foot lines 9.0 pt. Body ink 10.12 pt.

## Current Bunchou

Read after the society sources: `Parser.swift`, `Typesetter.swift`, `StyleRegistry`, `examples/`, `README.md`.

- `style:` is optional. An empty style requires an explicit `style:` when the title block has an abstract or keywords, otherwise `jp-conference-2col`.
- `StyleRegistry.bundle(named: "jp-journal-2col")` sets body 9.574 pt on 14.882 pt, caption 8.101 pt, abstract 8.838 pt on 12.756 pt, references 8.838 pt.
- `StyleRegistry.bundle(named: "jp-physics-article")` sets body 9.0 pt on 14.80 pt.
- Other styles, including `jp-math-article` and `jp-conference-2col`, use 10.5 pt on 16.5 pt.
- Headings use `1.15 ×` body size. Journal heading Tf on the current fill PDF is 11.01 pt.
- There is no manuscript key for character size or leading. `LayoutOptions` still has `fontSize` 10.5 and `lineHeight` 16.5, and the typesetter ignores those two fields in favor of `StyleRegistry`.
- Two-column line take and the baseline grid use the body leading.
- Unknown preamble keys are ignored. `margin-top` with a missing or non-numeric value becomes 0.

## Comparison with earlier notes

`docs/kihon-hanmen-sources.md` matches this pass on `13\JQ` versus `13\Q`, journal 9.574/14.882, JPS 9.0/14.80, taikai 10.5, and the non-TeX counts. This pass adds hierarchy sizes, `jsample.pdf` Tf 11.784 for `16\JQ`, Sugaku `\lineskiplimit4H`, and the measured sample Tf list that does not contain 9.318.

## Out of scope

- Loading `.cls` files.
- Running an existing `.tex` file as Bunchou input.
- Exact final print dimensions, including published *Sugaku* B5 trim.
