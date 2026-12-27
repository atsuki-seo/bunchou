# TikZ coverage execution plan (summary)

Machine-readable plan: [`tikz-execution-plan.json`](tikz-execution-plan.json). Full text (Japanese): [`tikz-execution-plan.ja.md`](tikz-execution-plan.ja.md).

## Product goal (**decided**)

**B — Clear all 36 intentional-skip matrix rows** for the figure/diagram product (Picture / TikZ coverage). Tracks **F (datavis)** and **G (graph / tree / graphdrawing)** are **required**, not optional.

Completion = all **16 phases** after sprint-1 milestone + matrix rows moved to `実装済み`.

Items without matrix rows (e.g. `patterns.meta` DSL) are out of this plan until a row is added.

## Baseline

Sprint 1 done. Verify: `./tools/run_tikz_verify.sh` and `./tools/verify_tikz_execution_plan.sh`.

## Critical path hints (scheduling)

- Chain 1: `B1 → B2 → C1 → C2 → D1 → G1 → G3` (G2 parallel after G1)
- Chain 2: `F1 → F2`
- Other wave-1 phases (A, C3, D2, D3, E, H) run in parallel when resources allow.

## Phases

16 phases, 36 matrix IDs — see JSON and Japanese doc for the full table, spikes, and DoD gates 1–5.