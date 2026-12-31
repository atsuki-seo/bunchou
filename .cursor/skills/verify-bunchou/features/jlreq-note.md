# JLREQ NOTE measurement

Typeset the frozen manuscripts in `fixtures/jlreq/` and judge PDF paint geometry against NOTE-jlreq-20200811 Appendix A, Table 1, and the Japanese figures named in `docs/jlreq-traceability.json`.

## Sub-features

- `jlreq-spacing` checks representative Table 1 paint gaps.
- `jlreq-kinsoku` checks line-head and line-end prohibitions.
- `jlreq-ruby` checks mono, group, and jukugo ruby placement.
- `jlreq-kihon` checks first-line indent.

## How to get to it (user POV)

- `bunchou fixtures/jlreq/spacing-pairs.bch --style-path examples/styles -o output/jlreq-spacing.pdf`

## Driving it with bunchou-verify-ctl

Preconditions:

- `doctor` passes.
- Release binary exists.

- **Measure.** `python3 tools/measure_jlreq.py --skip-build --out "$PROOF/jlreq"`
- **Check.** `python3 tools/check_jlreq_oracles.py "$PROOF/jlreq/measure.json"`
- **Proof.** Keep `measure.json`, the typeset PDFs, and all-page PNGs under `$PROOF/jlreq/`.

Do not use `pdftotext` needles for spacing or ruby. Do not use pixel equality.
