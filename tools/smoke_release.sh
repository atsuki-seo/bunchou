#!/usr/bin/env bash
# Unpack a release archive and run the README command.
set -euo pipefail

ARCHIVE=${1:-}
if [[ -z "$ARCHIVE" || ! -f "$ARCHIVE" ]]; then
  echo "usage: tools/smoke_release.sh path/to/archive.tar.gz|zip" >&2
  exit 2
fi
ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/zip_ops.sh"

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT
case "$ARCHIVE" in
  *.tar.gz|*.tgz) tar -C "$WORKDIR" -xzf "$ARCHIVE" ;;
  *.zip) extract_zip "$ARCHIVE" "$WORKDIR" ;;
  *) echo "unsupported archive: $ARCHIVE" >&2; exit 2 ;;
esac

ROOT=$(find "$WORKDIR" -mindepth 1 -maxdepth 1 -type d | head -1)
cd "$ROOT"
EXE=./bunchou
if [[ -x ./bunchou.exe ]]; then
  EXE=./bunchou.exe
fi

# Keep host Python, Ghostscript, Poppler, TeX Live, Homebrew, and vcpkg off PATH.
SMOKE_PATH="$ROOT"
if [[ -x /usr/bin/uname ]]; then
  SMOKE_PATH="$ROOT:/usr/bin:/bin"
fi

mkdir -p output
UNAME=$(uname -s)
case "$UNAME" in
  MINGW*|MSYS*|CYGWIN*|Windows_NT)
    env -i PATH="$SMOKE_PATH" HOME="$WORKDIR" TMPDIR="$WORKDIR" \
      SYSTEMROOT="${SYSTEMROOT:-C:\\Windows}" WINDIR="${WINDIR:-C:\\Windows}" \
      PATHEXT="${PATHEXT:-.COM;.EXE;.BAT;.CMD}" \
      "$EXE" examples/coverage-journal-tight.bch --style-path examples/styles \
      -o output/coverage-journal-tight.pdf
    ;;
  *)
    env -i PATH="$SMOKE_PATH" HOME="$WORKDIR" TMPDIR="$WORKDIR" \
      "$EXE" examples/coverage-journal-tight.bch --style-path examples/styles \
      -o output/coverage-journal-tight.pdf
    ;;
esac

PDF=output/coverage-journal-tight.pdf
if [[ ! -s "$PDF" ]]; then
  echo "smoke failed: no PDF" >&2
  exit 1
fi
if ! grep -a -q '%PDF' "$PDF"; then
  echo "smoke failed: not a PDF" >&2
  exit 1
fi
if ! grep -a -q '/Type /Page' "$PDF"; then
  echo "smoke failed: no page object" >&2
  exit 1
fi
if ! grep -a -q '/FontFile' "$PDF"; then
  echo "smoke failed: body fonts are not embedded" >&2
  exit 1
fi
if ! grep -a -q 'CMR10' "$PDF"; then
  echo "smoke failed: decay.pdf figure fonts missing" >&2
  exit 1
fi
if [[ ! -f NOTICE ]] || ! grep -q '© 2017-2024 Adobe' NOTICE; then
  echo "smoke failed: NOTICE missing Adobe OFL copyright" >&2
  exit 1
fi
if [[ ! -f licenses/GUST-FONT-LICENSE.txt ]] || [[ ! -f licenses/LPPL-1.3c.txt ]]; then
  echo "smoke failed: GFL/LPPL texts missing" >&2
  exit 1
fi
echo "smoke ok: $ARCHIVE"
ls -l "$PDF"
