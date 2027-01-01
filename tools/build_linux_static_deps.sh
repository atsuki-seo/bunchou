#!/usr/bin/env bash
# Build static FreeType and HarfBuzz for the Swift Static Linux SDK (musl).
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
PREFIX=${BUNCHOU_DEPS_PREFIX:-"$ROOT/.scratch/linux-static-deps"}
SRC=${BUNCHOU_DEPS_SRC:-"$ROOT/.scratch/linux-static-src"}
SDK=${SWIFT_STATIC_LINUX_SDK:-"$HOME/.swiftpm/swift-sdks/swift-6.4.3-RELEASE_static-linux-0.1.0.artifactbundle/swift-6.4.3-RELEASE_static-linux-0.1.0/swift-linux-musl"}
ARCH=${BUNCHOU_MUSL_ARCH:-x86_64}
SYSROOT="$SDK/musl-1.2.5.sdk/$ARCH"
CLANG=${SWIFT_CLANG:-"$(dirname "$(readlink -f "$(command -v swift)")")/clang"}
if [[ ! -x "$CLANG" ]]; then
  CLANG=/home/atsuki/.local/share/x86sim-dev/toolchains/swift-6.4.3-RELEASE-ubi9/usr/bin/clang
fi
TARGET="${ARCH}-swift-linux-musl"
FT_VER=${FREETYPE_VERSION:-2.13.3}
HB_VER=${HARFBUZZ_VERSION:-15.2.0}

mkdir -p "$SRC" "$PREFIX"
cd "$SRC"

if [[ ! -f "freetype-$FT_VER.tar.xz" ]]; then
  curl -fsSL -o "freetype-$FT_VER.tar.xz" "https://download.savannah.gnu.org/releases/freetype/freetype-$FT_VER.tar.xz"
fi
if [[ ! -f "harfbuzz-$HB_VER.tar.xz" ]]; then
  curl -fsSL -o "harfbuzz-$HB_VER.tar.xz" "https://github.com/harfbuzz/harfbuzz/releases/download/$HB_VER/harfbuzz-$HB_VER.tar.xz"
fi

rm -rf "freetype-$FT_VER" "harfbuzz-$HB_VER"
tar -xf "freetype-$FT_VER.tar.xz"
tar -xf "harfbuzz-$HB_VER.tar.xz"

CMAKE_ARGS=(
  -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_INSTALL_PREFIX="$PREFIX"
  -DCMAKE_SYSTEM_NAME=Linux
  -DCMAKE_SYSTEM_PROCESSOR="$ARCH"
  -DCMAKE_C_COMPILER="$CLANG"
  -DCMAKE_CXX_COMPILER="${CLANG}++"
  -DCMAKE_C_FLAGS="--target=$TARGET --sysroot=$SYSROOT"
  -DCMAKE_CXX_FLAGS="--target=$TARGET --sysroot=$SYSROOT"
  -DCMAKE_EXE_LINKER_FLAGS="--target=$TARGET --sysroot=$SYSROOT"
  -DCMAKE_FIND_ROOT_PATH="$SYSROOT;$PREFIX"
  -DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER
  -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY
  -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY
  -DCMAKE_PREFIX_PATH="$PREFIX"
  -DBUILD_SHARED_LIBS=OFF
  -DCMAKE_POSITION_INDEPENDENT_CODE=ON
)

cmake -S "freetype-$FT_VER" -B "$SRC/build-ft" "${CMAKE_ARGS[@]}" \
  -DFT_DISABLE_PNG=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_BROTLI=ON \
  -DFT_DISABLE_HARFBUZZ=ON -DFT_REQUIRE_ZLIB=ON \
  -DZLIB_INCLUDE_DIR="$SYSROOT/usr/include" -DZLIB_LIBRARY="$SYSROOT/usr/lib/libz.a"
cmake --build "$SRC/build-ft" -j"$(nproc)"
cmake --install "$SRC/build-ft"

cmake -S "harfbuzz-$HB_VER" -B "$SRC/build-hb" "${CMAKE_ARGS[@]}" \
  -DHB_HAVE_FREETYPE=ON -DHB_HAVE_GLIB=OFF -DHB_HAVE_ICU=OFF \
  -DHB_HAVE_CORETEXT=OFF -DHB_BUILD_SUBSET=ON -DHB_BUILD_UTILS=OFF
cmake --build "$SRC/build-hb" -j"$(nproc)"
cmake --install "$SRC/build-hb"

echo "installed static deps into $PREFIX"
ls -l "$PREFIX/lib"/libfreetype.a "$PREFIX/lib"/libharfbuzz.a "$PREFIX/lib"/libharfbuzz-subset.a
