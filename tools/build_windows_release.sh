#!/usr/bin/env bash
# Build the Windows release binary from the repository root.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
machine=$("$ROOT/tools/windows_machine.sh")
triplet=x64-windows
vsarch=amd64
if [[ "$machine" == aarch64 ]]; then
  triplet=arm64-windows
  vsarch=arm64
fi
export BUNCHOU_DEPS_PREFIX="C:/vcpkg/installed/${triplet}"
echo "PWD=$PWD"
command -v swift

# Git Bash on windows-11-arm leaves CDispatch unable to see MSVC stdint.h.
# The same package dumps once VsDevCmd has prepared the ARM64 developer prompt.
run_swift() {
  if [[ "$machine" != aarch64 ]]; then
    swift "$@"
    return
  fi
  local vsdev bat status
  vsdev=$(find "/c/Program Files/Microsoft Visual Studio" -name VsDevCmd.bat | head -1)
  if [[ -z "$vsdev" ]]; then
    echo "VsDevCmd.bat not found" >&2
    return 1
  fi
  bat=$(mktemp --suffix=.bat)
  {
    printf '@echo off\r\n'
    printf 'call "%s" -arch=%s -host_arch=%s >nul\r\n' "$(cygpath -w "$vsdev")" "$vsarch" "$vsarch"
    printf 'cd /d "%s"\r\n' "$(cygpath -w "$ROOT")"
    printf 'set "BUNCHOU_DEPS_PREFIX=%s"\r\n' "$BUNCHOU_DEPS_PREFIX"
    if [[ -n "${SDKROOT:-}" ]]; then
      printf 'set "SDKROOT=%s"\r\n' "$SDKROOT"
    fi
    printf 'swift'
    printf ' %s' "$@"
    printf '\r\n'
  } > "$bat"
  set +e
  MSYS2_ARG_CONV_EXCL='*' cmd.exe /c "$(cygpath -w "$bat")"
  status=$?
  set -e
  rm -f "$bat"
  return "$status"
}

run_swift package dump-package > /tmp/official-dump.json 2> /tmp/official-dump.err || true
echo "official_dump_bytes=$(wc -c < /tmp/official-dump.json)"
echo "official_dump_err_bytes=$(wc -c < /tmp/official-dump.err)"
cat /tmp/official-dump.err || true
set +e
run_swift build -c release --product bunchou > /tmp/official-build.log 2>&1
build_exit=$?
set -e
echo "official_build_exit=$build_exit"
cat /tmp/official-build.log
test "$build_exit" -eq 0
