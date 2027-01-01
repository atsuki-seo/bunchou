#!/usr/bin/env bash
# Measure whether Windows Swift can link and dump this package manifest.
set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
echo "PATH=$PATH"
command -v swift || true
command -v swiftc || true
command -v lld-link || true
command -v link || true
echo "SDKROOT=${SDKROOT:-}"
echo "INCLUDE=${INCLUDE:-}"
echo "LIB=${LIB:-}"

printf 'print("hello")\n' > "$WORK/hello.swift"
swiftc "$WORK/hello.swift" -o "$WORK/hello.exe"
echo "swiftc_exit=$?"
if [[ -f "$WORK/hello.exe" ]]; then
  "$WORK/hello.exe"
  echo "hello_exit=$?"
fi

(
  cd "$ROOT"
  swift package dump-package > "$WORK/dump.json" 2> "$WORK/dump.err"
  echo "dump_exit=$?"
)
wc -c "$WORK/dump.json" "$WORK/dump.err" || true
cat "$WORK/dump.err" || true

MIN=$(mktemp -d)
(
  cd "$MIN"
  swift package init --type executable --name Probe
  swift package dump-package > dump.json 2> dump.err
  echo "min_dump_exit=$?"
  wc -c dump.json dump.err || true
  cat dump.err || true
)

vsdev=$(find "/c/Program Files/Microsoft Visual Studio" -name VsDevCmd.bat | head -1)
echo "VsDevCmd=${vsdev:-}"
if [[ -n "$vsdev" ]]; then
  bat=$(mktemp --suffix=.bat)
  {
    printf '@echo off\r\n'
    printf 'call "%s" -arch=amd64 -host_arch=amd64\r\n' "$(cygpath -w "$vsdev")"
    printf 'cd /d "%s"\r\n' "$(cygpath -w "$ROOT")"
    printf 'swift package dump-package\r\n'
  } > "$bat"
  MSYS2_ARG_CONV_EXCL='*' cmd.exe /c "$(cygpath -w "$bat")" > "$WORK/cmd-dump.json" 2> "$WORK/cmd-dump.err"
  echo "cmd_dump_exit=$?"
  wc -c "$WORK/cmd-dump.json" "$WORK/cmd-dump.err" || true
  cat "$WORK/cmd-dump.err" || true
  rm -f "$bat"
fi

rm -rf "$WORK" "$MIN"
exit 0
