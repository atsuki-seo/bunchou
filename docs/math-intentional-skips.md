# Math coverage: intentional skips

Authoritative per-row text lives in `docs/math-coverage-matrix.json` (`status`: `意図的スキップ`, `skip_reason`). This document defines the promotion gate and skip axes for the math track (parallel to `docs/tikz-intentional-skips.md`).

## Promotion gate (5 rules)

To move a row to **実装済み**:

1. **Noad** coverage without executing TeX macros (parse at string boundary only).
2. **MathLayout** produces `MathBox` geometry using MATH constants and documented spacing rules.
3. Corpus case at `test_id` when the row is visually sensitive; green future `run_math_verify.sh` (not yet wired in CI).
4. Update matrix JSON: `status`, `skip_reason: null`.
5. Amend `docs/math-scope.md` if semantics differ from OpenType MATH / amsmath.

## Skip axes

| Axis | Deferred | Promotion needs |
|------|----------|-----------------|
| User macros | `\DeclareMathOperator`, `\newcommand` in preamble | Product decision + builtin registry or hard skip |
| Package math | `siunitx`, `physics`, `cancel` | Manuscript inventory proves requirement |
| Diagrams | Full tikz-cd / Picture parity | Picture sprint rows; math keeps parse + labels only |
| Numbering | `\tag`, `subequations` | Reference resolver + amsmath counter model |
| Fine spacing | `\mspace`, `\kern`, `\mathchoice` | Appendix G table + style passes |

## Current intentional skip rows (product goal B)

| ID | skip_reason summary |
|----|---------------------|
| MX-SK01 | User math macros: absorb into finite builtin table vs skip entirely (operator decision) |
| MX-SK02 | siunitx-like unit packages not in house-style closure |
| MX-N02 | Manuscript equation labels use Bunchou `{#eq:id}`; amsmath `\tag` / counter sync deferred |

Exit check (no open partial/unimplemented rows):

```bash
./tools/math_execution_ctl.sh exit-check
```

Query partials (expect empty under goal B):

```bash
jq -r '.items[] | select(.status=="部分実装") | [.id,.feature] | @tsv' docs/math-coverage-matrix.json
```