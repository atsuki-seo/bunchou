#!/usr/bin/env bash
# Copy non-system dylibs next to a macOS bunchou binary and rewrite load paths.
set -euo pipefail
BIN=${1:-}
if [[ -z "$BIN" || ! -x "$BIN" ]]; then
  echo "usage: tools/bundle_macos_runtime.sh /path/to/bunchou" >&2
  exit 2
fi
DIR=$(cd "$(dirname "$BIN")" && pwd)
mkdir -p "$DIR/lib"
install_name_tool -add_rpath "@executable_path/lib" "$BIN" 2>/dev/null || true

copy_deps() {
  local target=$1
  otool -L "$target" | awk 'NR>1 {print $1}' | while read -r dep; do
    case "$dep" in
      /usr/lib/*|/System/*|@rpath/*|@executable_path/*|@loader_path/*) continue ;;
    esac
    local base
    base=$(basename "$dep")
    if [[ ! -f "$DIR/lib/$base" ]]; then
      cp "$dep" "$DIR/lib/$base"
      chmod u+w "$DIR/lib/$base"
      install_name_tool -id "@rpath/$base" "$DIR/lib/$base"
      copy_deps "$DIR/lib/$base"
    fi
    install_name_tool -change "$dep" "@rpath/$base" "$target"
  done
}

copy_deps "$BIN"

# install_name_tool invalidates the linker signature. Apple Silicon will not
# start an arm64 Mach-O whose signature no longer matches the file.
if [[ -d "$DIR/lib" ]]; then
  for dylib in "$DIR/lib/"*; do
    [[ -f "$dylib" ]] || continue
    codesign --force --sign - "$dylib"
  done
fi
codesign --force --sign - "$BIN"
codesign --verify --strict "$BIN"

echo "bundled macOS runtime into $DIR/lib"
otool -L "$BIN"
codesign -dv --verbose=2 "$BIN" 2>&1 | sed -n '1,20p'
