# Math coverage matrix (human index)

Machine-readable source: [`math-coverage-matrix.json`](math-coverage-matrix.json).

## Status counts (goal B)

| status | count |
|--------|------:|
| 実装済み | 25 |
| 意図的スキップ | 3 |
| 部分実装 | 0 |
| 未実装 | 0 |

Goal B skips: `MX-SK01`, `MX-SK02`, `MX-N02` (see [`math-execution-plan.json`](math-execution-plan.json)).

## Corpus-linked rows

| test_id | matrix_ids |
|---------|------------|
| math-frac-inline | MX-F01, MX-S02 |
| math-delimiter-frac | MX-D01, MX-S08 |
| math-align-one-row | MX-E03, MX-S07 |
| math-accent-hat | MX-N01 |
| math-paper-gamma | MX-L01, MX-F01, MX-O02 (paper-sample `[@eq:gamma]`) |
| math-paper-pmatrix | MX-E01 (paper-sample matrix block) |

Regenerate LaTeX reference bbox:

```bash
python3 tools/math_dual_render.py
```

Verify goal B closure:

```bash
./tools/run_math_verify.sh
```

Minimal plan-only gate:

```bash
./tools/verify_math_execution_plan.sh
./tools/math_execution_ctl.sh exit-check
```