#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 tools/audit_tikz_corpus_syntax.py
python3 tools/tikz_dual_render.py
python3 tools/tikz_live_oracle.py
python3 tools/verify_tikz_pdf_structure.py
python3 tools/tikz_cli_campaign.py
python3 tools/tikz_inject_defects.py
