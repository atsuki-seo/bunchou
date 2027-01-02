#!/usr/bin/env bash
# Build a statically linked Linux bunchou with the Static Linux SDK.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
ARCH=${BUNCHOU_MUSL_ARCH:-$(uname -m)}
export BUNCHOU_MUSL_ARCH="$ARCH"
"$ROOT/tools/build_linux_static_deps.sh" >&2
if [[ -n "${BUNCHOU_DEPS_PREFIX:-}" ]]; then
  :
elif [[ "$ARCH" == x86_64 ]]; then
  export BUNCHOU_DEPS_PREFIX="$ROOT/.scratch/linux-static-deps"
else
  export BUNCHOU_DEPS_PREFIX="$ROOT/.scratch/linux-static-deps-$ARCH"
fi
export BUNCHOU_STATIC_DEPS=1
swift build -c release --product bunchou --swift-sdk "${ARCH}-swift-linux-musl" >&2
BIN="$ROOT/.build/out/Products/Release-staticlinux-${ARCH}/bunchou"
if [[ "$ARCH" == x86_64 ]]; then
  OUT="$ROOT/.scratch/bunchou-linux-static"
else
  OUT="$ROOT/.scratch/bunchou-linux-static-$ARCH"
fi
strip -o "$OUT" "$BIN"
echo "$OUT"
