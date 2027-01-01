# JLREQ traceability

Requirement source: W3C NOTE-jlreq-20200811 in `~/Documents/jlreq-corpus`.
Machine-readable rows: [jlreq-traceability.json](jlreq-traceability.json) (`landed_ids` plus adopted and corpus-id rows).

Official product promise stays `platform_closure_ids` in [house-style-execution-plan.json](house-style-execution-plan.json). JLREQ rows greened here are not added to `platform_closure_ids` unless product chooses otherwise. See [jlreq-open-choices.md](jlreq-open-choices.md).

## Procedure

1. Land with `python3 ~/Documents/jlreq-corpus/scripts/lookup.py`.
2. Read only the landed inventory row or Japanese figure or table image.
3. Implement or fixture in Bunchou when closing `must-not` or `principle` items the engine already supports.
4. Verify PDF paint oracles (not `pdftotext`).

```bash
swift build -c release
python3 tools/measure_jlreq.py --skip-build --out .audit/jlreq-after-ch3
python3 tools/check_jlreq_oracles.py .audit/jlreq-after-ch3/measure.json
swift test
```

## Closed in this matrix (must-not / principle)

Integer kihon measure (`layout-p0228`, `requirement-p0528`), line and solid positions (`layout-p0290`, `layout-p0300`, `requirement-p0106`), Table 1 spacing cells (`requirement-p0416`–`p0450` via `spacing-pairs.bch`), line-head kinsoku (`kinsoku-*.bch`), wrap opening-bracket tentsuki (`requirement-p0456`), divide-mark fullwidth (`requirement-p0462`), hyphen widths and principle aki (`requirement-p0472` via `hyphen-aki.bch`), line-end leftover (`requirement-p0478`), unbreakable digits, Latin words, warichu, mono ruby, and group ruby, proportional Latin, ruby size and placement, ruby hang that does not enter punctuation aki (`requirement-p0680`), paragraph indent and flush-after-heading, center and end alignment, justified last-line solid setting (`requirement-p0842`), vertical kanji-numeral comma and middle-dot exceptions, running head and folio on `furniture.bch`. Design-order layout items `layout-p0108`, `layout-p0110`, `layout-p0112` stay `recorded`. `layout-p0302` stays `recorded` because body lines use one kihon size. `requirement-p0556` stays `recorded` because mixed text uses proportional Latin. `requirement-p0464` stays `recorded` because sentence-end `？`/`！` still keep solid after, while figure 73 asks for fullwidth aki.

## Open / recorded

`desirable` / `may` items point at [jlreq-open-choices.md](jlreq-open-choices.md). Remaining landed chapter 2/3 rows without a PDF paint oracle stay `recorded`. Character class rows reference corpus `inventory.json` without vendoring it.

Table cell padding rows `note-n266`, `note-n267`, `requirement-p1418`, `requirement-p1428`, and `fig-fig3_4_6` stay `recorded`. `note-n267` is `とするとよい`, so it is not closed as must-not or principle. These rows are not `platform_closure_ids`.
