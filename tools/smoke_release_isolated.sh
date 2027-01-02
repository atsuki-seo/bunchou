#!/usr/bin/env bash
# Smoke a packed archive after hiding Homebrew, vcpkg, or using a clean Linux image.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
ARCHIVE=${1:-}
if [[ -z "$ARCHIVE" || ! -f "$ARCHIVE" ]]; then
  echo "usage: tools/smoke_release_isolated.sh path/to/archive.tar.gz|zip" >&2
  exit 2
fi

UNAME=$(uname -s)
RESTORE=()

restore_hidden() {
  local pair src dst
  for pair in "${RESTORE[@]+"${RESTORE[@]}"}"; do
    src=${pair%%|*}
    dst=${pair#*|}
    if [[ -e "$dst" && ! -e "$src" ]]; then
      if mv "$dst" "$src" 2>/dev/null; then
        :
      elif command -v sudo >/dev/null 2>&1; then
        sudo mv "$dst" "$src"
      fi
    fi
  done
}

hide_path() {
  local src=$1
  local dst="${src}.bunchou-smoke-hidden"
  [[ -e "$src" ]] || return 0
  if mv "$src" "$dst" 2>/dev/null; then
    RESTORE+=("$src|$dst")
    return 0
  fi
  if command -v sudo >/dev/null 2>&1 && sudo mv "$src" "$dst"; then
    RESTORE+=("$src|$dst")
    return 0
  fi
  echo "could not hide $src" >&2
  exit 1
}

trap restore_hidden EXIT

case "$UNAME" in
  Linux)
    if command -v docker >/dev/null 2>&1; then
      WORK=$(mktemp -d)
      tar -C "$WORK" -xzf "$ARCHIVE"
      INNER=$(find "$WORK" -mindepth 1 -maxdepth 1 -type d | head -1)
      docker run --rm \
        -v "$INNER:/opt/bunchou:ro" \
        -v "$WORK:/out" \
        -w /opt/bunchou debian:bookworm-slim \
        /opt/bunchou/bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o /out/out.pdf
      PDF="$WORK/out.pdf"
      if [[ ! -s "$PDF" ]] || ! grep -a -q '%PDF' "$PDF"; then
        echo "isolated smoke failed: docker produced no PDF" >&2
        exit 1
      fi
      grep -a -q '/Type /Page' "$PDF"
      grep -a -q '/FontFile' "$PDF"
      grep -a -q CMR10 "$PDF"
      grep -q '© 2017-2024 Adobe' "$INNER/NOTICE"
      test -f "$INNER/licenses/GUST-FONT-LICENSE.txt"
      test -f "$INNER/licenses/LPPL-1.3c.txt"
      INNER_NAME=$(basename "$INNER")
      docker run --rm \
        -e INNER_NAME="$INNER_NAME" \
        -v "$WORK:/work" \
        -w /work debian:bookworm-slim \
        sh -c '
          set -eu
          mkdir -p /work/cwd /work/out
          PATH="/work/$INNER_NAME:/usr/bin:/bin"
          export PATH
          bunchou "/work/$INNER_NAME/examples/coverage-journal-tight.bch" \
            --style-path "/work/$INNER_NAME/examples/styles" \
            -o /work/out/path.pdf
          mv "/work/$INNER_NAME" /work/moved
          PATH="/work/moved:/usr/bin:/bin"
          export PATH
          bunchou /work/moved/examples/coverage-journal-tight.bch \
            --style-path /work/moved/examples/styles \
            -o /work/out/moved.pdf
          grep -a -q CMR10 /work/out/path.pdf
          grep -a -q CMR10 /work/out/moved.pdf
          grep -a -q /FontFile /work/out/path.pdf
        '
      docker run --rm -v "$WORK:/work" debian:bookworm-slim rm -rf /work/out /work/cwd /work/moved
      rm -rf "$WORK"
    fi
    "$ROOT/tools/smoke_release.sh" "$ARCHIVE"
    "$ROOT/tools/smoke_release_relocatable.sh" "$ARCHIVE"
    "$ROOT/tools/measure_launch_links.sh" "$ARCHIVE" "$ROOT/.audit/release-closure/launch-links"
    ;;
  Darwin)
    hide_path /opt/homebrew
    hide_path /usr/local/lib
    hide_path /usr/local/opt
    "$ROOT/tools/smoke_release.sh" "$ARCHIVE"
    "$ROOT/tools/smoke_release_relocatable.sh" "$ARCHIVE"
    "$ROOT/tools/measure_launch_links.sh" "$ARCHIVE" "$ROOT/.audit/release-closure/launch-links"
    ;;
  MINGW*|MSYS*|CYGWIN*|Windows_NT)
    hide_path /c/vcpkg/installed
    hide_path /c/tools/vcpkg/installed
    hide_path "C:/vcpkg/installed"
    hide_path "C:/tools/vcpkg/installed"
    "$ROOT/tools/smoke_release.sh" "$ARCHIVE"
    "$ROOT/tools/smoke_release_relocatable.sh" "$ARCHIVE"
    "$ROOT/tools/measure_launch_links.sh" "$ARCHIVE" "$ROOT/.audit/release-closure/launch-links"
    ;;
  *)
    echo "unsupported OS $UNAME" >&2
    exit 2
    ;;
esac
