#!/usr/bin/env bash
# Place the pinned Noto JP and Latin Modern OTFs into fonts/.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/tools/zip_ops.sh"
DEST=${1:-"$ROOT/fonts"}
mkdir -p "$DEST"

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    openssl dgst -sha256 "$1" | awk '{print $NF}'
  fi
}

fetch_url() {
  local dest=$1 url=$2
  echo "fetch $url"
  curl -fsSL --retry 5 --retry-delay 2 --retry-all-errors -o "$dest" "$url"
}

fetch_one() {
  local name=$1 url=$2 expect=$3
  local path="$DEST/$name"
  if [[ -f "$path" ]] && [[ "$(sha256_of "$path")" == "$expect" ]]; then
    return 0
  fi
  fetch_url "$path.part" "$url"
  local got
  got=$(sha256_of "$path.part")
  if [[ "$got" != "$expect" ]]; then
    echo "SHA-256 mismatch for $name: $got" >&2
    rm -f "$path.part"
    exit 1
  fi
  mv "$path.part" "$path"
}

copy_if_different() {
  local src=$1 dest=$2
  if [[ -f "$src" ]] && [[ "$src" -ef "$dest" ]]; then
    return 0
  fi
  if [[ -f "$src" ]]; then
    cp "$src" "$dest"
  fi
}

copy_if_different "$ROOT/fonts/NotoSerifJP-Regular.otf" "$DEST/NotoSerifJP-Regular.otf"
copy_if_different "$ROOT/fonts/NotoSansJP-Regular.otf" "$DEST/NotoSansJP-Regular.otf"
fetch_one NotoSerifJP-Regular.otf \
  "https://github.com/notofonts/noto-cjk/raw/Serif2.003/Serif/SubsetOTF/JP/NotoSerifJP-Regular.otf" \
  "2c9a12dbd4f2408c4610c7ee84a108b62d7236c3775baed618c64d9cb44b2f04"
fetch_one NotoSansJP-Regular.otf \
  "https://github.com/notofonts/noto-cjk/raw/Sans2.004/Sans/SubsetOTF/JP/NotoSansJP-Regular.otf" \
  "dff723ba59d57d136764a04b9b2d03205544f7cd785a711442d6d2d085ac5073"

copy_or_fetch_lm() {
  local name=$1 expect=$2
  shift 2
  local path="$DEST/$name"
  if [[ -f "$path" ]] && [[ "$(sha256_of "$path")" == "$expect" ]]; then
    return 0
  fi
  local src
  for src in "$@"; do
    if [[ -f "$src" ]] && [[ "$(sha256_of "$src")" == "$expect" ]]; then
      cp "$src" "$path"
      return 0
    fi
  done
  echo "missing unmodified $name" >&2
  exit 1
}

LM_ZIP_DIR=${BUNCHOU_LM_DIR:-}
if [[ -z "$LM_ZIP_DIR" ]]; then
  for cand in \
    /usr/share/texmf-dist/fonts/opentype/public \
    /usr/local/texlive/*/texmf-dist/fonts/opentype/public \
    "$HOME/Library/TinyTeX/texmf-dist/fonts/opentype/public"
  do
    if [[ -f "$cand/lm/lmroman10-regular.otf" ]]; then
      LM_ZIP_DIR=$cand
      break
    fi
  done
fi

if [[ -z "${LM_ZIP_DIR}" ]] || [[ ! -f "$LM_ZIP_DIR/lm/lmroman10-regular.otf" ]]; then
  TMP=$(mktemp -d)
  fetch_ctan_zip() {
    local dest=$1 name=$2
    local url
    for url in \
      "https://mirrors.ctan.org/fonts/$name" \
      "https://ftp.jaist.ac.jp/pub/CTAN/fonts/$name" \
      "https://mirrors.mit.edu/CTAN/fonts/$name"
    do
      if fetch_url "$dest" "$url"; then
        return 0
      fi
      echo "fetch failed $url" >&2
    done
    echo "could not download $name" >&2
    exit 1
  }
  fetch_ctan_zip "$TMP/lm.zip" lm.zip
  fetch_ctan_zip "$TMP/lm-math.zip" lm-math.zip
  extract_zip "$TMP/lm.zip" "$TMP/lm"
  extract_zip "$TMP/lm-math.zip" "$TMP/lm-math"
  LM_OTF=$(find "$TMP/lm" -name 'lmroman10-regular.otf' | head -1)
  MATH_OTF=$(find "$TMP/lm-math" -name 'latinmodern-math.otf' | head -1)
  LM_ZIP_DIR=$(dirname "$(dirname "$LM_OTF")")
  mkdir -p "$TMP/public/lm" "$TMP/public/lm-math"
  find "$TMP/lm" -name '*.otf' -exec cp {} "$TMP/public/lm/" \;
  find "$TMP/lm-math" -name '*.otf' -exec cp {} "$TMP/public/lm-math/" \;
  LM_ZIP_DIR="$TMP/public"
fi

copy_or_fetch_lm lmroman10-regular.otf 1aa18cfefa58132c52ce5de70db1fd1154201c19cd2b2cdaffba4906a33e6852 \
  "$LM_ZIP_DIR/lm/lmroman10-regular.otf"
copy_or_fetch_lm lmroman10-italic.otf c1fce25075567bb8dbf2151658c3b442690041db17a2d49fc9e55905ea5b7169 \
  "$LM_ZIP_DIR/lm/lmroman10-italic.otf"
copy_or_fetch_lm lmroman10-bold.otf 102fe06c430a8b681b2bf6876b7cd967ae4d47b4b6b41d915eb7913b726d9fb1 \
  "$LM_ZIP_DIR/lm/lmroman10-bold.otf"
copy_or_fetch_lm lmmono10-regular.otf 22deb6d3be3ffcb40b33f0e010afb256c677d97c2a2bdee1f5740cdc97751558 \
  "$LM_ZIP_DIR/lm/lmmono10-regular.otf"
copy_or_fetch_lm latinmodern-math.otf 6075562b771f8b82f0c179e363389684f2dd09de30038269e2628e504bd7be0f \
  "$LM_ZIP_DIR/lm-math/latinmodern-math.otf"

echo "release fonts ready in $DEST"
