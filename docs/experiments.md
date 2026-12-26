# Choices and observations before implementation

The recommended options were adopted. Divergent results are recorded.

## 1. Decision unit

- Swift `Character` treats `"\r\n"` as one character, so it cannot split paragraphs
- Unicode scalars split `"\r\n"` into two, and also split combining marks, variation selectors, and ZWJ
- The affiliation mark `†` is one unit in every scheme
- Ruby base text is stored as a scalar sequence after parsing
- Adopted: paragraph splitting and kinsoku use scalars. Combining sequences get separate boxes, but a break penalty keeps them together

## 2. Character classes and spacing

- The source of truth is the class-pair table in the JLREQ appendix
- `jfm-ujis.lua` and the current `JisCore` collapse the classes to nine
- Example differences: JLREQ separates periods and commas, and gives small kana, prolonged sound marks, and iteration marks their own classes. JisCore puts commas with closing brackets and treats small kana as ordinary Japanese letters
- Adopted: keep the JLREQ classes, give punctuation a half-width box, and hold the remaining space as glue

## 3. Line-break search

- The paper’s method, TeX active nodes and fitness, and the JisCore search can share the same demerit formula
- The paper scan does not include widths for all 601 items of Figure 1. The total demerit 7063 of Figure 3 could not be reproduced
- A short sequence using the values stated in the paper (indent 18, I=6, n=10, interword 6+3−2, o=9) was run
- Ruby bases, the position before a note mark, and lines with emphasis dots enter the same search as unbreakable penalties
- Adopted: TeX-style active nodes and fitness

## 4. Measurement

- Core Text cannot be used in this environment
- Default advances in Noto Serif JP are 10.5 pt at 10.5 pt for kana, kanji, and punctuation (full width)
- Latin `A` is 7.539 pt
- At the ruby size 5.25 pt, kana are still 5.25 pt
- Default advances without `chws` are used, and JLREQ spacing is applied by the engine. As OpenType specifies, a processor that implements JLREQ does not use `chws`

## 5. Latin breaking

- Core Foundation cannot be used in this environment
- Recommended: Liang’s method with TeX patterns. Draft C has few long Latin paragraphs
- Current implementation: do not break inside a Latin word except at spaces and hyphens

## 6. Line adjustment

- Stage 4 of JLREQ §3.8 opens space between Japanese letters up to a quarter em
- Ruby inter-character spacing is not used for adjustment. The maximum gap if it were used is a measurement target, but it is not adopted
- Adopted: the order in §3.8. Ruby spacing is not used

## 7. Columns and pages

- A heading is not left alone at the end of a column; if the following line does not fit, the heading moves to the next column
- Footnotes and the English footnote take lines at the bottom of the page
- A table is not split; if it does not fit in the remaining column, it moves to the next column
- The title block lowers the start of the columns on the first page. Body text in the output PDF starts at 71.37 mm (sample 71.21 mm)

## 8. PDF

- TPPDF and PDFAuthor depend on Core Text / AppKit, and on this Linux system layout and drawing are not separated
- Adopted: write PDF directly. Layout passes only placed coordinates. The files are PDF 1.7
- Full Noto Serif JP is 6.2 MB. The Draft C subset was 51,570 bytes at the time of that measurement
- MS P Gothic is not available in this environment

## 9. IPSJ sample

- A PDF set with the same title block: left body 20.00 mm, right column 108.50 mm, English footnote 23.90 mm, body start 71.37 mm
- Differences from the sample: title top 30.68 mm versus 31.62 mm, body start 71.37 mm versus 71.21 mm
- The font is Noto Serif JP, not the sample’s MS P Gothic. Position differences and font differences are recorded separately
- The English footnote indent matches the sample at 23.90 mm
