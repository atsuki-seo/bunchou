#!/usr/bin/env bash
# Math execution plan driver: status, runnable phases, goal-B exit predicate.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PLAN="${PLAN:-docs/math-execution-plan.json}"
MATRIX="${MATRIX:-docs/math-coverage-matrix.json}"
CMD="${1:-status}"

python3 - "$ROOT" "$PLAN" "$MATRIX" "$CMD" << 'PY'
from __future__ import annotations

import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
plan_path = root / sys.argv[2]
matrix_path = root / sys.argv[3]
cmd = sys.argv[4]

plan = json.loads(plan_path.read_text(encoding="utf-8"))
matrix = json.loads(matrix_path.read_text(encoding="utf-8"))
items = {r["id"]: r for r in matrix["items"]}
ms_id = plan["baseline_milestone"]["id"]
phases = plan.get("phases", [])
phase_by_id = {p["id"]: p for p in phases}
all_phase_ids = {ms_id, *phase_by_id}
goal = plan.get("product_goal", {}).get("decision", "pending")
permanent_skip = set(plan.get("permanent_skip_ids", ["MX-SK01", "MX-SK02"]))
goal_b_extra_skip = set(plan.get("goal_b_extra_skip_ids", ["MX-N02"]))
allowed_skips = permanent_skip | goal_b_extra_skip


def phase_done(pid: str) -> bool:
    if pid == ms_id:
        return True
    if pid not in phase_by_id:
        return False
    for mid in phase_by_id[pid].get("matrix_ids", []):
        st = items[mid].get("status")
        if st != "実装済み":
            return False
    return True


def deps_satisfied(pid: str) -> bool:
    if pid == ms_id:
        return True
    for dep in phase_by_id[pid].get("depends_on_phases", []):
        if dep not in all_phase_ids:
            return False
        if not phase_done(dep):
            return False
    return True


def runnable() -> list[dict]:
    out = []
    for p in phases:
        pid = p["id"]
        if phase_done(pid):
            continue
        if not deps_satisfied(pid):
            continue
        out.append(p)
    out.sort(key=lambda p: (p.get("execution_serial_order", 999), p["id"]))
    return out


open_partial = [rid for rid, r in items.items() if r.get("status") in ("部分実装", "未実装")]
skip_rows = {
    rid for rid, r in items.items() if r.get("status") == "意図的スキップ"
}
illegal_skips = skip_rows - allowed_skips
missing_skips = allowed_skips - skip_rows
skip_count = len(skip_rows & allowed_skips)
done_count = sum(1 for p in phases if phase_done(p["id"]))
phase_total = len(phases)


def exit_predicate() -> bool:
    if goal != "B":
        return False
    if open_partial:
        return False
    if illegal_skips:
        return False
    if missing_skips:
        return False
    for p in phases:
        if not phase_done(p["id"]):
            return False
    target = plan.get("product_goal", {}).get("target_skip_count")
    if target is not None and skip_count != target:
        return False
    return True


if cmd == "status":
    print(f"product_goal: {goal}")
    print(f"phases_done: {done_count}/{phase_total}  allowed_skips: {skip_count}/{len(allowed_skips)}")
    if open_partial:
        print(f"open_rows: {', '.join(sorted(open_partial))}")
    if illegal_skips:
        print(f"illegal_skips: {', '.join(sorted(illegal_skips))}")
    print(f"exit_predicate: {'MET' if exit_predicate() else 'open'}")
    print()
    for p in sorted(phases, key=lambda x: x.get("execution_serial_order", 999)):
        pid = p["id"]
        if phase_done(pid):
            st = "done"
        elif deps_satisfied(pid):
            st = "ready"
        else:
            st = "blocked"
        mids = ", ".join(p.get("matrix_ids", []))
        print(f"  [{st:7}] {p.get('execution_serial_order', '?'):>2}  {pid}  ({mids})")
elif cmd == "exit-check":
    if exit_predicate():
        print("EXIT_MET")
    else:
        print(
            f"EXIT_OPEN partial={open_partial} illegal_skips={sorted(illegal_skips)} "
            f"phases_done={done_count}/{phase_total}"
        )
        sys.exit(1)
else:
    print(f"usage: math_execution_ctl.sh [status|exit-check]", file=sys.stderr)
    sys.exit(1)
PY