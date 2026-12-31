---
name: jlreq-lookup
description: Land Japanese typesetting questions on W3C JLREQ NOTE-jlreq-20200811 item IDs, then read only the matching inventory and Japanese figure or table images. Use when checking character classes, spacing, kinsoku, ruby, kihon-hanmen, or Bunchou JLREQ fixtures.
---

# JLREQ lookup

The requirement source is the external corpus at `~/Documents/jlreq-corpus`. Do not copy that corpus into this repository. Do not copy judgment procedures, figures, or provenance into rule text.

1. Land the question with `python3 ~/Documents/jlreq-corpus/scripts/lookup.py "<question>"`.
2. Read only the landed item, then the matching inventory or image.
3. Character membership comes from `inventory/inventory.json` `character_classes`.
4. Spacing, breaks, reduction, and expansion come from `inventory/tables/table1.visual.json` through `table6.visual.json` and the Japanese page images those tables cite.
5. Figure placement comes from `source/images_ja/*.png`. If extracted text or the item body disagrees with the image, the image wins.
6. Official language is English. If a judgment splits, use the English edition.
7. Treat the editor draft as a diff. Do not mix it into the NOTE text.
8. Keep JIS X 4051 and JIS Z 8125 as references only.

Measure Bunchou with `python3 tools/measure_jlreq.py`. Check adopted rows with `python3 tools/check_jlreq_oracles.py`.
