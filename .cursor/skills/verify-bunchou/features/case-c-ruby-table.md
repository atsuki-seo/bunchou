# National convention sample (case C)

Typeset `examples/case-c.bch` (`article-2col`) and prove ruby sits above base text, the table caption stays above the table, and no CID 0000 placeholders appear.

## Sub-features

- `case-c-typeset` builds `examples/case-c.bch`.
- `case-c-ruby` bbox check `case-c-ruby`.
- `case-c-table` caption-above check.
- `case-c-cid0` no missing glyph markers.

## How to get to it (user POV)

- `bunchou examples/case-c.bch --style-path examples/styles -o output/case-c.pdf` (README).

## Driving it with bunchou-verify-ctl

Preconditions:

- `doctor` passes.
- `SCRATCH=/tmp/bunchou-verify-$RUN_ID`, `PROOF=$(bunchou-verify-ctl proof-dir "$RUN_ID")`.

- **Typeset.** `bunchou-verify-ctl typeset examples/case-c.bch "$SCRATCH/case-c.pdf"`.
- **Observe.** `mkdir -p "$PROOF/observe-png"`; `bunchou-verify-ctl observe --json "$PROOF/observe-case-c.json" "$SCRATCH/no-paper.pdf" "$SCRATCH/case-c.pdf" "$PROOF/observe-png"` with a nonexistent paper path. Require `PASS case-c-ruby`, `PASS case-c-table-caption-above`, `PASS case-c-cid0`.
- **Proof.** Copy PDF and JSON into `$PROOF/`.

## Gotchas

- Ruby checks depend on `pdftotext -bbox` word boxes; different poppler versions can shift coordinates slightly—if borderline, compare `detail=` lines before changing tolerances in Python.
- Case-c observe rows are skipped if the PDF path does not exist; ensure typeset succeeded first.