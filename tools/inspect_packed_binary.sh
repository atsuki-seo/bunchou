#!/usr/bin/env bash
# Fail unless a packed release binary can load without Homebrew or vcpkg.
set -euo pipefail

BIN=${1:-}
OUT=${2:-}
if [[ -z "$BIN" || ! -e "$BIN" ]]; then
  echo "usage: tools/inspect_packed_binary.sh /path/to/bunchou [outdir]" >&2
  exit 2
fi

DIR=$(cd "$(dirname "$BIN")" && pwd)
UNAME=$(uname -s)
export LC_ALL=C
if [[ -n "$OUT" ]]; then
  mkdir -p "$OUT"
  : > "$OUT/inspect.txt"
fi

record() {
  if [[ -n "$OUT" ]]; then
    cat >> "$OUT/inspect.txt"
  else
    cat
  fi
}

fail() {
  echo "inspect failed: $*" >&2
  exit 1
}

{
  echo "=== host ==="
  uname -a
  echo "=== binary ==="
  file "$BIN" || true
} | record

case "$UNAME" in
  Linux)
    {
      echo "=== ldd ==="
      ldd "$BIN" 2>&1 || true
      echo "=== readelf -d ==="
      readelf -d "$BIN" 2>&1 || true
    } | record
    if readelf -d "$BIN" 2>/dev/null | grep -q 'NEEDED'; then
      fail "Linux release binary still has a dynamic NEEDED entry"
    fi
    if ! file "$BIN" | grep -q 'statically linked'; then
      fail "Linux release binary is not statically linked"
    fi
    ;;
  Darwin)
    {
      echo "=== otool -L ==="
      otool -L "$BIN"
      echo "=== otool -l rpath ==="
      otool -l "$BIN" | awk '/LC_RPATH/,/^$/'
      echo "=== codesign ==="
      codesign -dv --verbose=4 "$BIN" 2>&1 || true
      echo "=== codesign verify ==="
      codesign --verify --strict --verbose=2 "$BIN" 2>&1 || true
      if [[ -d "$DIR/lib" ]]; then
        echo "=== bundled dylibs ==="
        for dylib in "$DIR/lib/"*; do
          [[ -f "$dylib" ]] || continue
          echo "-- $dylib"
          otool -L "$dylib"
        done
      fi
    } | record
    if otool -L "$BIN" | grep -E -q '/opt/homebrew|/usr/local'; then
      fail "packed macOS binary still names Homebrew or /usr/local"
    fi
    while read -r dep; do
      case "$dep" in
        @rpath/*)
          base=${dep##*/}
          if [[ ! -f "$DIR/lib/$base" ]]; then
            fail "packed macOS binary needs $base beside it"
          fi
          ;;
      esac
    done < <(otool -L "$BIN" | awk 'NR>1 {print $1}')
    if [[ -d "$DIR/lib" ]]; then
      for dylib in "$DIR/lib/"*; do
        [[ -f "$dylib" ]] || continue
        if otool -L "$dylib" | grep -E -q '/opt/homebrew|/usr/local'; then
          fail "bundled dylib $dylib still names Homebrew or /usr/local"
        fi
        while read -r dep; do
          case "$dep" in
            @rpath/*)
              base=${dep##*/}
              if [[ ! -f "$DIR/lib/$base" ]]; then
                fail "bundled dylib $dylib needs $base beside it"
              fi
              ;;
          esac
        done < <(otool -L "$dylib" | awk 'NR>1 {print $1}')
      done
    fi
    if ! codesign --verify --strict "$BIN" >/dev/null 2>&1; then
      fail "packed macOS binary failed codesign --verify --strict"
    fi
    if ! codesign -dv "$BIN" 2>&1 | grep -q 'Signature=adhoc'; then
      fail "packed macOS binary is not ad-hoc signed"
    fi
    ;;
  MINGW*|MSYS*|CYGWIN*|Windows_NT)
    IMPORTS=$(mktemp)
    trap 'rm -f "$IMPORTS"' EXIT
    if command -v dumpbin >/dev/null 2>&1; then
      dumpbin -dependents "$BIN" > "$IMPORTS"
    elif command -v llvm-readobj >/dev/null 2>&1; then
      llvm-readobj --coff-imports "$BIN" > "$IMPORTS"
    else
      fail "dumpbin and llvm-readobj absent"
    fi
    {
      echo "=== dependents ==="
      cat "$IMPORTS"
      echo "=== beside exe ==="
      ls -l "$DIR"/*.dll 2>/dev/null || true
    } | record
    missing=0
    while read -r dll; do
      [[ -n "$dll" ]] || continue
      lower=$(echo "$dll" | tr '[:upper:]' '[:lower:]')
      case "$lower" in
        kernel32.dll|user32.dll|gdi32.dll|advapi32.dll|shell32.dll|ole32.dll|oleaut32.dll|uuid.dll|ws2_32.dll|bcrypt.dll|crypt32.dll|secur32.dll|ntdll.dll|msvcrt.dll|ucrtbase.dll|vcruntime*.dll|msvcp*.dll|api-ms-*.dll|setupapi.dll|cfgmgr32.dll|powrprof.dll|winmm.dll|imm32.dll|shlwapi.dll|comdlg32.dll|comctl32.dll|normaliz.dll|dnsapi.dll|iphlpapi.dll|userenv.dll|version.dll|winhttp.dll|rpcrt4.dll|sechost.dll|bcryptprimitives.dll|kernelbase.dll)
          continue
          ;;
      esac
      if [[ ! -f "$DIR/$dll" && ! -f "$DIR/$lower" ]]; then
        echo "missing bundled DLL: $dll" >&2
        missing=1
      fi
    done < <(awk '
      /Dump of file/ { next }
      /\.dll$/ { print $1 }
      /Name: / { print $2 }
    ' "$IMPORTS")
    if [[ "$missing" -ne 0 ]]; then
      fail "packed Windows binary imports a DLL that is not beside the exe"
    fi
    ;;
  *)
    fail "unsupported OS $UNAME"
    ;;
esac

echo "inspect ok: $BIN"
