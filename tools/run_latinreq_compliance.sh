#!/usr/bin/env bash
# Compliance gate for the frozen LATINREQ range. Characterization stays in swift test.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
OUT=${1:-"$ROOT/.audit/latinreq-compliance"}
python3 tools/latinreq_scope.py --check
python3 tools/measure_latinreq.py --skip-build --out "$OUT" \
  --manuscript examples/english-paper-sample.bch \
  --manuscript examples/coverage-western.bch \
  --manuscript fixtures/latinreq/widow-probe.bch \
  --manuscript fixtures/latinreq/orphan-probe.bch \
  --manuscript fixtures/latinreq/punct-probe.bch
python3 tools/check_latinreq_oracles.py "$OUT/measure.json"
