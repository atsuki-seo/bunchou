# Paper typesetting observations

Primary sources were read before secondary notes. Each item names the layer it belongs to. Re-run the coordinate checks with `python3 tools/observe_paper.py`.

## Baseline of `output/paper-sample.pdf`

Layer names follow the defect, not the place where it became visible.

- Font. Content streams contained 27 CID 0 glyphs. Math italic Greek such as U+1D6FE was painted with Noto Serif JP. `\leq`, `\sum`, and `\int` were painted with Latin Modern Roman. Latin Modern Roman has no cmap entry for those scalars. Latin Modern Math does.
- Font. U+3000 in captions and theorem heads was treated as a non-Japanese space and painted with Latin Modern Roman or Italic. Those fonts have no ideographic space.
- Font. The proof square U+25A1 was painted with Latin Modern Roman. Noto Serif JP has the square.
- Math. `parseList` did not stop at `\end`. A `pmatrix` cell swallowed the following `cases` environment. The matrix parentheses then grew to 41.50 pt around a 22.89 pt letter span.
- Page assembly. The table caption was placed, then the table moved to the next column. Caption `表1` was at x=56.7, y=731.6. Cell `質量` was at x=307.6, y=321.0.
- Page assembly. The listing English caption was placed twice. `pdftotext -bbox` counted `Entry` twice.
- Page assembly. Algorithm words used bold advances for painting and roman advances for the next x. `for each` extracted as `foreachbreakpoint:`.
- Front matter. IPSJ `jsample.pdf` puts `概要` and `キーワード` on the same left edge, x=97.19. Bunchou put the abstract at x=72.69 and the keywords at x=76.69.

## IPSJ journal sample

Layer: society format.

- `jsample.pdf` from the 2025-02-06 kit is A4. Page 1 has 概要 and Abstract.
- Keywords share the abstract left edge. They are not indented past the abstract.
- Figure captions sit under figures. Table captions sit over tables.
- Final print dimensions, running heads, and page numbers stay out of scope.

## LuaLaTeX math reference

Layer: TeX math.

The file `/tmp/bunchou-obs/lualatex/math-obs.tex` was set with LuaHBTeX, LuaTeX-ja, unicode-math, amsmath, and tikz-cd. Greek letters, `\leq`, sums, integrals, radicals, parentheses, and diagram labels were present.

Measured earlier at 10 pt with Latin Modern Math:

- text `\frac{1}{t}`: height 8.588 pt, depth 3.52 pt, width 6.383 pt
- display `\frac{1}{t}`: height 13.430 pt, depth 6.97 pt, width 7.4 pt
- inline `\sqrt{x^{2}+y^{2}}`: height 9.594 pt, depth 2.806 pt

## Latin Modern cmaps

Layer: font.

- Latin Modern Roman has ASCII, `×`, and capital Greek such as U+0393. It lacks U+1D6FE, U+2264, U+2211, U+222B, U+2009, U+2003, U+3000, and U+25A1.
- Latin Modern Math has the math italic Greek, operators, relations, thin space, and em space.
- Noto Serif JP has U+3000 and U+25A1. It lacks math alphanumeric Greek.

## Japanese regression pages

Layer: Japanese line breaking.

- `examples/case-c.txt` still sets ruby `しめん` above the base line. Measured ruby y=220.4–226.1, base y=225.4–236.8.
- `examples/jp-conference-2col-sample.txt` still sets the national-convention title.
- After the font assignment fix, both pages have CID 0 count 0.

## Remeasurement after the repair

`python3 tools/observe_paper.py` reported 27 passes and 0 failures.

- CID 0 count: 0
- Keyword left edge minus abstract left edge: 0.00 pt
- Table caption and `質量` share x=307.6. Caption y=305.0, cell y=352.4
- Figure caption y=669.7, axis `t` bottom y=658.3
- Algorithm `for` to `each` gap: 3.31 pt
- Display radical height 26.09 pt, radicand span 25.65 pt
- Matrix parenthesis height 23.24 pt, letter span 22.89 pt
- Display fraction span 25.65 pt
