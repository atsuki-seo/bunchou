#!/usr/bin/env bash
# Install FreeType and HarfBuzz for the Windows release-smoke job.
set -euo pipefail

downloads=${VCPKG_DOWNLOADS:-/c/vcpkg/downloads}
archive="$downloads/freetype-freetype-VER-2-15-0.tar.gz"
url="https://github.com/freetype/freetype/archive/refs/tags/VER-2-15-0.tar.gz"
expect="ee8e234a8cf13b89698480e4805516ace966d94ffa8054825ba3bc3f28069fba51a7939b7ec3e99ec6cbb18519be5b74840f16faefcf58eff24911f777866905"

mkdir -p "$downloads"
curl -fL --retry 3 -o "$archive" "$url"
got=$(sha512sum "$archive" | tr -d '\r' | awk '{print $1}')
got=${got#\\}
if [[ "$got" != "$expect" ]]; then
  echo "SHA-512 mismatch for FreeType archive: $got" >&2
  exit 1
fi
echo "SHA-512 ok $got"
triplet=x64-windows
if [[ "$("$(dirname "$0")/windows_machine.sh")" == aarch64 ]]; then
  triplet=arm64-windows
fi
vcpkg install freetype harfbuzz --triplet "$triplet"
