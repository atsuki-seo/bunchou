#!/usr/bin/env bash
# Export the Visual Studio INCLUDE and LIB paths Swift needs on Windows.
set -euo pipefail

vsdev=$(find "/c/Program Files/Microsoft Visual Studio" -name VsDevCmd.bat | head -1)
if [[ -z "$vsdev" ]]; then
  echo "VsDevCmd.bat not found" >&2
  exit 1
fi
echo "VsDevCmd=$vsdev"
win=$(cygpath -w "$vsdev")
vsarch=amd64
linkglob='*/Hostx64/x64/link.exe'
if [[ "$("$(dirname "$0")/windows_machine.sh")" == aarch64 ]]; then
  vsarch=arm64
  linkglob='*/Hostarm64/arm64/link.exe'
fi
# Git Bash leaves \" in the cmd.exe argument when MSYS2_ARG_CONV_EXCL is set.
bat=$(mktemp --suffix=.bat)
{
  printf '@echo off\r\n'
  printf 'call "%s" -arch=%s -host_arch=%s >nul\r\n' "$win" "$vsarch" "$vsarch"
  printf 'set\r\n'
} > "$bat"
tmp=$(mktemp)
MSYS2_ARG_CONV_EXCL='*' cmd.exe /c "$(cygpath -w "$bat")" > "$tmp"
while IFS= read -r line; do
  line=${line%$'\r'}
  case "$line" in
    INCLUDE=*|LIB=*|LIBPATH=*)
      echo "$line"
      if [[ -n "${GITHUB_ENV:-}" ]]; then
        echo "$line" >> "$GITHUB_ENV"
      fi
      export "$line"
      ;;
  esac
done < "$tmp"
rm -f "$tmp" "$bat"
link=$(find "/c/Program Files/Microsoft Visual Studio" -path "$linkglob" | head -1)
if [[ -z "$link" ]]; then
  echo "MSVC link.exe not found" >&2
  exit 1
fi
echo "link=$link"
if [[ -n "${GITHUB_PATH:-}" ]]; then
  cygpath -u "$(dirname "$link")" >> "$GITHUB_PATH"
fi
export PATH="$(dirname "$link"):$PATH"
echo "INCLUDE=${INCLUDE:-}"
echo "LIB=${LIB:-}"
command -v link || true
command -v link.exe || true
if [[ -z "${INCLUDE:-}" || -z "${LIB:-}" ]]; then
  echo "VsDevCmd did not export INCLUDE and LIB" >&2
  exit 1
fi
