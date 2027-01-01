---
name: jlreq-lookup
description: Land Japanese typesetting questions on W3C JLREQ NOTE-jlreq-20200811 item IDs, then read only the matching inventory and Japanese figure or table images. Use when checking character classes, spacing, kinsoku, ruby, kihon-hanmen, or Bunchou JLREQ fixtures.
---

# JLREQ lookup

The requirement source is the external corpus at `~/Documents/jlreq-corpus`. Do not copy that corpus into this repository. Do not copy judgment procedures, figures, or provenance into rule text.

1. Land the question with `python3 ~/Documents/jlreq-corpus/scripts/lookup.py "<question>"`. Do this before implementing or measuring.
2. Read only the landed item, then the matching inventory or image.
3. Character membership comes from `inventory/inventory.json` `character_classes`.
4. Spacing, breaks, reduction, and expansion come from `inventory/tables/table1.visual.json` through `table6.visual.json` and the Japanese page images those tables cite.
5. Figure placement comes from `source/images_ja/*.png`. If extracted text or the item body disagrees with the image, the image wins.
6. Official language is English. If a judgment splits, use the English edition.
7. Treat the editor draft as a diff. Do not mix it into the NOTE text.
8. Keep JIS X 4051 and JIS Z 8125 as references only.
9. Implement or fixture Bunchou when closing a landed `してはならない` or `原則として` row the engine already supports. Leave `望ましい` and `してもよい` in `docs/jlreq-open-choices.md`.
10. Verify with PDF paint oracles: `python3 tools/measure_jlreq.py` then `python3 tools/check_jlreq_oracles.py`. Do not use `pdftotext` for spacing or ruby. Do not vendor the corpus. Public CI uses the frozen matrix and `tools/jlreq_measure_data.json`.

The frozen compliance range is `docs/jlreq-scope.json`. Matrix rows live in `docs/jlreq-traceability.json`. Official product promise stays `platform_closure_ids`. Characterization tests pin current engine output. Compliance checks use `tools/run_jlreq_compliance.sh`.
