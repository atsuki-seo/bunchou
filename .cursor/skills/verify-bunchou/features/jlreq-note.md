# JLREQ NOTE measurement

Land NOTE-jlreq-20200811 items with `lookup.py`, read only the matching inventory or Japanese figures, then typeset `fixtures/jlreq/` and judge PDF paint geometry against the frozen range in `docs/jlreq-scope.json` and the corpus-id rows in `docs/jlreq-traceability.json`.

## Sub-features

- `jlreq-spacing` checks representative Table 1 paint gaps and solid ideograph pairs.
- `jlreq-kinsoku` checks line-head classes cl-02–cl-11 and line-end open brackets.
- `jlreq-kihon` checks integer 43 em measure, 16.5 pt line height, and 1 em first-line indent.
- `jlreq-ruby` checks half-size ruby, horizontal offset, mono-ruby wrap integrity, group-ruby integrity, jukugo hang limits, and that hung ruby does not enter punctuation aki.
- `jlreq-adjust` checks that a justified paragraph fills non-final lines and leaves the last line solid and short.
- `jlreq-unbreakable` checks digit runs, Latin words, warichu boxes, and group ruby line breaks.
- `jlreq-align` checks center and end alignment of a short line against the kihon measure.
- `jlreq-vertical-exception` checks vertical kanji-numeral comma and middle-dot solid pairs.
- `jlreq-hyphen` checks quarter-em hyphen width, half-em dashes, and principle aki before opening brackets and middle dots.
- `jlreq-divide` checks that `？` and `！` occupy a full em.
- `jlreq-line-head-open` checks wrap opening-bracket tentsuki.

## How to get to it (user POV)

- `bunchou fixtures/jlreq/spacing-pairs.bch --style-path examples/styles -o output/jlreq-spacing.pdf`

## Driving it with bunchou-verify-ctl

Preconditions:

- `doctor` passes.
- Release binary exists.
- Corpus remains at `~/Documents/jlreq-corpus`. Do not copy it into the repository.
- Public CI measures from `tools/jlreq_measure_data.json` and does not clone the corpus.

- **Land.** `python3 ~/Documents/jlreq-corpus/scripts/lookup.py "<question>"`
- **Read.** Open only the landed item, then the matching inventory row or Japanese figure or table image.
- **Scope.** `python3 tools/jlreq_scope.py --check`
- **Measure.** `python3 tools/measure_jlreq.py --skip-build --skip-tex --out "$PROOF/jlreq"`
- **Check.** `python3 tools/check_jlreq_oracles.py "$PROOF/jlreq/measure.json"`
- **Proof.** Keep `measure.json`, the typeset PDFs, and all-page PNGs under `$PROOF/jlreq/`.

Do not use `pdftotext` needles for spacing or ruby. Do not use pixel equality.
