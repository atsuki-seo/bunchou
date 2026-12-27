# TikZ coverage: intentional skips (archived)

**Product goal B is complete** (`./tools/tikz_execution_ctl.sh exit-check` → `EXIT_MET`, December 2026).

All rows that were **意図的スキップ** under goal B are now **実装済み** in `docs/tikz-coverage-matrix.json`. This document no longer lists open skip rows; it records how to verify and what remains outside goal B.

## Verify

```bash
./tools/run_tikz_verify.sh
./tools/verify_tikz_execution_plan.sh
./tools/tikz_execution_ctl.sh exit-check
```

After archive, `docs/tikz-execution-plan.json` is **version 2** with `completed_at` and `phases: []`. Phase definitions live in `archived_phases`. See [DEVELOPING.md](../DEVELOPING.md) for the execution-plan verify rules.

## Follow-up completed

**TZ-LIB-patterns-meta** (`patterns.meta` v1 catalog) shipped via [tikz-patterns-meta-execution-plan.json](tikz-patterns-meta-execution-plan.json). No matrix rows remain **意図的スキップ**.

## Promotion gate (for new matrix rows)

1. Picture AST without a TeX macro interpreter  
2. Lowering → Drawing IR → paint  
3. Corpus `test_id`, green `./tools/run_tikz_verify.sh`  
4. Matrix `status` / `skip_reason`  
5. `docs/tikz-scope.md` addendum if semantics are narrowed  

Japanese planning notes: [tikz-intentional-skips.ja.md](tikz-intentional-skips.ja.md).