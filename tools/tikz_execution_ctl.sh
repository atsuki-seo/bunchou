#!/usr/bin/env bash
# TikZ execution plan driver: status, pick next runnable phase, exit predicate.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PLAN="${PLAN:-docs/tikz-execution-plan.json}"
MATRIX="${MATRIX:-docs/tikz-coverage-matrix.json}"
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
archived_done = plan.get("version", 1) >= 2 and bool(plan.get("completed_at"))
phase_by_id = {p["id"]: p for p in phases}
all_phase_ids = {ms_id, *phase_by_id}
archived_phases = plan.get("archived_phases", [])
phase_total = len(archived_phases) if archived_done and not phases else len(phases)


def phase_done(pid: str) -> bool:
    if pid == ms_id:
        return True
    if pid not in phase_by_id:
        return False
    for mid in phase_by_id[pid].get("matrix_ids", []):
        if items[mid].get("status") != "実装済み":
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


permanent_skip = set(plan.get("permanent_skip_ids", []))
skip_count = sum(
    1
    for rid, r in items.items()
    if r.get("status") == "意図的スキップ" and rid not in permanent_skip
)
if archived_done and not phases:
    done_count = phase_total
else:
    done_count = sum(1 for p in phases if phase_done(p["id"]))


def exit_predicate() -> bool:
    if skip_count != 0:
        return False
    if archived_done and not phases:
        return True
    for p in phases:
        if not phase_done(p["id"]):
            return False
    return True


if cmd == "status":
    print(f"product_goal: {plan.get('product_goal', {}).get('decision', '?')}")
    if archived_done and not phases:
        print(f"plan: archived v{plan.get('version')} completed_at={plan.get('completed_at', '?')}")
    print(f"phases_done: {done_count}/{phase_total}  intentional_skip_rows: {skip_count}")
    print(f"exit_predicate: {'MET' if exit_predicate() else 'open'}")
    print()
    list_phases = archived_phases if archived_done and not phases else phases
    for p in sorted(list_phases, key=lambda x: x.get("execution_serial_order", 999)):
        pid = p["id"]
        if archived_done and not phases:
            st = "done"
        elif phase_done(pid):
            st = "done"
        elif deps_satisfied(pid):
            st = "ready"
        else:
            st = "blocked"
        mids = ", ".join(p.get("matrix_ids", []))
        print(f"  [{st:7}] {p.get('execution_serial_order', '?'):>2}  {pid}  ({mids})")
elif cmd == "ready":
    for p in runnable():
        print(p["id"])
elif cmd == "next":
    r = runnable()
    if not r:
        if exit_predicate():
            print("EXIT_MET")
        else:
            print("NONE", file=sys.stderr)
            sys.exit(2)
    else:
        print(r[0]["id"])
elif cmd == "describe":
    target = sys.argv[5] if len(sys.argv) > 5 else None
    if not target:
        r = runnable()
        target = r[0]["id"] if r else None
    if not target:
        print("no phase", file=sys.stderr)
        sys.exit(2)
    p = phase_by_id[target]
    print(json.dumps(p, ensure_ascii=False, indent=2))
elif cmd == "exit-check":
    if exit_predicate():
        print("EXIT_MET")
    else:
        print(f"EXIT_OPEN skips={skip_count} phases_done={done_count}/{phase_total}")
        sys.exit(1)
else:
    print(f"usage: tikz_execution_ctl.sh [status|ready|next|describe <phase>|exit-check]", file=sys.stderr)
    sys.exit(1)
PY