#!/usr/bin/env bash
# Create or refresh a GitHub Release from a directory of archives and SHA256SUMS.
set -euo pipefail

TAG=${1:-}
DIR=${2:-}
if [[ -z "$TAG" || -z "$DIR" || ! -d "$DIR" ]]; then
  echo "usage: tools/publish_github_release.sh vX.Y.Z asset-dir" >&2
  exit 2
fi
if [[ "$TAG" != v* ]]; then
  echo "release tag must start with v: $TAG" >&2
  exit 1
fi

assets=(
  "$DIR/bunchou-linux-x86_64.tar.gz"
  "$DIR/bunchou-linux-aarch64.tar.gz"
  "$DIR/bunchou-macos-arm64.tar.gz"
  "$DIR/bunchou-windows-x86_64.zip"
  "$DIR/bunchou-windows-aarch64.zip"
  "$DIR/SHA256SUMS"
)
for path in "${assets[@]}"; do
  if [[ ! -f "$path" ]]; then
    echo "missing $path" >&2
    exit 1
  fi
done

notes=$(cat <<EOF
Relocatable CLI archives. Unpack and run the README command in the archive directory.

Linux x86_64 and Linux aarch64 binaries are statically linked with the Static Linux SDK.
macOS arm64 bundles lib/ beside the binary and uses an ad hoc signature.
Windows x86_64 and Windows aarch64 place DLLs beside bunchou.exe.

Intel Mac is not in this release.
EOF
)

if gh release view "$TAG" >/dev/null 2>&1; then
  gh release upload "$TAG" "${assets[@]}" --clobber
  gh release edit "$TAG" --notes "$notes"
else
  gh release create "$TAG" "${assets[@]}" --title "Bunchou ${TAG#v}" --notes "$notes"
fi
echo "published $TAG"
