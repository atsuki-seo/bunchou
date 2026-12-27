#!/usr/bin/env bash
# Minimal gate: plan matrix_ids ⊆ coverage matrix; no duplicate IDs across phases.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PLAN="${PLAN:-docs/math-execution-plan.json}"
MATRIX="${MATRIX:-docs/math-coverage-matrix.json}"

python3 - "$PLAN" "$MATRIX" << 'PY'
from __future__ import annotations

import json
import sys
from pathlib import Path

plan_path = Path(sys.argv[1])
matrix_path = Path(sys.argv[2])

plan = json.loads(plan_path.read_text(encoding="utf-8"))
matrix = json.loads(matrix_path.read_text(encoding="utf-8"))
items = {row["id"]: row for row in matrix["items"]}

errors: list[str] = []
all_plan_ids: list[str] = []

for phase in plan.get("phases", []):
    pid = phase.get("id", "?")
    for mid in phase.get("matrix_ids", []):
        all_plan_ids.append(mid)
        if mid not in items:
            errors.append(f"phase {pid}: unknown matrix id {mid}")

dupes = sorted({x for x in all_plan_ids if all_plan_ids.count(x) > 1})
if dupes:
    errors.append(f"duplicate matrix_ids across phases: {dupes}")

phase_ids = {p["id"] for p in plan.get("phases", [])}
phase_ids.add(plan.get("baseline_milestone", {}).get("id", "milestone-math-docs"))
for phase in plan.get("phases", []):
    pid = phase["id"]
    for dep in phase.get("depends_on_phases", []):
        if dep not in phase_ids and dep != plan.get("baseline_milestone", {}).get("id"):
            errors.append(f"phase {pid}: unknown depends_on phase {dep}")

goal = plan.get("product_goal", {}).get("decision")
if goal == "B":
    allowed_skip = set(plan.get("permanent_skip_ids", [])) | set(
        plan.get("goal_b_extra_skip_ids", [])
    )
    for rid in plan.get("goal_b_closure_ids", []):
        if rid not in items:
            errors.append(f"goal B closure: missing matrix id {rid}")
            continue
        st = items[rid].get("status")
        if rid in allowed_skip:
            if st != "意図的スキップ":
                errors.append(f"goal B closure {rid}: expected 意図的スキップ, got {st}")
        elif st != "実装済み":
            errors.append(f"goal B closure {rid}: expected 実装済み, got {st}")
    for rid, row in items.items():
        if row.get("status") in ("部分実装", "未実装"):
            errors.append(f"matrix row {rid} still {row.get('status')}")

if errors:
    print("verify_math_execution_plan: FAILED", file=sys.stderr)
    for e in errors:
        print(f"  - {e}", file=sys.stderr)
    sys.exit(1)

print(
    f"verify_math_execution_plan: OK ({len(plan.get('phases', []))} phases, "
    f"{len(set(all_plan_ids))} unique matrix rows referenced)"
)
PY