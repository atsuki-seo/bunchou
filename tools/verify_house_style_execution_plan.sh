#!/usr/bin/env bash
# Gate: house-style plan matrix_ids ⊆ matrix; platform closure statuses; UA skip row.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PLAN="${PLAN:-docs/house-style-execution-plan.json}"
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

dupes = sorted({x for x in all_plan_ids if all_plan_ids.count(x) > 1})
if dupes:
    errors.append(f"duplicate matrix_ids across phases: {dupes}")

ms_id = plan.get("baseline_milestone", {}).get("id", "milestone-house-platform-lever")
phase_ids = {p["id"] for p in plan.get("phases", [])}
phase_ids.add(ms_id)
for phase in plan.get("phases", []):
    pid = phase["id"]
    for dep in phase.get("depends_on_phases", []):
        if dep not in phase_ids:
            errors.append(f"phase {pid}: unknown depends_on phase {dep}")

for mid in plan.get("baseline_milestone", {}).get("matrix_ids", []):
    if mid not in items:
        errors.append(f"baseline milestone: unknown matrix id {mid}")

goal = plan.get("product_goal", {}).get("decision")
if goal == "platform":
    permanent = set(plan.get("permanent_skip_ids", []))
    out_scope = set(plan.get("out_of_scope_ids", []))
    for rid in plan.get("platform_closure_ids", []):
        if rid not in items:
            errors.append(f"platform closure: missing matrix id {rid}")
            continue
        row = items[rid]
        st = row.get("status")
        if rid in permanent:
            if st != "意図的スキップ" or not row.get("skip_reason"):
                errors.append(f"{rid}: expected 意図的スキップ+skip_reason, got {st!r}")
        elif rid in out_scope:
            continue
        elif st not in ("適合", "意図的スキップ"):
            errors.append(f"platform closure {rid}: expected 適合 or 意図的スキップ, got {st}")
        elif st == "意図的スキップ" and not row.get("skip_reason"):
            errors.append(f"platform closure {rid}: 意図的スキップ without skip_reason")

    for rid in permanent:
        if rid not in items:
            errors.append(f"permanent_skip_ids: missing {rid}")

    md = root / plan.get("normative_matrix_markdown", "docs/house-style-matrix.md")
    sync = root / "tools/sync_house_style_matrix.py"
    if md.is_file() and sync.is_file():
        import subprocess

        proc = subprocess.run(
            [sys.executable, str(sync)],
            cwd=root,
            capture_output=True,
            text=True,
        )
        if proc.returncode != 0:
            errors.append(f"sync_house_style_matrix.py failed: {proc.stderr.strip()}")
        else:
            refreshed = json.loads(matrix_path.read_text(encoding="utf-8"))
            if refreshed != matrix:
                errors.append(
                    "docs/house-style-matrix.json is stale; run python3 tools/sync_house_style_matrix.py"
                )

if errors:
    print("verify_house_style_execution_plan: FAILED", file=sys.stderr)
    for e in errors:
        print(f"  - {e}", file=sys.stderr)
    sys.exit(1)

print(
    f"verify_house_style_execution_plan: OK ({len(plan.get('phases', []))} phases, "
    f"{len(set(all_plan_ids))} unique matrix rows referenced)"
)
PY