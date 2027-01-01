# Mathematical typesetting scope in Bunchou

Bunchou parses math-like surface syntax into Noad trees and lays them out with OpenType MATH constants. It does not run a TeX engine.

## Authoring

- Inline math: `$…$` and `\(...\)`.
- Display math: a `math` fence. Optional `label=`. Every display block is numbered.
- Theorem-like blocks: `bunchou-theorem`, `bunchou-lemma`, `bunchou-definition`, `bunchou-proof`.

`$$…$$` is not display math. Adjacent `$$` lines join into a paragraph and parse as inline `$` math.

## In scope

- Fractions, radicals, scripts, `\left` / `\right`.
- `pmatrix`, `bmatrix`, `vmatrix`, `matrix`, `cases`, `align`, `aligned`, `gather`, `equation`, `split`.
- Operator names, Greek and relation symbols, `\mathrm` / `\mathbf` / `\mathit` / `\operatorname`.
- Display placement from the class `displayMath` preset.

Row status lives in [math-coverage-matrix.json](math-coverage-matrix.json). Current manuscripts are under `examples/*.bch`, including [paper-sample.bch](../examples/paper-sample.bch) and [coverage-math.bch](../examples/coverage-math.bch).

## Out of scope

User-defined preamble macros, full LaTeX math packages, `siunitx`, chemistry. See [math-intentional-skips.md](math-intentional-skips.md).

## Coverage tooling

| Artifact | Role |
| --- | --- |
| `docs/math-coverage-matrix.json` | Row-level status |
| `fixtures/math-corpus/` | Corpus sources |
| `./tools/run_math_verify.sh` | Plan, exit-check, and `swift test` |
