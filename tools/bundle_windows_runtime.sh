#!/usr/bin/env bash
# Copy FreeType and HarfBuzz DLLs next to bunchou.exe.
set -euo pipefail
BIN=${1:-}
if [[ -z "$BIN" || ! -f "$BIN" ]]; then
  echo "usage: tools/bundle_windows_runtime.sh /path/to/bunchou.exe" >&2
  exit 2
fi
DIR=$(cd "$(dirname "$BIN")" && pwd)
PREFIX=${BUNCHOU_DEPS_PREFIX:-}
search=()
if [[ -n "$PREFIX" ]]; then
  search+=("$PREFIX/bin" "$PREFIX/lib")
fi
search+=(
  "/c/vcpkg/installed/x64-windows/bin"
  "/c/tools/vcpkg/installed/x64-windows/bin"
  "C:/vcpkg/installed/x64-windows/bin"
  "C:/tools/vcpkg/installed/x64-windows/bin"
)
copied=0
for dir in "${search[@]}"; do
  [[ -d "$dir" ]] || continue
  for dll in "$dir"/*.dll; do
    [[ -f "$dll" ]] || continue
    case "$(basename "$dll")" in
      freetype*.dll|harfbuzz*.dll|zlib*.dll|libpng*.dll|bz2*.dll|brotli*.dll|libglib*.dll|libintl*.dll|iconv*.dll|pcre2*.dll|graphite2*.dll)
        cp "$dll" "$DIR/"
        copied=1
        ;;
    esac
  done
done
if [[ "$copied" -eq 0 ]]; then
  echo "no FreeType/HarfBuzz DLLs found to bundle" >&2
  exit 1
fi
echo "bundled Windows runtime DLLs into $DIR"
ls "$DIR"/*.dll
