#!/usr/bin/env bash
# Verify docs/tikz-execution-plan.json against docs/tikz-coverage-matrix.json.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PLAN="${PLAN:-docs/tikz-execution-plan.json}"
MATRIX="${MATRIX:-docs/tikz-coverage-matrix.json}"

python3 - "$PLAN" "$MATRIX" << 'PY'
from __future__ import annotations

import json
import sys
from collections import defaultdict
from pathlib import Path

plan_path = Path(sys.argv[1])
matrix_path = Path(sys.argv[2])

plan = json.loads(plan_path.read_text(encoding="utf-8"))
matrix = json.loads(matrix_path.read_text(encoding="utf-8"))
items = {row["id"]: row for row in matrix["items"]}

errors: list[str] = []

archived = bool(plan.get("completed_at")) and not plan.get("phases")

# --- matrix_ids exist ---
all_plan_ids: list[str] = []
for phase in plan.get("phases", []):
    pid = phase.get("id", "?")
    for mid in phase.get("matrix_ids", []):
        all_plan_ids.append(mid)
        if mid not in items:
            errors.append(f"phase {pid}: unknown matrix id {mid}")

dupes = {x for x in all_plan_ids if all_plan_ids.count(x) > 1}
if dupes:
    errors.append(f"duplicate matrix_ids across phases: {sorted(dupes)}")

# --- union vs intentional skips ---
# Rule (also documented in plan README paragraph):
#   Expected set = all matrix rows with status == intentional skip at verify time.
#   Implemented rows (incl. sprint-1 bundle) are excluded from this union by definition.
#   Permanent skip: status stays skip but listed in plan.permanent_skip_ids (empty if none).
permanent = set(plan.get("permanent_skip_ids", []))
for pid in permanent:
    if pid not in items:
        errors.append(f"permanent_skip_ids: unknown {pid}")

expected = {
    rid
    for rid, row in items.items()
    if row.get("status") == "意図的スキップ" and rid not in permanent
}
actual = set(all_plan_ids)

missing = sorted(expected - actual)
if missing:
    errors.append(f"plan missing intentional-skip ids ({len(missing)}): {missing}")
# Rows already 実装済み stay listed on phase objects until archive; do not treat as errors.
extra = sorted(actual - expected)
if extra and not archived:
    print(
        f"info: plan lists {len(extra)} implemented row(s) still on phases (archive later): {extra}",
        file=sys.stderr,
    )
elif archived and not plan.get("phases"):
    archived_n = len(plan.get("archived_phases", []))
    print(
        f"info: plan archived (completed_at={plan.get('completed_at')}); active phases empty; "
        f"archived_phases={archived_n}",
        file=sys.stderr,
    )

# --- phase DAG ---
phase_ids = {p["id"] for p in plan.get("phases", [])}
phase_ids.add(plan.get("baseline_milestone", {}).get("id", "milestone-sprint1"))

adj: dict[str, list[str]] = defaultdict(list)
indeg: dict[str, int] = {p: 0 for p in phase_ids}

for phase in plan.get("phases", []):
    pid = phase["id"]
    for dep in phase.get("depends_on_phases", []):
        if dep not in phase_ids:
            errors.append(f"phase {pid}: unknown depends_on phase {dep}")
            continue
        adj[dep].append(pid)
        indeg[pid] = indeg.get(pid, 0) + 1

# Kahn topological sort + cycle detection
queue = [n for n in phase_ids if indeg.get(n, 0) == 0]
seen = 0
while queue:
    u = queue.pop()
    seen += 1
    for v in adj[u]:
        indeg[v] -= 1
        if indeg[v] == 0:
            queue.append(v)

if seen != len(phase_ids):
    errors.append("depends_on_phases contains a cycle or unreachable nodes")

# --- test_id slots (soft: warn only via stderr) ---
for phase in plan.get("phases", []):
    mids = phase.get("matrix_ids", [])
    tids = phase.get("test_ids", [])
    if len(tids) != len(mids):
        print(
            f"warn: phase {phase['id']}: test_ids len {len(tids)} != matrix_ids len {len(mids)}",
            file=sys.stderr,
        )

for phase in plan.get("phases", []):
    if "execution_serial_order" not in phase:
        errors.append(f"phase {phase.get('id')}: missing execution_serial_order")

if errors:
    print("verify_tikz_execution_plan: FAILED", file=sys.stderr)
    for e in errors:
        print(f"  - {e}", file=sys.stderr)
    sys.exit(1)

print(
    f"verify_tikz_execution_plan: OK ({len(plan.get('phases', []))} phases, "
    f"{len(actual)} intentional-skip rows covered)"
)
PY