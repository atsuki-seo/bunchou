#!/usr/bin/env bash
# Compliance gate for the frozen JLREQ range. Characterization tests stay in swift test.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
OUT=${1:-"$ROOT/.audit/jlreq-compliance"}
python3 tools/jlreq_scope.py --check
python3 tools/measure_jlreq.py --skip-build --skip-tex --out "$OUT"
python3 tools/check_jlreq_oracles.py "$OUT/measure.json"
