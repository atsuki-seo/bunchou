#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 tools/apply_spec_claims.py
python3 tools/gen_claim_manuscripts.py
if [[ -z "${BUNCHOU_VERIFY_BIN:-}" ]]; then
  swift build -c release
fi
python3 tools/check_tikz_coverage_matrix.py --implemented
python3 tools/audit_tikz_corpus_syntax.py
python3 tools/tikz_dual_render.py
python3 tools/tikz_live_oracle.py
python3 tools/verify_tikz_pdf_structure.py
python3 tools/tikz_cli_campaign.py
python3 tools/claim_cli_oracle.py tikz
python3 tools/tikz_inject_defects.py
swift test --filter tikzsetNamedStyleDashesLaterPath
swift test --filter hooksArrowDrawsStartHooksAndEndTip
