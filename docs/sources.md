# Primary sources

Sources that were read.

- The manuscript page for the 89th IPSJ National Convention (original HTML)
- `ipsjguide.pdf` (original; 1 page, PDF 1.3, MediaBox 595×842)
- `ipsjguide.doc` (original binary, Word 97)
- Knuth and Plass 1981, PDF and extracted text, including the simplified algorithm in the appendix
- *TeX: The Program* (`tex.pdf` extract): paragraph breaking and active nodes
- `plain.tex` (bundled with TeX Live)
- JLREQ NOTE-jlreq-20200811, corpus `~/Documents/jlreq-corpus`, Japanese typesetting requirement source
- JLREQ Editor’s Draft (https://w3c.github.io/jlreq/), treated as a diff against the NOTE
- JLREQ TR (https://www.w3.org/TR/jlreq/), Working Group Note
- JIS X 4051:2004, public standard-sheet images and overlay text on kikakurui.com; sections 4.12, 4.14, 9.4, and 11
- LuaTeX-ja `jfm-ujis.lua`, `ltj-kinsoku.tex`, and the `luatexja-ruby` document
- Unicode UAX #29, UAX #14, and UAX #50 (vertical orientation; `docs/writing-direction-spec.md`)
- The OpenType `chws` clause
- ISO 32000-1:2008 (Adobe’s public PDF32000_2008.pdf): MediaBox, font embedding, ToUnicode, encryption
- TPPDF `PDFCalculations.swift` and `PDFAttributedTextObject.swift`
- PDFAuthor `MultiColumnStringRegion.swift`
- Aozora Bunko notes and ruby notation
- IPSJ journal manuscript guide, 2025-03-17, and the 2025-02-06 `ipsj.cls` kit, used for abstract, keyword, caption, and equation-number requirements
- Mathematical Society of Japan, notes on preparing manuscripts for *Sugaku*
- Physical Society of Japan journal submission rules, April 2024, for italic quantities and upright operators and units
- LuaHBTeX 1.24.0 with LuaTeX-ja, unicode-math, amsmath, and tikz-cd
- OpenType MATH table of Latin Modern Math
- TeXbook Appendix G, used as the math-layout model rather than as a command list

Sources that could not be read, or could not be used in this environment.

- Microsoft Word itself. LibreOffice failed to start because `libboost_locale.so.1.92.0` was missing. Page setup was measured from the DOC SPRMs.
- Adobe Reader. It is not installed here.
- Core Text. Unavailable on Linux.
- Core Foundation hyphenation. Unavailable on Linux.
- The official JIS PDF. The reading used the public reproduction of the standard sheets.
- The Knuth paper scan does not include widths for all 601 items of the paragraph in Figure 1.

Differences between the JLREQ ED and NOTE.

- NOTE-jlreq-20200811 is the Japanese typesetting requirement source
- The ED records corrections, added links, and changes since the 2020-08-11 text
- ED differences stay a diff. They are not mixed into the NOTE text
- The change log includes calling Latin text Western, additional notes on ruby placement in the line-progression direction, and fixes to term-table drift
- Ruby, emphasis dots, headings, notes, and tables were read as the same framework
