#!/usr/bin/env bash
# Run the README install, PATH, and typeset commands for this host.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
ARCHIVE=${1:-}
if [[ -z "$ARCHIVE" || ! -f "$ARCHIVE" ]]; then
  echo "usage: tools/smoke_readme_install.sh path/to/archive.tar.gz|zip" >&2
  exit 2
fi

if command -v python3 >/dev/null 2>&1; then
  PY=python3
elif command -v python >/dev/null 2>&1; then
  PY=python
else
  echo "python3 or python is required to run README commands" >&2
  exit 1
fi

exec "$PY" "$ROOT/tools/smoke_readme_install.py" "$ARCHIVE"
