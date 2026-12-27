#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
./tools/verify_math_execution_plan.sh
./tools/math_execution_ctl.sh exit-check
swift test