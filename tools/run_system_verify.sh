#!/usr/bin/env bash
# Full pipeline system test: corpus typeset, all-page PNGs, preflight, geometry, math/TikZ gates.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
RUN_ID="${RUN_ID:-system-$(date +%Y%m%d-%H%M%S)}"
PROOF="$ROOT/output/verify-proof/$RUN_ID"
export RUN_ID

BIN="${BUNCHOU_BIN:-$ROOT/.build/release/bunchou}"
if [[ ! -x "$BIN" ]]; then
  swift build -c release
fi

python3 "$ROOT/tools/verify_system_pipeline.py" "$PROOF"