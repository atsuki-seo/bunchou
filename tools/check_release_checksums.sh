#!/usr/bin/env bash
# Fail unless formula and WinGet checksums match a SHA256SUMS file.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SUMS=${1:-}
if [[ -z "$SUMS" || ! -f "$SUMS" ]]; then
  echo "usage: tools/check_release_checksums.sh path/to/SHA256SUMS" >&2
  exit 2
fi

need() {
  local file=$1
  local expect
  expect=$(awk -v f="$file" '$2==f {print $1}' "$SUMS")
  if [[ -z "$expect" ]]; then
    echo "missing $file in $SUMS" >&2
    exit 1
  fi
  printf '%s' "$expect"
}

check_text() {
  local path=$1
  local needle=$2
  if ! grep -F -q "$needle" "$path"; then
    echo "$path does not contain $needle" >&2
    exit 1
  fi
}

linux_x86=$(need bunchou-linux-x86_64.tar.gz)
linux_arm=$(need bunchou-linux-aarch64.tar.gz)
macos_arm=$(need bunchou-macos-arm64.tar.gz)
windows=$(need bunchou-windows-x86_64.zip)

check_text "$ROOT/packaging/homebrew/bunchou.rb" "$linux_x86"
check_text "$ROOT/packaging/homebrew/bunchou.rb" "$linux_arm"
check_text "$ROOT/packaging/homebrew/bunchou.rb" "$macos_arm"
windows_upper=$(echo "$windows" | tr '[:lower:]' '[:upper:]')
if ! grep -F -q "$windows" "$ROOT/packaging/winget/AtsukiSeo.Bunchou.installer.yaml" \
  && ! grep -F -q "$windows_upper" "$ROOT/packaging/winget/AtsukiSeo.Bunchou.installer.yaml"; then
  echo "WinGet installer SHA-256 does not match $windows" >&2
  exit 1
fi
echo "checksums match $SUMS"
