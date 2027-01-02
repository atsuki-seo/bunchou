#!/usr/bin/env bash
# Copy the five published archives out of smoke artifacts and write SHA256SUMS.
set -euo pipefail

ROOT_DIR=${1:-}
OUT=${2:-}
if [[ -z "$ROOT_DIR" || ! -d "$ROOT_DIR" || -z "$OUT" ]]; then
  echo "usage: tools/collect_release_assets.sh artifact-root outdir" >&2
  exit 2
fi

mkdir -p "$OUT"
archives=(
  bunchou-linux-x86_64.tar.gz
  bunchou-linux-aarch64.tar.gz
  bunchou-macos-arm64.tar.gz
  bunchou-windows-x86_64.zip
  bunchou-windows-aarch64.zip
)

for name in "${archives[@]}"; do
  found=$(find "$ROOT_DIR" -type f -name "$name" | head -1)
  if [[ -z "$found" ]]; then
    echo "missing $name under $ROOT_DIR" >&2
    exit 1
  fi
  cp "$found" "$OUT/$name"
done

(
  cd "$OUT"
  sha256sum "${archives[@]}" > SHA256SUMS
)
echo "collected ${#archives[@]} archives into $OUT"
cat "$OUT/SHA256SUMS"
