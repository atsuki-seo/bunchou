#!/usr/bin/env bash
# Pack a self-contained Bunchou archive from a built binary.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/zip_ops.sh"
BIN=${1:-}
OUTDIR=${2:-"$ROOT/output/release"}
if [[ -z "$BIN" || ! -f "$BIN" ]]; then
  echo "usage: tools/pack_release.sh /path/to/bunchou [outdir]" >&2
  exit 2
fi

FONTDIR="$ROOT/.scratch/release-fonts"
"$ROOT/tools/fetch_release_fonts.sh" "$FONTDIR"

UNAME=$(uname -s)
ARCH=$(uname -m)
case "$UNAME" in
  MINGW*|MSYS*|CYGWIN*|Windows_NT)
    ARCH=$("$ROOT/tools/windows_machine.sh")
    ;;
esac
case "$UNAME" in
  Linux) OS=linux ;;
  Darwin) OS=macos ;;
  MINGW*|MSYS*|CYGWIN*|Windows_NT) OS=windows ;;
  *) OS=$(echo "$UNAME" | tr '[:upper:]' '[:lower:]') ;;
esac

NAME="bunchou-${OS}-${ARCH}"
STAGE="$OUTDIR/$NAME"
rm -rf "$STAGE"
mkdir -p "$STAGE/fonts" "$STAGE/examples/styles" "$STAGE/examples/figures" \
  "$STAGE/licenses" "$STAGE/output"

EXE=bunchou
if [[ "$OS" == windows ]]; then
  EXE=bunchou.exe
fi
cp "$BIN" "$STAGE/$EXE"
chmod +x "$STAGE/$EXE" || true

BUNDLE=$(dirname "$BIN")/Bunchou_BunchouCore.bundle
if [[ ! -d "$BUNDLE" ]]; then
  BUNDLE=$(find "$(dirname "$BIN")" "$ROOT/.build" -type d -name 'Bunchou_BunchouCore.bundle' | head -1)
fi
if [[ -z "$BUNDLE" || ! -d "$BUNDLE" ]]; then
  echo "missing Bunchou_BunchouCore.bundle beside $BIN" >&2
  exit 1
fi
cp -a "$BUNDLE" "$STAGE/"

if [[ "$OS" == macos ]]; then
  "$ROOT/tools/bundle_macos_runtime.sh" "$STAGE/$EXE"
fi
if [[ "$OS" == windows ]]; then
  "$ROOT/tools/bundle_windows_runtime.sh" "$STAGE/$EXE"
fi

for f in \
  NotoSerifJP-Regular.otf NotoSansJP-Regular.otf \
  lmroman10-regular.otf lmroman10-italic.otf lmroman10-bold.otf \
  lmmono10-regular.otf latinmodern-math.otf
do
  cp "$FONTDIR/$f" "$STAGE/fonts/$f"
done
cp "$ROOT/fonts/LICENSE-OFL.txt" "$STAGE/fonts/"
cp "$ROOT/LICENSE" "$STAGE/"
cp "$ROOT/NOTICE" "$STAGE/"
cp "$ROOT/licenses/GUST-FONT-LICENSE.txt" "$STAGE/licenses/"
cp "$ROOT/licenses/LPPL-1.3c.txt" "$STAGE/licenses/"
cp "$ROOT/examples/coverage-journal-tight.bch" "$STAGE/examples/"
cp -a "$ROOT/examples/styles/." "$STAGE/examples/styles/"
cp "$ROOT/examples/figures/decay.pdf" "$STAGE/examples/figures/"

cat > "$STAGE/README.txt" <<EOF
Unpack this directory and run:

  ./$EXE examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf

The archive already contains the pinned fonts. Do not install Swift, Python, TeX Live, or Ghostscript to run that command.
EOF

(
  cd "$STAGE"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum fonts/*.otf > FONT-SHA256.txt
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 fonts/*.otf > FONT-SHA256.txt
  else
    openssl dgst -sha256 fonts/*.otf > FONT-SHA256.txt
  fi
)

mkdir -p "$OUTDIR"
TAR="$OUTDIR/${NAME}.tar.gz"
ZIP="$OUTDIR/${NAME}.zip"
tar -C "$OUTDIR" -czf "$TAR" "$NAME"
( cd "$OUTDIR" && create_zip "${NAME}.zip" "$NAME" )
echo "packed $TAR"
echo "packed $ZIP"
