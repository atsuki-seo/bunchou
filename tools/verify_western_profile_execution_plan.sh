#!/usr/bin/env bash
# Gate: western-profile plan matrix_ids subset of matrix; closure rows 適合 or 対象外.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PLAN="${PLAN:-docs/western-profile-execution-plan.json}"
MATRIX="${MATRIX:-docs/house-style-matrix.json}"

python3 - "$ROOT" "$PLAN" "$MATRIX" << 'PY'
from __future__ import annotations

import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
plan_path = root / sys.argv[2]
matrix_path = root / sys.argv[3]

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

ms_id = plan.get("baseline_milestone", {}).get("id", "milestone-western-plan")
phase_ids = {p["id"] for p in plan.get("phases", [])}
phase_ids.add(ms_id)
for phase in plan.get("phases", []):
    pid = phase["id"]
    for dep in phase.get("depends_on_phases", []):
        if dep not in phase_ids:
            errors.append(f"phase {pid}: unknown depends_on phase {dep}")

goal = plan.get("product_goal", {}).get("decision")
if goal == "western-profile":
    out_scope = set(plan.get("out_of_scope_ids", []))
    if not plan.get("spike_decisions"):
        errors.append("missing spike_decisions")
    for rid in plan.get("western_closure_ids", []):
        if rid not in items:
            errors.append(f"western closure: missing matrix id {rid}")
            continue
        row = items[rid]
        st = row.get("status")
        if rid in out_scope:
            if st != "対象外":
                errors.append(f"{rid}: expected 対象外, got {st!r}")
        elif st not in ("適合", "対象外", "意図的スキップ"):
            errors.append(f"western closure {rid}: expected 適合 or 対象外, got {st!r}")

    md = root / plan.get("normative_matrix_markdown", "docs/house-style-matrix.md")
    sync = root / "tools/sync_house_style_matrix.py"
    if md.is_file() and sync.is_file():
        import subprocess

        proc = subprocess.run([sys.executable, str(sync)], cwd=root, capture_output=True, text=True)
        if proc.returncode != 0:
            errors.append(f"sync_house_style_matrix.py failed: {proc.stderr.strip()}")
        else:
            refreshed = json.loads(matrix_path.read_text(encoding="utf-8"))
            if refreshed != matrix:
                errors.append(
                    "docs/house-style-matrix.json is stale; run python3 tools/sync_house_style_matrix.py"
                )

if errors:
    print("verify_western_profile_execution_plan: FAILED", file=sys.stderr)
    for e in errors:
        print(f"  - {e}", file=sys.stderr)
    sys.exit(1)

print(
    f"verify_western_profile_execution_plan: OK ({len(plan.get('phases', []))} phases, "
    f"{len(set(all_plan_ids))} unique matrix rows referenced)"
)
PY