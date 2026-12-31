# UML notation figures

Bunchou typesets `uml:` fences with its own line syntax. PlantUML and Mermaid input are outside the product. The SUT is `bunchou <manuscript> -o <pdf>`. Live coverage rows live in `docs/uml-coverage-matrix.json`. Each live row names a spec quote, a manuscript, an observation, and a fail condition.

## Sub-features

- `uml-cli-pdf` each live row manuscript typesets and the PDF shows the quoted notation.
- `uml-fail-closed` UM-N01 through UM-N04 exit non-zero.
- `uml-skips` UM-X01 through UM-X16 stay skipped.

## How to get to it (user POV)

- Write a manuscript whose figure fence starts with `uml:`.
- Run `bunchou` on that manuscript and open the PDF.

## Driving it with bunchou-verify-ctl

Preconditions:

- `doctor` passes.
- Release binary exists.

- **Coverage gate.** `./tools/run_uml_verify.sh`; exit `0`.
- **One row.** `bunchou-verify-ctl typeset fixtures/uml-corpus/cli/UM-C08.bch "$SCRATCH/UM-C08.pdf"`; the PDF shows a hollow triangle on the generalization.
- **Fail closed.** `bunchou fixtures/uml-corpus/cli/UM-N02.bch -o "$SCRATCH/UM-N02.pdf"` exits non-zero.

## Gotchas

- Per-row claim manuscripts omit `style:` and use the UA default. `examples/coverage-uml.bch` still needs `--style-path examples/styles`.
- Image difference is not the primary oracle.
- PlantUML SVG is an optional secondary observation. Graphviz is not used. UML 2.5.1 stays normative.
- Do not widen `uml:` input to match PlantUML. Mapping failures stay observer notes.
