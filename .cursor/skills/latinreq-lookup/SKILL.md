---
name: latinreq-lookup
description: Land English typesetting questions on W3C LATINREQ Working Draft WD-dpub-latinreq-20140930 item IDs, then read only the matching inventory item and figure. Use when checking western hyphenation, justification, widows, orphans, punctuation, or Bunchou LATINREQ fixtures.
---

# LATINREQ lookup

The requirement source is the external corpus at `~/Documents/latinreq-corpus`. Do not copy that corpus into this repository. Do not copy judgment procedures, figures, or provenance into rule text.

1. Land the question with `python3 ~/Documents/latinreq-corpus/scripts/lookup.py "<question>"`. Do this before implementing or measuring.
2. Read only the landed item, then the matching Working Draft figure if the item cites one.
3. Requirement wording comes from `source/latinreq-wd/index.html` and `source/latinreq-wd/images/`. If extracted text or the item body disagrees with the image, the image wins.
4. Treat the Editor's Draft as a diff. Do not mix it into the Working Draft text.
5. Treat `source/latn-lreq/` as an index, not as the requirement body.
6. Auxiliary documents (`uax14`, `css-text-3`, `css-break-3`, hyphenation patterns) apply only where LATINREQ does not write an algorithm or a break position.
7. Do not cut scope by searching for RFC 2119 marks. The Conformance chapter is TK. Body obligations are prose.
8. Implement or fixture Bunchou when closing a frozen row in `docs/latinreq-scope.json`. Leave TK, publisher differences, `should`-strength preference, and notation gaps in `docs/latinreq-open-choices.md`.
9. Verify with PDF paint oracles: `python3 tools/measure_latinreq.py` then `python3 tools/check_latinreq_oracles.py`. Do not use `pdftotext` for spacing or line breaks. Do not vendor the corpus. Public CI reads the frozen files only.

The frozen compliance range is `docs/latinreq-scope.json`. Matrix rows live in `docs/latinreq-traceability.json`. Official product promise stays `platform_closure_ids`. Characterization tests pin current engine output. Compliance checks use `tools/run_latinreq_compliance.sh`. Line selection stays `Breaker.solve`.
