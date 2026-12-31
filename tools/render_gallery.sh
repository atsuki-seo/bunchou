#!/usr/bin/env bash
# Typeset gallery manuscripts and rasterize selected pages into docs/gallery/*.png
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BIN="${BUNCHOU_BIN:-$ROOT/.build/release/bunchou}"
STYLE_PATH="$ROOT/examples/styles"
GALLERY_DIR="$ROOT/docs/gallery"
DPI="${GALLERY_DPI:-120}"
SCRATCH="${TMPDIR:-/tmp}/bunchou-gallery-${RUN_ID:-$$}"

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "render_gallery: missing command: $1" >&2
    exit 1
  }
}

need_cmd pdftoppm

if [[ ! -x "$BIN" ]]; then
  swift build -c release
  BIN="$ROOT/.build/release/bunchou"
fi

mkdir -p "$GALLERY_DIR" "$SCRATCH"

# slug|manuscript (repo-relative)|style-path? (yes|no)|first page
ENTRIES=(
  "paper-sample|examples/coverage-journal-tight.bch|yes|1"
  "article-2col-compact|examples/article-2col-compact-repr.bch|yes|1"
  "english-western-2col|examples/english-paper-sample.bch|yes|1"
  "article-sugaku-1col|examples/article-repr.bch|yes|1"
  "vertical-reference|examples/vertical-reference-repr.bch|yes|1"
  "journal-smoke|examples/article-2col-tight-journal-smoke.bch|yes|1"
  "coverage-lists|examples/coverage-lists.bch|yes|1"
)

typeset_one() {
  local manuscript="$1" pdf="$2" use_styles="$3"
  if [[ "$use_styles" == "yes" ]]; then
    "$BIN" "$manuscript" --style-path "$STYLE_PATH" -o "$pdf"
  else
    "$BIN" "$manuscript" -o "$pdf"
  fi
}

render_page() {
  local pdf="$1" page="$2" out_png="$3"
  local prefix="${SCRATCH}/page"
  pdftoppm -png -f "$page" -l "$page" -r "$DPI" "$pdf" "$prefix"
  local rendered="${prefix}-${page}.png"
  if [[ ! -f "$rendered" ]]; then
  # pdftoppm uses zero-padded page numbers depending on total pages
    rendered="$(find "$SCRATCH" -maxdepth 1 -name 'page-*.png' -print | head -1)"
  fi
  if [[ -z "${rendered:-}" || ! -f "$rendered" ]]; then
    echo "render_gallery: pdftoppm produced no PNG for $pdf page $page" >&2
    exit 1
  fi
  mv -f "$rendered" "$out_png"
  find "$SCRATCH" -maxdepth 1 -name 'page-*.png' -delete
}

for row in "${ENTRIES[@]}"; do
  IFS='|' read -r slug manuscript use_styles page <<<"$row"
  pdf="$SCRATCH/${slug}.pdf"
  png="$GALLERY_DIR/${slug}.png"
  echo "render_gallery: $slug"
  typeset_one "$ROOT/$manuscript" "$pdf" "$use_styles"
  render_page "$pdf" "$page" "$png"
done

echo "render_gallery: wrote ${#ENTRIES[@]} PNGs under $GALLERY_DIR"