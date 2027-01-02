#!/usr/bin/env bash
# Build the pinned FreeType and HarfBuzz used by Linux host jobs.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
PREFIX=${BUNCHOU_DEPS_PREFIX:-"$ROOT/.scratch/linux-host-deps"}
SRC=${BUNCHOU_DEPS_SRC:-"$ROOT/.scratch/linux-host-src"}
FT_VER=${FREETYPE_VERSION:-2.13.3}
HB_VER=${HARFBUZZ_VERSION:-15.2.0}

mkdir -p "$SRC" "$PREFIX"
cd "$SRC"

if [[ ! -f "freetype-$FT_VER.tar.xz" ]]; then
  curl -fL --retry 3 -o "freetype-$FT_VER.tar.xz" \
    "https://downloads.sourceforge.net/project/freetype/freetype2/${FT_VER}/freetype-${FT_VER}.tar.xz" \
    || curl -fL --retry 3 -o "freetype-$FT_VER.tar.xz" \
      "https://download.savannah.gnu.org/releases/freetype/freetype-${FT_VER}.tar.xz"
fi
if [[ ! -f "harfbuzz-$HB_VER.tar.xz" ]]; then
  curl -fsSL -o "harfbuzz-$HB_VER.tar.xz" "https://github.com/harfbuzz/harfbuzz/releases/download/$HB_VER/harfbuzz-$HB_VER.tar.xz"
fi
rm -rf "freetype-$FT_VER" "harfbuzz-$HB_VER"
tar -xf "freetype-$FT_VER.tar.xz"
tar -xf "harfbuzz-$HB_VER.tar.xz"

cmake -S "freetype-$FT_VER" -B "$SRC/build-ft" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DBUILD_SHARED_LIBS=ON \
  -DFT_DISABLE_PNG=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_BROTLI=ON \
  -DFT_DISABLE_HARFBUZZ=ON
cmake --build "$SRC/build-ft" -j"$(nproc)"
cmake --install "$SRC/build-ft"

cmake -S "harfbuzz-$HB_VER" -B "$SRC/build-hb" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DBUILD_SHARED_LIBS=ON \
  -DHB_HAVE_FREETYPE=ON -DHB_HAVE_GLIB=OFF -DHB_HAVE_ICU=OFF \
  -DHB_HAVE_CORETEXT=OFF -DHB_BUILD_SUBSET=ON -DHB_BUILD_UTILS=OFF \
  -DCMAKE_PREFIX_PATH="$PREFIX"
cmake --build "$SRC/build-hb" -j"$(nproc)"
cmake --install "$SRC/build-hb"

if [[ ! -f "$PREFIX/include/harfbuzz/hb-subset.h" ]]; then
  echo "HarfBuzz headers missing under $PREFIX" >&2
  exit 1
fi
if ! grep -q 'HB_SUBSET_FLAGS_CFF_IDENTITY_CHARSET' "$PREFIX/include/harfbuzz/hb-subset.h"; then
  echo "HarfBuzz $HB_VER is missing HB_SUBSET_FLAGS_CFF_IDENTITY_CHARSET" >&2
  exit 1
fi

echo "installed host font libraries into $PREFIX"
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "BUNCHOU_DEPS_PREFIX=$PREFIX" >> "$GITHUB_ENV"
  echo "LD_LIBRARY_PATH=$PREFIX/lib:${LD_LIBRARY_PATH:-}" >> "$GITHUB_ENV"
fi
