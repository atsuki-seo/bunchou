#!/usr/bin/env bash
# Unpack a release archive and prove relocatable launch.
set -euo pipefail

ARCHIVE=${1:-}
OUT=${2:-}
if [[ -z "$ARCHIVE" || ! -f "$ARCHIVE" ]]; then
  echo "usage: tools/smoke_release_relocatable.sh path/to/archive.tar.gz|zip [outdir]" >&2
  exit 2
fi
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/zip_ops.sh"

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT
case "$ARCHIVE" in
  *.tar.gz|*.tgz) tar -C "$WORKDIR" -xzf "$ARCHIVE" ;;
  *.zip) extract_zip "$ARCHIVE" "$WORKDIR" ;;
  *) echo "unsupported archive: $ARCHIVE" >&2; exit 2 ;;
esac

PREFIX=$(find "$WORKDIR" -mindepth 1 -maxdepth 1 -type d | head -1)
EXE=bunchou
if [[ -f "$PREFIX/bunchou.exe" ]]; then
  EXE=bunchou.exe
fi

if [[ -n "$OUT" ]]; then
  mkdir -p "$OUT"
  : > "$OUT/relocatable.txt"
fi

record() {
  echo "$*"
  if [[ -n "$OUT" ]]; then
    echo "$*" >> "$OUT/relocatable.txt"
  fi
}

fail() {
  echo "relocatable smoke failed: $*" >&2
  exit 1
}

check_pdf() {
  local pdf=$1
  [[ -s "$pdf" ]] || fail "no PDF at $pdf"
  grep -a -q '%PDF' "$pdf" || fail "not a PDF: $pdf"
  grep -a -q '/Type /Page' "$pdf" || fail "no page object: $pdf"
  grep -a -q '/FontFile' "$pdf" || fail "body fonts are not embedded: $pdf"
  grep -a -q 'CMR10' "$pdf" || fail "decay.pdf figure fonts missing: $pdf"
}

path_for_prefix() {
  local prefix=$1
  if [[ "$(uname -s)" == MINGW* || "$(uname -s)" == MSYS* || "$(uname -s)" == CYGWIN* || "$(uname -s)" == Windows_NT ]]; then
    printf '%s' "$prefix"
  else
    printf '%s' "$prefix:/usr/bin:/bin"
  fi
}

run_from() {
  local cwd=$1
  local path=$2
  shift 2
  mkdir -p "$cwd"
  (
    cd "$cwd"
    env -i PATH="$path" HOME="$WORKDIR" TMPDIR="$WORKDIR" \
      SYSTEMROOT="${SYSTEMROOT:-C:\\Windows}" WINDIR="${WINDIR:-C:\\Windows}" \
      PATHEXT="${PATHEXT:-.COM;.EXE;.BAT;.CMD}" \
      "$@"
  )
}

test -x "$PREFIX/$EXE" || test -f "$PREFIX/$EXE" || fail "missing $EXE"
test -d "$PREFIX/fonts" || fail "missing fonts beside $EXE"
test -d "$PREFIX/Bunchou_BunchouCore.bundle" || fail "missing Bunchou_BunchouCore.bundle beside $EXE"
test -d "$PREFIX/examples" || fail "missing examples beside $EXE"

mkdir -p "$PREFIX/output"
run_from "$PREFIX" "$(path_for_prefix "$PREFIX")" \
  "./$EXE" examples/coverage-journal-tight.bch --style-path examples/styles \
  -o output/coverage-journal-tight.pdf
check_pdf "$PREFIX/output/coverage-journal-tight.pdf"
record "item1_readme_cwd_unpack PASS"

CWD2="$WORKDIR/cwd-elsewhere"
mkdir -p "$WORKDIR/out2"
run_from "$CWD2" "$(path_for_prefix "$PREFIX")" \
  "$EXE" "$PREFIX/examples/coverage-journal-tight.bch" \
  --style-path "$PREFIX/examples/styles" \
  -o "$WORKDIR/out2/coverage-journal-tight.pdf"
check_pdf "$WORKDIR/out2/coverage-journal-tight.pdf"
record "item2_path_real_cwd_elsewhere PASS"

MOVED="$WORKDIR/moved-prefix"
mv "$PREFIX" "$MOVED"
PREFIX=$MOVED
CWD3="$WORKDIR/cwd-after-move"
mkdir -p "$WORKDIR/out3"
run_from "$CWD3" "$(path_for_prefix "$PREFIX")" \
  "$EXE" "$PREFIX/examples/coverage-journal-tight.bch" \
  --style-path "$PREFIX/examples/styles" \
  -o "$WORKDIR/out3/coverage-journal-tight.pdf"
check_pdf "$WORKDIR/out3/coverage-journal-tight.pdf"
record "item3_prefix_moved PASS"

record "relocatable smoke ok: $ARCHIVE"
