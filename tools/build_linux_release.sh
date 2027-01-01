#!/usr/bin/env bash
# Build a statically linked Linux bunchou with the Static Linux SDK.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
"$ROOT/tools/build_linux_static_deps.sh"
export BUNCHOU_DEPS_PREFIX="$ROOT/.scratch/linux-static-deps"
export BUNCHOU_STATIC_DEPS=1
swift build -c release --product bunchou --swift-sdk x86_64-swift-linux-musl
BIN="$ROOT/.build/out/Products/Release-staticlinux-x86_64/bunchou"
strip -o "$ROOT/.scratch/bunchou-linux-static" "$BIN"
echo "$ROOT/.scratch/bunchou-linux-static"
