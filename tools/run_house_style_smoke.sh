#!/usr/bin/env bash
# Typeset reference-profile manuscripts and check acceptance.md T5–T8 + verify_paper.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
BIN="${BUNCHOU_BIN:-$ROOT/.build/release/bunchou}"
STYLE_PATH="$ROOT/examples/styles"
SCRATCH="${TMPDIR:-/tmp}/bunchou-house-smoke-${RUN_ID:-$$}"
mkdir -p "$SCRATCH"

if [[ ! -x "$BIN" ]]; then
  swift build -c release >/dev/null
fi

typeset_one() {
  local ms="$1" pdf="$2" extra="${3:-}"
  # shellcheck disable=SC2086
  "$BIN" "$ms" --style-path "$STYLE_PATH" $extra -o "$pdf"
}

fail() {
  echo "run_house_style_smoke: $*" >&2
  exit 1
}

check_pdffonts() {
  local pdf="$1"
  python3 - "$pdf" << 'PY'
import subprocess, sys
pdf = sys.argv[1]
out = subprocess.check_output(["pdffonts", pdf], text=True)
lines = [
    ln
    for ln in out.splitlines()
    if ln and not ln.startswith("name") and "---" not in ln and "+" in ln.split()[0]
]
for ln in lines:
    parts = ln.split()
    if len(parts) < 6:
        continue
    emb, sub = parts[-4], parts[-3]
    if emb != "yes":
        print("not embedded:", ln, file=sys.stderr)
        sys.exit(1)
    if "CID" in ln and sub == "no":
        print("CID subset no:", ln, file=sys.stderr)
        sys.exit(1)
PY
}

trim_is_a4() {
  local pdf="$1"
  python3 - "$pdf" << 'PY'
import re, subprocess, sys
pdf = sys.argv[1]
boxed = subprocess.check_output(["pdfinfo", "-box", pdf], text=True)
m = re.search(r"TrimBox:\s+([\d.+-]+)\s+([\d.+-]+)\s+([\d.+-]+)\s+([\d.+-]+)", boxed)
if not m:
    sys.exit(1)
w = float(m.group(3)) - float(m.group(1))
h = float(m.group(4)) - float(m.group(2))
if abs(w - 595.28) < 0.06 and abs(h - 841.89) < 0.06:
    sys.exit(0)
sys.exit(1)
PY
}

check_taikai_pdf() {
  local pdf="$1"
  local info fonts size
  info=$(pdfinfo "$pdf")
  fonts=$(pdffonts "$pdf")
  trim_is_a4 "$pdf" || fail "taikai TrimBox not A4 submission $pdf"
  echo "$info" | grep -qi "Encrypted:.*no" || fail "taikai encryption $pdf"
  size=$(wc -c <"$pdf")
  (( size <= 2 * 1024 * 1024 )) || fail "taikai size $size bytes"
  check_pdffonts "$pdf" || fail "taikai fonts $pdf"
  local txt
  txt=$(pdftotext -layout "$pdf" -)
  [[ -n "${txt// }" ]] || fail "taikai text empty"
}

echo "scratch: $SCRATCH"

typeset_one "$ROOT/examples/paper-sample.txt" "$SCRATCH/paper-sample.pdf"
python3 "$ROOT/tools/verify_paper.py" "$SCRATCH/paper-sample.pdf"
check_pdffonts "$SCRATCH/paper-sample.pdf"

typeset_one "$ROOT/examples/article-2col-tight-repr.txt" "$SCRATCH/article-2col-tight-repr.pdf"
check_pdffonts "$SCRATCH/article-2col-tight-repr.pdf"

typeset_one "$ROOT/examples/article-2col-compact-repr.txt" "$SCRATCH/article-2col-compact-repr.pdf"
check_pdffonts "$SCRATCH/article-2col-compact-repr.pdf"

for profile in article-2col-tight article-2col-compact; do
  python3 "$ROOT/tools/gen_layout_fill.py" "$profile" >/dev/null
  fill_ms="$ROOT/examples/layout-fill-${profile}.txt"
  fill_pdf="$SCRATCH/layout-fill-${profile}.pdf"
  typeset_one "$fill_ms" "$fill_pdf"
  python3 "$ROOT/tools/measure_house.py" --layout "$profile" "$fill_pdf" || fail "measure_house --layout $profile"
done

if [[ -f "$ROOT/examples/article-repr.txt" ]]; then
  typeset_one "$ROOT/examples/article-repr.txt" "$SCRATCH/article-repr.pdf"
  check_pdffonts "$SCRATCH/article-repr.pdf"
fi

TAIKAI_MS="$ROOT/examples/article-taikai-2pp.txt"
if [[ -f "$TAIKAI_MS" ]]; then
  typeset_one "$TAIKAI_MS" "$SCRATCH/article-taikai-2pp.pdf"
  pages=$(pdfinfo "$SCRATCH/article-taikai-2pp.pdf" | awk '/^Pages:/ {print $2}')
  [[ "$pages" == "2" ]] || fail "expected 2 pages, got $pages"
  check_taikai_pdf "$SCRATCH/article-taikai-2pp.pdf"
fi

echo "run_house_style_smoke: OK"