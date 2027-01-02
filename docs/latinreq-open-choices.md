# LATINREQ open choices

These items stay unimplemented. Experiments did not settle them. Official product promise remains `platform_closure_ids` in `docs/house-style-execution-plan.json`.

Requirement source: W3C Working Draft WD-dpub-latinreq-20140930 in `~/Documents/latinreq-corpus`. Editor's Draft is a diff only. `latn-lreq` is an index.

## Should-strength prose

The Working Draft rarely uses RFC 2119 words. Section 4.1.1 lists hyphenation parameters as questions and typical values, including two-up and three-down. Those typical rows stay here. Appendix C states the same minima as classical rules, and those C rows are frozen. Heading hyphen suppression, shortest-word length, and consecutive hyphen limits stay open.

## Publisher defaults

Section 5.1 says publishers differ on widows. The engine default of two lines closes Appendix C `Never begin a page with the last line of a multi-line paragraph`. It does not choose a publisher profile for three-quarter last lines, running short, or facing-page repair. Section 5.4 asks facing pages to align, with exceptions. Section 5.5 says publishers sometimes forbid a recto hyphen. Appendix C also asks to avoid more than three consecutive hyphenated lines. Measured `english-paper-sample.bch` currently has two consecutive hyphen lines. No publisher profile was chosen.

## Inter-word glue defaults

Section 4.2 Justification and its Algorithms subsections are TK. Prototype measurement supported `inter-word-glue` `0.333` / `0.167` / `0.111` em from the composition catalog. Those numbers are an engine default, not a frozen LATINREQ algorithm row.

## Notation that does not exist

Drop caps, raised caps, sunken caps, space-break ornaments, character-aligned tables, flush-left-center tables, sidebars, marginalia, running-head `first`/`start`/`last` selection, and equation alignment on the equals sign have no manuscript notation. They stay author-facing gaps.

## LATINREQ rows in `platform_closure_ids`

The frozen compliance range is `docs/latinreq-scope.json`. Adding those rows to official `platform_closure_ids` is a separate product decision.

## `en-GB`

The frozen language is `en` with `hyph-en-us`. Section 4.1.2.1 says U.S. English hyphenates differently from U.K. English. A separate `en-GB` profile was not added.

## Copying the corpus into this repository

The corpus stays at `~/Documents/latinreq-corpus`. Bunchou reads it through lookup and inventory. It does not vendor the corpus.

## TK chapters

Conformance after the RFC 2119 sentence, Justification Algorithms, Paragraphs and indentation, Heads general considerations, bridge/side/run-in heads, Images 10.1–10.3, Lists, Cross-references, equation breaking and numbering, STEM, and Digital Issues are TK or empty. They stay open.
