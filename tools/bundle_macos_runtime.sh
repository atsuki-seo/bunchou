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

resolve_dep() {
  local dep=$1
  local from=$2
  local base cand
  case "$dep" in
    /usr/lib/*|/System/*) return 1 ;;
    @rpath/*|@loader_path/*|@executable_path/*)
      base=${dep##*/}
      for cand in \
        "$(dirname "$from")/$base" \
        "$DIR/lib/$base" \
        "/opt/homebrew/lib/$base" \
        "/usr/local/lib/$base"
      do
        if [[ -f "$cand" ]]; then
          echo "$cand"
          return 0
        fi
      done
      cand=$(find /opt/homebrew/Cellar /opt/homebrew/opt /usr/local/opt /usr/local/Cellar \
        -type f -name "$base" 2>/dev/null | head -1 || true)
      if [[ -n "$cand" && -f "$cand" ]]; then
        echo "$cand"
        return 0
      fi
      echo "cannot resolve $dep from $from" >&2
      return 1
      ;;
    *)
      if [[ -f "$dep" ]]; then
        echo "$dep"
        return 0
      fi
      echo "missing dylib $dep" >&2
      return 1
      ;;
  esac
}

copy_deps() {
  local target=$1
  local dep resolved base
  while read -r dep; do
    case "$dep" in
      /usr/lib/*|/System/*) continue ;;
    esac
    resolved=$(resolve_dep "$dep" "$target")
    base=$(basename "$resolved")
    if [[ ! -f "$DIR/lib/$base" ]]; then
      cp "$resolved" "$DIR/lib/$base"
      chmod u+w "$DIR/lib/$base"
      install_name_tool -id "@rpath/$base" "$DIR/lib/$base"
      install_name_tool -add_rpath "@loader_path" "$DIR/lib/$base" 2>/dev/null || true
      copy_deps "$DIR/lib/$base"
    fi
    if [[ "$dep" != "@rpath/$base" ]]; then
      install_name_tool -change "$dep" "@rpath/$base" "$target"
    fi
  done < <(otool -L "$target" | awk 'NR>1 {print $1}')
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
