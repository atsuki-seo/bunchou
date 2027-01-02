#!/usr/bin/env bash
# Fail when user-facing docs still name retired inputs.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

fail=0
check() {
  local pattern="$1"
  shift
  if grep -nE "$pattern" "$@"; then
    fail=1
  fi
}

echo "== user-facing retired inputs =="
check '原稿\.txt|paper-sample\.txt|::: figure|::: table|horizontal Japanese|Horizontal Japanese' \
  README.md \
  examples/README.md \
  examples/styles/README.md \
  docs/gallery/README.md \
  docs/authoring-grammar.md \
  docs/document-class-spec.md

echo "== CLI usage =="
BIN="${BUNCHOU_BIN:-.build/release/bunchou}"
if [[ ! -x "$BIN" ]]; then
  echo "missing $BIN" >&2
  exit 1
fi
if ! usage="$("$BIN" -h)"; then
  echo "bunchou -h failed" >&2
  fail=1
  usage=""
fi
printf '%s\n' "$usage"
if grep -q '原稿\.txt' <<<"$usage"; then
  echo "usage still names 原稿.txt" >&2
  fail=1
fi
if ! grep -q 'manuscript.bch' <<<"$usage"; then
  echo "usage does not name manuscript.bch" >&2
  fail=1
fi
if ! grep -q -- '--paper' <<<"$usage"; then
  echo "usage does not name --paper" >&2
  fail=1
fi
if ! grep -q -- '--version' <<<"$usage"; then
  echo "usage does not name --version" >&2
  fail=1
fi
help_stderr="$("$BIN" --help 2>&1 >/dev/null || true)"
if [[ -n "$help_stderr" ]]; then
  echo "bunchou --help wrote to stderr" >&2
  fail=1
fi

echo "== README install =="
need_readme() {
  local pattern="$1"
  local message="$2"
  if ! grep -qE "$pattern" README.md; then
    echo "$message" >&2
    fail=1
  fi
}
need_readme 'bunchou-linux-x86_64\.tar\.gz' 'README does not name the Linux x86_64 archive'
need_readme 'bunchou-linux-aarch64\.tar\.gz' 'README does not name the Linux aarch64 archive'
need_readme 'bunchou-macos-arm64\.tar\.gz' 'README does not name the macOS arm64 archive'
need_readme 'bunchou-windows-x86_64\.zip' 'README does not name the Windows x86_64 archive'
need_readme 'bunchou-windows-aarch64\.zip' 'README does not name the Windows aarch64 archive'
need_readme 'sha256sum -c' 'README does not show the Linux checksum command'
need_readme 'shasum -a 256 -c' 'README does not show the macOS checksum command'
need_readme 'Get-FileHash' 'README does not show the Windows checksum command'
need_readme 'Intel Mac is not in this release' 'README does not say Intel Mac is unsupported'
need_readme 'examples/first-manuscript\.bch' 'README does not name examples/first-manuscript.bch'
need_readme 'output/first-manuscript\.pdf' 'README does not name output/first-manuscript.pdf'
need_readme 'swift build -c release' 'README does not show swift build -c release'
need_readme 'tools/fetch_release_fonts\.sh' 'README does not name tools/fetch_release_fonts.sh'
if grep -qE 'brew install|winget install' README.md; then
  echo "README still names an unpublished catalog install command" >&2
  fail=1
fi

echo "== platform_closure_ids unchanged check is git =="
git diff -- docs/house-style-execution-plan.json | grep -E '^[+-].*platform_closure' && fail=1 || true

if [[ "$fail" -ne 0 ]]; then
  echo "check_user_docs: FAIL" >&2
  exit 1
fi
echo "check_user_docs: PASS"
