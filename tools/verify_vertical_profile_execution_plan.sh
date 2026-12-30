#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 tools/verify_vertical_profile.py --gate
swift test
./tools/house_style_execution_ctl.sh exit-check