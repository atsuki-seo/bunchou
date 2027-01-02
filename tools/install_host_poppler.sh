#!/usr/bin/env bash
# Build the pinned Poppler utilities used by characterization PDF observe.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
PREFIX=${BUNCHOU_POPPLER_PREFIX:-"$ROOT/.scratch/linux-host-poppler"}
SRC=${BUNCHOU_POPPLER_SRC:-"$ROOT/.scratch/linux-host-poppler-src"}
VER=${POPPLER_VERSION:-26.12.0}

mkdir -p "$SRC" "$PREFIX"
cd "$SRC"

if [[ ! -f "poppler-$VER.tar.xz" ]]; then
  curl -fL --retry 3 -o "poppler-$VER.tar.xz" \
    "https://poppler.freedesktop.org/poppler-$VER.tar.xz"
fi
rm -rf "poppler-$VER"
tar -xf "poppler-$VER.tar.xz"

cmake -S "poppler-$VER" -B "$SRC/build" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DENABLE_QT5=OFF -DENABLE_QT6=OFF \
  -DENABLE_CPP=OFF -DENABLE_GLIB=OFF \
  -DENABLE_LIBCURL=OFF -DENABLE_UTILS=ON \
  -DENABLE_NSS3=OFF -DENABLE_GPGME=OFF \
  -DENABLE_BOOST=OFF -DBUILD_GTK_TESTS=OFF \
  -DBUILD_QT5_TESTS=OFF -DBUILD_QT6_TESTS=OFF \
  -DBUILD_CPP_TESTS=OFF
cmake --build "$SRC/build" -j"$(nproc)"
cmake --install "$SRC/build"

if [[ ! -x "$PREFIX/bin/pdftotext" || ! -x "$PREFIX/bin/pdfinfo" ]]; then
  echo "pdftotext or pdfinfo missing under $PREFIX/bin" >&2
  exit 1
fi
export LD_LIBRARY_PATH="$PREFIX/lib:${LD_LIBRARY_PATH:-}"
"$PREFIX/bin/pdftotext" -v

echo "installed host poppler into $PREFIX"
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "LD_LIBRARY_PATH=$PREFIX/lib:${LD_LIBRARY_PATH:-}" >> "$GITHUB_ENV"
fi
if [[ -n "${GITHUB_PATH:-}" ]]; then
  echo "$PREFIX/bin" >> "$GITHUB_PATH"
fi
