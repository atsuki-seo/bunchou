# Mathematical typesetting scope in Bunchou

Normative semantics: OpenType MATH layout (Unicode math letters, MATH table constants) plus **amsmath** environment behavior where journal manuscripts depend on it. Bunchou does **not** execute the TeX math engine (`$\catcode` expansion, `\edef`, arbitrary user macros). It parses math-like surface syntax into **Noad** trees and lays them out with **MathBox** draws, analogous to how Picture AST differs from running `pdflatex` on raw TikZ.

## Goal

Display and inline math in Bunchou manuscripts should match house-style expectations for IPSJ/Sugaku-style papers (upright operators and units, display-fraction stacks, numbered equations, matrix environments) without requiring a TeX engine at runtime.

| Concern | Today | Target |
|--------|-------|--------|
| Authoring | `$…$`, `$$…$$`, `::: theorem` inline math | Same + documented amsmath subset |
| Parse IR | `MathParse` → `[Noad]` | Structured Noad + explicit partial-status rows |
| Layout | `MathLayout` → `MathBox` | MATH constants + Appendix G glue table |
| PDF | `MathDraw` glyphs/rules in `Typesetter` | Same pipeline; corpus guards regressions |
| Diagrams | `diagram` / `tikzcd` → `DiagramSpec` | Frontend only; commutative paint in **Picture** sprint |

TeX **source** compatibility is not a goal. **Semantic** compatibility is, for rows marked **実装済み** in `docs/math-coverage-matrix.json`.

## Pipeline

```
Authoring ($…$, $$…$$)  →  MathParse  →  Noad  →  MathLayout  →  MathBox  →  Typesetter  →  PDF glyphs
```

### Noad (math AST)

Structured nodes: `atom`, `frac`, `radical`, `leftRight`, `matrix`, `cases`, `align`, `style`, `diagram(DiagramSpec)`, nested `list`. This is not a TeX token list.

### MathBox

Box model (`width`, `height`, `depth`, `italic`) and `MathDraw` / `MathFillPoly` paint streams, same contract as inline boxes elsewhere in the layout IR.

### Diagram / tikzcd boundary

`\begin{diagram}` / `\begin{tikzcd}` parse to `DiagramSpec` (grid cells, arrows, simple paths). `MathLayout.layoutDiagram` lowers through `DiagramAdapter` → Picture AST → `PictureLower` / `PicturePaint` (see `docs/tikz-scope.md`). Commutative-diagram **geometry** belongs to the Picture/TikZ track; math sprint owns parse fidelity and math-font labels inside cells.

## In scope (product-facing)

- Fractions (`\frac`, `\dfrac`, `\tfrac`), radicals (`\sqrt`, index deferred per matrix), scripts, `\left`/`\right` fences.
- Matrix-family environments (`pmatrix`, `bmatrix`, `vmatrix`, `matrix`), `cases`, `align`/`aligned`/`gather`/`equation`/`split` surfaces.
- Operator names (`\sin`, … table), symbol table (Greek, relations, large ops), `\mathrm` / `\mathbf` / `\mathit` / `\operatorname`.
- Thin space and quad commands used in `examples/paper-sample.txt`.
- Display math placement from `StyleBundle.displayMathRules` (journal indent vs center).

## Out of scope (until promoted from matrix)

User-defined preamble macros (`\DeclareMathOperator`, …), full LaTeX math package surface (`amssymb` every command), `siunitx`, chemistry. See `docs/math-intentional-skips.md`.

## Implementation inventory (MathParse / MathLayout vs manuscripts)

Sources: `Sources/BunchouCore/MathParse.swift`, `MathLayout.swift`, `examples/paper-sample.txt`, `docs/house-style-matrix.md` math rows (J8, J16, M1–M2, P1–P2, S3).

### 実装済み (usable for paper-sample today)

| Area | Feature | Notes |
|------|---------|-------|
| Parse | `\frac`, `\dfrac`, `\tfrac`, `\sqrt`, `\left/\right` | |
| Parse | `pmatrix`/`bmatrix`/`vmatrix`/`matrix`, `cases` | `&` and `\\` |
| Parse | `align`, `aligned`, `gather`, `equation`, `split`, `multline` | Parsed as align rows |
| Parse | `array`, `subarray` | Optional `{cc}` column spec skipped; matrix layout |
| Parse | `\hat`, `\bar`, `\vec`, `\tilde`, … | `Noad.accent` + layout |
| Parse | Unknown `begin{env}` | Body flattened to `list` until matching `\end` |
| Parse | `diagram`, `tikzcd` | Separate arrow/grid parser |
| Parse | `mathrm`, `mathbf`, `mathit`, `operatorname`, `text` | |
| Parse | `sin`/`cos`/… and `symbols` map | Unknown `\foo` → upright ord literal `foo` |
| Parse | `^` `_` scripts, `{…}` groups, `\\` line breaks in matrices | |
| Layout | Fraction stacks using MATH constants | Display vs text style sizes |
| Layout | Radical surd + rule | |
| Layout | Large op limits in display (`\sum`, `\int`, `lim`, …) | |
| Layout | `cases` two-column gap | house-style J16 |
| Layout | Diagram via Picture paint | house-style M2 |

### Goal B closure (2025-12 matrix)

Product goal **B** is **MET** (`./tools/math_execution_ctl.sh exit-check`). `examples/paper-sample.txt` display/inline math rows parse and layout without open matrix gaps except intentional skips (`MX-SK01`, `MX-SK02`, `MX-N02`).

New parser/layout surfaces for closure: accents (`Noad.accent`, corpus `math-accent-hat`), `array`/`subarray`/`multline` parse to matrix/align IR, unknown `begin` flattens via `parseUntilEnd`, `\end{env}` must match the opening name (stray `\end` errors).

### Out of goal B (not blocking paper-sample)

| Feature | Notes |
|---------|--------|
| Equation tags / `\tag` / amsmath counters | `MX-N02` skip; Bunchou uses `{#eq:id}` on `$$` blocks |
| User preamble math macros | `MX-SK01` |
| `siunitx` / package units | `MX-SK02` |
| `\overset`, `\underset`, `\stackrel` | Not in the coverage matrix |
| Delimiter sizing `\big`, `\Big`, … | Not in the coverage matrix |
| `\mspace`, `\kern`, `\mathchoice` | See skip axes in `math-intentional-skips.md` |

## Coverage tooling

| Artifact | Role |
|----------|------|
| `docs/math-coverage-matrix.json` | Row-level status, `test_id`, dependencies |
| `fixtures/math-corpus/` | `manifest.json` + `.tex` reference PDFs (TikZ-corpus contract) |
| `./tools/verify_math_execution_plan.sh` | Plan ⊆ matrix, goal B closure IDs, no partial rows |
| `./tools/math_execution_ctl.sh` | Phase status and goal B `exit-check` |
| `./tools/run_math_verify.sh` | Plan + exit-check + `swift test` |
| `./tools/math_dual_render.py` | Regenerate LaTeX `reference-bbox.json` |

## Addendum: relation to TikZ execution chain

Math phases **1–3** gate journal PDFs; diagram rows (`MX-DG*`) stay coupled to Picture milestones but are not blocking for `\gamma` equation layout. Critical path: **glue/style → align & → delimiters/sqrt index** (see `docs/math-execution-plan.json`).