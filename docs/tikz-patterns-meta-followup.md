# Follow-up plan: `patterns.meta` (TZ-LIB-patterns-meta)

Not part of TikZ **product goal B** (completed 2026-12). The matrix row stays **意図的スキップ** and is listed in `docs/tikz-execution-plan.json` → `permanent_skip_ids`.

## Scope

- TikZ / PGF `patterns.meta` custom pattern tiles (beyond built-in patterns covered by TZ-P14 / TZ-LIB-patterns).
- Likely needs: tile definition AST, IR tiling aligned with `PDFWriter` pattern resources, corpus `lib-patterns-meta` (placeholder `test_id` in matrix).

## Suggested start

1. Add `version: 1` execution JSON (separate from archived goal-B plan) with a single phase and matrix id `TZ-LIB-patterns-meta`.
2. Remove id from `permanent_skip_ids` only when that phase is active.
3. Amend `docs/tikz-scope.md` with v1 semantics before lowering.

## References

- Matrix: `docs/tikz-coverage-matrix.json` → `TZ-LIB-patterns-meta`
- Sprint 1 paint: `DrawingCommand.patternFill`, `tools/verify_tikz_pdf_structure.py`