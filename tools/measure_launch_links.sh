#!/usr/bin/env bash
# Record symlink, wrapper, and Windows DLL-search observations for a packed prefix.
# A failed symlink launch is an observation, not a smoke failure.
set -euo pipefail

ARCHIVE=${1:-}
OUT=${2:-}
if [[ -z "$ARCHIVE" || ! -f "$ARCHIVE" || -z "$OUT" ]]; then
  echo "usage: tools/measure_launch_links.sh path/to/archive.tar.gz|zip outdir" >&2
  exit 2
fi
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/zip_ops.sh"

mkdir -p "$OUT"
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

OBS="$OUT/launch-links.txt"
: > "$OBS"
record() { echo "$*" | tee -a "$OBS"; }

pdf_ok() {
  local pdf=$1
  [[ -s "$pdf" ]] || return 1
  grep -a -q '%PDF' "$pdf" || return 1
  grep -a -q '/Type /Page' "$pdf" || return 1
  grep -a -q '/FontFile' "$pdf" || return 1
  grep -a -q 'CMR10' "$pdf" || return 1
}

path_join() {
  local first=$1
  if [[ "$(uname -s)" == MINGW* || "$(uname -s)" == MSYS* || "$(uname -s)" == CYGWIN* || "$(uname -s)" == Windows_NT ]]; then
    printf '%s' "$first"
  else
    printf '%s' "$first:/usr/bin:/bin"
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

try_launch() {
  local label=$1
  local path=$2
  local pdf="$WORKDIR/${label}.pdf"
  local err="$WORKDIR/${label}.stderr"
  set +e
  run_from "$WORKDIR/cwd-$label" "$path" \
    "$EXE" "$PREFIX/examples/coverage-journal-tight.bch" \
    --style-path "$PREFIX/examples/styles" -o "$pdf" \
    >"$WORKDIR/${label}.stdout" 2>"$err"
  local rc=$?
  set -e
  if [[ "$rc" -eq 0 ]] && pdf_ok "$pdf"; then
    record "$label PASS exit=0"
  else
    record "$label FAIL exit=$rc stderr=$(tr '\n' ' ' < "$err")"
  fi
}

record "host=$(uname -s) $(uname -m)"
record "prefix=$PREFIX"
record "exe=$EXE"

UNAME=$(uname -s)
case "$UNAME" in
  Darwin)
    record "=== otool -l rpath ==="
    otool -l "$PREFIX/$EXE" | awk '/LC_RPATH/,/^$/' | tee -a "$OBS"
    if otool -l "$PREFIX/$EXE" | grep -q '@executable_path/lib'; then
      record "rpath_executable_path_lib PRESENT"
    else
      record "rpath_executable_path_lib ABSENT"
    fi
    ;;
  MINGW*|MSYS*|CYGWIN*|Windows_NT)
    record "=== dll beside exe ==="
    ls "$PREFIX"/*.dll 2>/dev/null | tee -a "$OBS" || record "no dll beside exe"
    ;;
esac

# Real binary on PATH, cwd elsewhere. This is the relocatable baseline.
try_launch real_path "$(path_join "$PREFIX")"

BINDIR="$WORKDIR/bindir"
mkdir -p "$BINDIR"
SYMLINK_OK=0
if ln -s "$PREFIX/$EXE" "$BINDIR/$EXE" 2>"$WORKDIR/ln.stderr"; then
  if [[ -L "$BINDIR/$EXE" ]]; then
    SYMLINK_OK=1
    record "symlink_created yes"
  else
    record "symlink_created no ln produced a non-symlink"
  fi
else
  record "symlink_created no $(tr '\n' ' ' < "$WORKDIR/ln.stderr")"
fi

if [[ "$UNAME" == MINGW* || "$UNAME" == MSYS* || "$UNAME" == CYGWIN* || "$UNAME" == Windows_NT ]]; then
  if command -v cmd.exe >/dev/null 2>&1; then
    WIN_LINK=$(cygpath -aw "$BINDIR/$EXE")
    WIN_TARGET=$(cygpath -aw "$PREFIX/$EXE")
    set +e
    cmd.exe /c "mklink \"$WIN_LINK\" \"$WIN_TARGET\"" >"$WORKDIR/mklink.stdout" 2>"$WORKDIR/mklink.stderr"
    mkrc=$?
    set -e
    record "mklink exit=$mkrc $(tr '\n' ' ' < "$WORKDIR/mklink.stdout") $(tr '\n' ' ' < "$WORKDIR/mklink.stderr")"
    if [[ -e "$BINDIR/$EXE" ]]; then
      SYMLINK_OK=1
    fi
  else
    record "mklink skipped cmd.exe absent"
  fi
fi

if [[ "$SYMLINK_OK" -eq 1 ]]; then
  try_launch bindir_symlink "$(path_join "$BINDIR")"
else
  record "bindir_symlink INCONCLUSIVE symlink was not created"
fi

WRAPDIR="$WORKDIR/wrapdir"
mkdir -p "$WRAPDIR"
if [[ "$EXE" == bunchou.exe ]]; then
  cat > "$WRAPDIR/bunchou.cmd" <<EOF
@echo off
"$PREFIX/$EXE" %*
EOF
  record "wrapper_kind cmd"
  try_launch wrapper_cmd "$(path_join "$WRAPDIR")"
else
  cat > "$WRAPDIR/$EXE" <<EOF
#!/bin/sh
exec "$PREFIX/$EXE" "\$@"
EOF
  chmod +x "$WRAPDIR/$EXE"
  record "wrapper_kind shell_exec"
  try_launch wrapper_exec "$(path_join "$WRAPDIR")"
fi

record "done"
