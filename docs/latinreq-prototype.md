# LATINREQ prototype comparison

Same manuscripts, PDF paint positions. Throwaway switches: `BUNCHOU_INTERWORD_GLUE`, `BUNCHOU_WIDOWS`, `BUNCHOU_ORPHANS`, `BUNCHOU_HYPHENATION`.

## Inter-word space

Keep fixed boxes: space stdev about 0.004 pt, median shortfall 16–18 pt.

Use `inter-word-glue` `0.333` / `0.167` / `0.111` em: space stdev 1.09 pt on `english-paper-sample.bch`, some lines fill within 3 pt of the column edge.

Recommendation: glue. Working Draft 4.1 asks hyphenation to avoid massive word-spacing or margin variation. Fixed boxes left the margin ragged. Algorithms in 4.2 are TK, so the glue numbers come from the composition catalog, not from LATINREQ.

Glue without painting the space glyph dropped spaces from the PDF. The shipped path paints the space and advances by the stretched glue.

## Widow and orphan

Keep the engine at 1: `fixtures/latinreq/orphan-probe.bch` left one line of a three-line paragraph at the bottom of column 1 and the rest on the next page.

CSS Fragmentation initial `2`: the three-line paragraph moved intact to the next page.

Recommendation: widow 2 and orphan 2 on `western` and `mixed`. Appendix C says never begin a page with the last line of a multi-line paragraph. Section 5.1 still records publisher differences; those stay open.

## Hyphenation

Keep `hyph-en-us` with `leftMin` 2 and `rightMin` 3: Working Draft 4.1.1 and Appendix C name those minima as typical. Turning hyphenation off raised median shortfall and removed hyphen line-ends.

Recommendation: keep the current patterns and minima. Discretionary hyphen penalties now carry the hyphen width so a filled line does not overflow by that glyph.
