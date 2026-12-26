# Paper typesetting observations

Primary sources were read before secondary notes. Each item names the layer it belongs to.

## Current Bunchou, before this change

Layer: Bunchou.

- `examples/with-extras.txt` used one font, `NotoSerifJP-Regular`. `pdffonts` showed a single CID font.
- Inline `$a^2+b^2=c^2$` became `a2+b2=c2` with raised digits. `\frac` was not parsed.
- Display `数式 E = mc^2` was a linear string with a raised 2.
- Figures were PNG rasters.
- The parser read Japanese keys such as `用紙` and `表題`.

## IPSJ journal guide and `ipsj.cls`

Layer: society format, not the math engine.

- The journal manuscript needs Japanese and English titles, authors, affiliations, abstracts, and keywords.
- Figures and tables need a number and a caption in Japanese and English. The guide asks for 図1 and an English caption.
- Sample `jsample.pdf` from the 2025-02-06 kit is A4, two columns, with 概要 and Abstract on the first page.
- `ipsj.cls` prints `図` / `Fig.` and `表` / `Table`. Captions sit under figures and over tables.
- Final print dimensions and running heads are out of scope.

## Journal *Sugaku* notes

Layer: mathematics house style.

- Theorems, lemmas, and definitions take numbers. A proof ends with a square.
- Operators such as `sin`, `log`, and `lim` are upright.
- Displayed formulas are separated from the text. Inline formulas stay in the line.

## JPS journal submission rules, April 2024

Layer: physics house style.

- Body text is upright. Mathematical variables are italic.
- Operators, units, and the differential `d` are upright.
- The same italic and upright rule is used for IT, mathematics, and physics in Bunchou.

## LuaHBTeX, LuaTeX-ja, unicode-math

Layer: TeX math and Japanese, kept separate.

Environment: LuaHBTeX 1.24.0, TeX Live 2026.

A LuaLaTeX file with `luatexja`, `unicode-math`, `amsmath`, and `tikz-cd` produced italic math letters, upright `sin` and `kg`, display fractions, equation numbers, and a commutative diagram.

Measured boxes at 10 pt with Latin Modern Math:

- text `\frac{1}{t}`: height 8.588 pt, depth 3.52 pt, width 6.383 pt
- display `\frac{1}{t}`: height 13.430 pt, depth 6.97 pt, width 7.4 pt
- inline `x^{2}`: height 8.278 pt
- inline `\sqrt{x^{2}+y^{2}}`: height 9.594 pt, depth 2.806 pt
- display sum: height 14.657 pt, depth 10.888 pt
- `\fontdimen22` of the symbol font: 2.5 pt, matching AxisHeight 250 at 1000 units per em

## OpenType MATH, Latin Modern Math

Layer: math font.

- AxisHeight 250, FractionRuleThickness 40, DisplayOperatorMinHeight 1300
- ScriptPercentScaleDown 70, ScriptScriptPercentScaleDown 50
- Italic correction is present for 586 glyphs. Math italic `f` has correction 90.

## JLREQ and the existing Japanese acceptance list

Layer: Japanese line breaking.

- Ruby, emphasis dots, kinsoku, and national-convention titles stay in the Japanese layer.
- Listing lines do not take Japanese kinsoku or inter-character adjustment.
