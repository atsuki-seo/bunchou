#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 tools/gen_uml_coverage_matrix.py
python3 tools/apply_spec_claims.py
python3 tools/gen_claim_manuscripts.py
python3 tools/check_uml_coverage_matrix.py --implemented
swift test --filter umlCoverage
swift test --filter umlOraclesRejectWrongNotation
swift test --filter umlHollowMarksRejectFilledPaint
BIN="${BUNCHOU_VERIFY_BIN:-$ROOT/.build/release/bunchou}"
if [[ -z "${BUNCHOU_VERIFY_BIN:-}" ]]; then
  swift build -c release
fi
python3 tools/claim_cli_oracle.py uml
python3 tools/uml_ref_observe.py
PDF="${TMPDIR:-/tmp}/bunchou-uml-coverage-$$.pdf"
"$BIN" examples/coverage-uml.bch --style-path examples/styles -o "$PDF"
TEXT="$(pdftotext "$PDF" -)"
for needle in COV_UML_BODY "クラス図の注文と明細" "シーケンス図の挨拶" "+id: String" "order1 : Order"; do
  if ! grep -F -q "$needle" <<<"$TEXT"; then
    echo "FAIL missing needle $needle" >&2
    exit 1
  fi
done
echo "PASS cli-coverage-manuscript $PDF"
