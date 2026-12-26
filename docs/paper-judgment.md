# Paper typesetting decisions

Goal: a manuscript in the agreed notation produces a PDF that can be read as a paper.

## Prototypes

These forks were compared on LuaLaTeX output and on the two-column measure.

- Display math position. Centered display with the number at the right of the column matches the journal sample. Left-aligned display was rejected.
- Tall inline math. Keep the formula in the line and raise the line skip. Forcing every tall formula into display was rejected.
- Diagrams. Direct layout keeps labels selectable. Pasting a raster was rejected. Pasting a PDF form remains possible for figures, not for diagrams.
- Listing highlight. Default-on colour stayed readable at 8.9 pt in a two-column line. Highlight stays on unless `highlight: false`.

## Adopted layout

- Japanese body: Noto Serif JP. Headings: Noto Sans JP. Latin: Latin Modern Roman, italic, and bold. Math: Latin Modern Math. Listing: Latin Modern Mono.
- No fake italic.
- Inline math is one unbreakable box in text style. Display math uses display style. Fraction numerators and radical contents use a smaller or cramped style.
- Journal front matter is used when `abstract` or `keywords` is present. National-convention titles still appear when those journal fields are absent.
- PDF figures are Form XObjects. PNG and JPEG stay raster images.
- Equation, figure, table, and theorem numbers are assigned by the engine. The manuscript uses labels such as `[@eq:gamma]`.

## Measurements

- LuaLaTeX boxes: see `docs/paper-observation.md`.
- Latin Modern Math AxisHeight at 10.5 pt is 2.625 pt. FractionRuleThickness is 0.42 pt.
- `output/paper-sample.pdf` embeds seven Bunchou fonts. OpenType streams are 4.6 kB to 33 kB, against 6.2 MB for full Noto Serif JP and 734 kB for full Latin Modern Math.
- The decay figure is a Form XObject. `pdffonts` also lists the figure's Type 1C fonts, embedded.
- `pdftotext` reads 概要, Abstract, 図1, Fig. 1, 式(1), `1.0 kg`, listing text, and algorithm keywords.

## Out of scope

- Loading `.cls` files or running existing `.tex` files
- Full TikZ
- Exact final print dimensions of a society
- Vertical setting, warichu, running heads, page numbers

## Remaining

- `pdffonts` reports `sub no` for the CID OpenType fonts even though the embedded streams are subsets.
- A full Appendix G mlist-to-hlist pass is not implemented. Glue, scripts, fractions, radicals, and large operators follow the MATH constants, with a shorter path than TeX.
- Diagram arrow labels sit close to the objects in a narrow column.
- Overfull lines in two columns are possible when a display formula is wider than the column. The sample display formulas fit.
- Bunchou display-fraction height was not dumped as a TeX box. The layout uses the MATH shifts measured above.
