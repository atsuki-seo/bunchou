#!/usr/bin/env bash
# House-style platform driver: status, exit predicate (matrix + subprocess gates).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PLAN="${PLAN:-docs/house-style-execution-plan.json}"
MATRIX="${MATRIX:-docs/house-style-matrix.json}"
CMD="${1:-status}"

python3 - "$ROOT" "$PLAN" "$MATRIX" "$CMD" << 'PY'
from __future__ import annotations

import json
import subprocess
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
permanent_skip = set(plan.get("permanent_skip_ids", []))
out_scope = set(plan.get("out_of_scope_ids", []))
closure_ids = plan.get("platform_closure_ids", [])


def row_closed(mid: str) -> bool:
    if mid not in items:
        return False
    row = items[mid]
    st = row.get("status")
    if mid in permanent_skip:
        return st == "意図的スキップ" and bool(row.get("skip_reason"))
    if mid in out_scope:
        return st in ("対象外", "意図的スキップ")
    if st == "適合":
        return True
    if st == "意図的スキップ":
        return bool(row.get("skip_reason"))
    return False


def phase_done(pid: str) -> bool:
    if pid == ms_id:
        return True
    if pid not in phase_by_id:
        return False
    for mid in phase_by_id[pid].get("matrix_ids", []):
        if not row_closed(mid):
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


open_closure = [rid for rid in closure_ids if rid not in permanent_skip and not row_closed(rid)]
illegal_skips = [
    rid
    for rid, r in items.items()
    if r.get("status") == "意図的スキップ"
    and rid not in permanent_skip
    and not r.get("skip_reason")
]
done_count = sum(1 for p in phases if phase_done(p["id"]))
phase_total = len(phases)


def matrix_predicate() -> bool:
    if goal != "platform":
        return False
    if open_closure:
        return False
    if illegal_skips:
        return False
    for p in phases:
        if not phase_done(p["id"]):
            return False
    for rid in permanent_skip:
        if not row_closed(rid):
            return False
    return True


def run_exit_gates() -> list[str]:
    failures: list[str] = []
    for gate in plan.get("exit_gates", []):
        gid = gate.get("id", "?")
        command = gate.get("cmd") or []
        if not command:
            continue
        proc = subprocess.run(command, cwd=root)
        if proc.returncode != 0:
            failures.append(f"{gid} exit={proc.returncode} cmd={' '.join(command)}")
    return failures


if cmd == "status":
    print(f"product_goal: {goal}")
    print(f"phases_done: {done_count}/{phase_total}")
    if open_closure:
        print(f"open_closure: {', '.join(sorted(open_closure))}")
    if illegal_skips:
        print(f"illegal_skips: {', '.join(sorted(illegal_skips))}")
    print(f"matrix_predicate: {'MET' if matrix_predicate() else 'open'}")
    print()
    for p in sorted(phases, key=lambda x: x.get("execution_serial_order", 999)):
        pid = p["id"]
        if phase_done(pid):
            st = "done"
        elif deps_satisfied(pid):
            st = "ready"
        else:
            st = "blocked"
        mids = ", ".join(p.get("matrix_ids", [])) or "—"
        print(f"  [{st:7}] {p.get('execution_serial_order', '?'):>2}  {pid}  ({mids})")
elif cmd == "exit-check":
    gate_failures = []
    if not matrix_predicate():
        gate_failures.append(
            f"matrix open_closure={open_closure} phases_done={done_count}/{phase_total}"
        )
    try:
        proc = subprocess.run(
            ["./tools/verify_house_style_execution_plan.sh"],
            cwd=root,
        )
        if proc.returncode != 0:
            gate_failures.append("verify_house_style_execution_plan.sh failed")
    except OSError as e:
        gate_failures.append(f"verify script: {e}")

    if matrix_predicate():
        gate_failures.extend(run_exit_gates())

    if gate_failures:
        print("EXIT_OPEN")
        for g in gate_failures:
            print(g)
        sys.exit(1)
    print("EXIT_MET")
else:
    print("usage: house_style_execution_ctl.sh [status|exit-check]", file=sys.stderr)
    sys.exit(1)
PY