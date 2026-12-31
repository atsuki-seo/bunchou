#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 tools/gen_uml_coverage_matrix.py
python3 tools/check_uml_coverage_matrix.py --implemented
swift test --filter umlCoverage
swift test --filter umlOraclesRejectWrongNotation
BIN="${BUNCHOU_VERIFY_BIN:-$ROOT/.build/release/bunchou}"
if [[ ! -x "$BIN" ]]; then
  swift build -c release
fi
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
