#!/usr/bin/env bash
# Build the Windows release binary from the repository root.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
triplet=x64-windows
if [[ "$("$ROOT/tools/windows_machine.sh")" == aarch64 ]]; then
  triplet=arm64-windows
fi
export BUNCHOU_DEPS_PREFIX="C:/vcpkg/installed/${triplet}"
echo "PWD=$PWD"
command -v swift
swift package dump-package > /tmp/official-dump.json 2> /tmp/official-dump.err || true
echo "official_dump_bytes=$(wc -c < /tmp/official-dump.json)"
echo "official_dump_err_bytes=$(wc -c < /tmp/official-dump.err)"
cat /tmp/official-dump.err || true
set +e
swift build -c release --product bunchou > /tmp/official-build.log 2>&1
build_exit=$?
set -e
echo "official_build_exit=$build_exit"
cat /tmp/official-build.log
test "$build_exit" -eq 0
