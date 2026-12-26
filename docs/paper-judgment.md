# Paper typesetting decisions

Goal: a manuscript in the agreed notation produces a PDF that can be read as a paper.

## Prototypes

These forks were measured on the paper sample and on `jsample.pdf`.

- Keyword left edge. Aligning keywords with the abstract gave dx=0.00 pt, matching `jsample.pdf` x=97.19 for both lines. The old 4 pt indent was rejected.
- Table caption. Keeping the caption with the table put `表1` and `質量` in the same column, caption above the cells. Leaving the caption behind when the table moved was rejected. A caption under the table was not used. The journal sample puts table captions above tables.
- Diagram placement. Direct layout kept `𝐴`, `𝐵`, `𝐶`, `𝐷`, `𝑓`, and `𝑔` selectable. Including the LuaLaTeX page as a figure produced a Form XObject with ExtGState errors and a nearly blank Ghostscript page. The figure paste was rejected.

## Adopted repairs

- Math italic Greek is italic and uses Latin Modern Math. Non-ASCII math symbols use Latin Modern Math. ASCII math stays in Latin Modern Roman.
- U+3000 and U+25A1 use the Japanese font.
- `parseList` stops at `\end`, so a matrix cell cannot swallow the next environment.
- A table caption and its rows move to the next column together. The caption stays above the table.
- The listing English caption is placed once, with the Japanese caption.
- Algorithm x advances use the same font role that paints the word.
- Keywords use the same left inset as the abstract.

## Out of scope

- Exact final print dimensions of a society
- Running heads and page numbers
- Loading `.cls` files or running existing `.tex` files
- Full TikZ

## Remaining

- `pdffonts` still reports `sub no` for the CID OpenType fonts even though the embedded streams are subsets.
- A full Appendix G mlist-to-hlist pass is not implemented.
- Diagram arrows are thinner than the LuaLaTeX tikz-cd sample. Labels `𝛼` and `𝛽` now extract, and they sit close to the objects in a narrow column.
- Overfull lines remain possible when a display formula is wider than the column.
- Society running heads and the final trim size were not decided by measurement, so they were not implemented.
