#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 tools/tikz_dual_render.py
python3 tools/verify_tikz_corpus.py
python3 tools/verify_tikz_pdf_structure.py