# TikZ picture figures

Bunchou maps `picture:` fences onto a Picture AST. Passing `\begin{tikzpicture}` through LuaLaTeX is not required. The SUT is `bunchou <manuscript> -o <pdf>`. Live coverage rows live in `docs/tikz-coverage-matrix.json`. Each live row names a spec quote, a manuscript, an observation, and a fail condition.

## Sub-features

- `tikz-cli-pdf` each live row manuscript typesets and the PDF shows the quoted drawing semantics.
- `tikz-clip` TZ-P11 clips the stroke to the 1 cm window.
- `tikz-arrow` TZ-P16 paints an end arrow tip.
- `tikz-page` TZ-C01 paints a 2 cm by 1 cm stroke. LuaLaTeX page size is secondary.

## How to get to it (user POV)

- Write a manuscript whose figure fence starts with `picture:`.
- Run `bunchou` on that manuscript and open the PDF.

## Driving it with bunchou-verify-ctl

Preconditions:

- `doctor` passes.
- Release binary exists.
- LuaLaTeX is available for the secondary lane.

- **Coverage gate.** `./tools/run_tikz_verify.sh`; exit `0`.
- **One row.** `bunchou-verify-ctl typeset fixtures/tikz-corpus/cli/TZ-C01.bch "$SCRATCH/TZ-C01.pdf"`; the stroke runs 2 cm right and 1 cm up.

## Gotchas

- Per-row claim manuscripts omit `style:` and use the UA default. `examples/coverage-tikz.bch` still needs `--style-path examples/styles`.
- Document page size is A4. Picture geometry is measured from PDF drawing coordinates and figure ink, not from the A4 page box.
- If the manual and LuaLaTeX disagree, the manual wins.
