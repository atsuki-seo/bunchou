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

echo "== platform_closure_ids unchanged check is git =="
git diff -- docs/house-style-execution-plan.json | grep -E '^[+-].*platform_closure' && fail=1 || true

if [[ "$fail" -ne 0 ]]; then
  echo "check_user_docs: FAIL" >&2
  exit 1
fi
echo "check_user_docs: PASS"
