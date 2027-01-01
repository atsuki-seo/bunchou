# Journal paper sample PDF

Typeset the README paper example and show that the PDF contains bilingual front matter, math, floats, listings, and embedded fonts with no raster figures.

## Sub-features

- `paper-typeset` builds `examples/paper-sample.bch` to PDF.
- `paper-content` passes `tools/verify_paper.py` checks.
- `paper-geometry` passes `observe_paper.py` checks for the paper PDF (fraction height, diagrams, tables, table cell padding from glyph 外枠 to painted rule edge).

## How to get to it (user POV)

- Run Bunchou on the sample manuscript: `bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf` (README quick start). House-style smoke still typesets `examples/paper-sample.bch` separately.

## Driving it with bunchou-verify-ctl

Preconditions:

- `doctor` passes.
- `RUN_ID` set; `SCRATCH=/tmp/bunchou-verify-$RUN_ID`, `PROOF=$(bunchou-verify-ctl proof-dir "$RUN_ID")`.

- **Typeset.** `bunchou-verify-ctl typeset examples/paper-sample.bch "$SCRATCH/paper-sample.pdf"`. Exit `0`; PDF exists.
- **Content checks.** `bunchou-verify-ctl verify-paper "$SCRATCH/paper-sample.pdf"`. Every line starts with `PASS`; exit `0`.
- **Geometry checks.** `mkdir -p "$PROOF/observe-png"` then `bunchou-verify-ctl observe --json "$PROOF/observe-paper.json" "$SCRATCH/paper-sample.pdf" "$SCRATCH/no-case-c.pdf" "$PROOF/observe-png"` with a nonexistent case-c path so only paper observe runs. Exit `0`; `failed 0 / N` in stdout. The `table-cell-pad` row reads PDF content-stream glyph boxes and rule strokes. It does not use `pdftotext`.
- **Proof.** `cp "$SCRATCH/paper-sample.pdf" "$PROOF/"`; save verify stdout to `$PROOF/verify-paper.log`.

## Gotchas

- Without the pinned Latin Modern files in `fonts/`, math and Latin setup fail at runtime; capture `bunchou` stderr.
- `verify_paper.py` expects A4 size string from `pdfinfo`; poppler must be installed.
- `observe_paper.py` skips case-c-specific rows when only the paper PDF is supplied for both paths; this feature cares about paper rows only.
- Table cell padding uses layout/trim coordinates from the content stream after the bleed `cm`. MediaBox and `pdftotext -bbox` mix bleed into the page origin.