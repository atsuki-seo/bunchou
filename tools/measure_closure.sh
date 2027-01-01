#!/usr/bin/env bash
# Record the README bunchou command's binary dependencies and child processes.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
BIN=${1:-}
OUT=${2:-"$ROOT/.audit/release-closure/measure"}
MS=${3:-"$ROOT/examples/coverage-journal-tight.bch"}
STYLE=${4:-"$ROOT/examples/styles"}
if [[ -z "$BIN" || ! -e "$BIN" ]]; then
  echo "usage: tools/measure_closure.sh /path/to/bunchou [outdir]" >&2
  exit 2
fi

mkdir -p "$OUT"
UNAME=$(uname -s)
{
  echo "=== host ==="
  uname -a
  echo "=== binary ==="
  file "$BIN" || true
  case "$UNAME" in
    Linux)
      echo "=== ldd ==="
      ldd "$BIN" || true
      echo "=== readelf -d ==="
      readelf -d "$BIN" || true
      echo "=== static archives ==="
      ls -l /usr/lib/libfreetype.a /usr/lib/libharfbuzz.a 2>&1 || true
      ;;
    Darwin)
      echo "=== otool -L ==="
      otool -L "$BIN" || true
      echo "=== otool -l rpath ==="
      otool -l "$BIN" | awk '/LC_RPATH/,/^$/' || true
      echo "=== codesign ==="
      codesign -dv --verbose=4 "$BIN" 2>&1 || true
      codesign --verify --strict --verbose=2 "$BIN" 2>&1 || true
      ;;
    MINGW*|MSYS*|CYGWIN*|Windows_NT)
      echo "=== dependents ==="
      if command -v dumpbin >/dev/null 2>&1; then
        dumpbin -dependents "$BIN" || true
      elif command -v llvm-readobj >/dev/null 2>&1; then
        llvm-readobj --coff-imports "$BIN" || true
      else
        echo "dumpbin and llvm-readobj absent"
      fi
      ;;
  esac
} > "$OUT/binary.txt"

WRAP="$OUT/wrappers"
REAL="$OUT/real"
mkdir -p "$WRAP" "$REAL"
: > "$OUT/exec.log"

wrap_one() {
  local name=$1
  local found
  found=$(command -v "$name" || true)
  [[ -n "$found" ]] || return 0
  cp -aL "$found" "$REAL/$name" 2>/dev/null || cp "$found" "$REAL/$name"
  cat > "$WRAP/$name" <<EOF
#!/bin/sh
printf '%s\t%s\t%s\n' "\$(date -Iseconds)" "$name" "\$*" >> "$OUT/exec.log"
exec "$REAL/$name" "\$@"
EOF
  chmod +x "$WRAP/$name"
}

for name in python3 python python3.14 pdfinfo gs sha256sum; do
  wrap_one "$name"
done

PDF="$OUT/readme.pdf"
rm -f "$PDF"
set +e
PATH="$WRAP:$PATH" "$BIN" "$MS" --style-path "$STYLE" -o "$PDF"
rc=$?
set -e
echo "$rc" > "$OUT/exit"
echo "exit=$rc" > "$OUT/summary.txt"
if [[ -s "$PDF" ]]; then
  echo "pdf_bytes=$(wc -c < "$PDF")" >> "$OUT/summary.txt"
else
  echo "pdf=none" >> "$OUT/summary.txt"
fi
echo "=== child processes ===" >> "$OUT/summary.txt"
cat "$OUT/exec.log" >> "$OUT/summary.txt"
echo "wrote $OUT"
