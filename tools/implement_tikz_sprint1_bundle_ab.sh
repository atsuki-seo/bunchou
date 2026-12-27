#!/usr/bin/env bash
# Post-implementation checks for TikZ sprint 1 bundle A+B (verification only).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SPRINT_IDS=(
  TZ-P12 TZ-LIB-shadings TZ-P13 TZ-P14 TZ-LIB-patterns TZ-LIB-fit TZ-C06 TZ-LIB-intersections
)
CASE_IDS=(
  path-shade-axial lib-shadings path-shadedraw path-pattern-fill lib-patterns lib-fit coord-intersection lib-intersections
)

echo "== corpus tex files =="
for id in "${CASE_IDS[@]}"; do
  tex="fixtures/tikz-corpus/${id}.tex"
  [[ -f "$tex" ]] || { echo "missing $tex"; exit 1; }
done

echo "== manifest picture_source matches tex body (smoke) =="
python3 - <<'PY'
import json, re
from pathlib import Path
root = Path("fixtures/tikz-corpus")
manifest = json.loads((root / "manifest.json").read_text())
for cid in [
    "path-shade-axial", "lib-shadings", "path-shadedraw", "path-pattern-fill",
    "lib-patterns", "lib-fit", "coord-intersection", "lib-intersections",
]:
    case = next(c for c in manifest["cases"] if c["id"] == cid)
    tex = (root / case["tex"]).read_text()
    body = re.search(r"\\begin\{tikzpicture\}(.*)\\end\{tikzpicture\}", tex, re.S)
    if not body:
        raise SystemExit(f"{cid}: no tikzpicture body")
    normalized = re.sub(r"\s+", "", body.group(1))
    src = re.sub(r"\s+", "", case["picture_source"])
    if normalized != src:
        raise SystemExit(f"{cid}: manifest picture_source drift from {case['tex']}")
print("manifest/tex sync ok")
PY

echo "== matrix rows not skipped =="
python3 - <<'PY'
import json
from pathlib import Path
matrix = json.loads(Path("docs/tikz-coverage-matrix.json").read_text())
want = {
    "TZ-P12", "TZ-P13", "TZ-LIB-shadings", "TZ-P14", "TZ-LIB-patterns",
    "TZ-LIB-fit", "TZ-C06", "TZ-LIB-intersections",
}
by_id = {r["id"]: r for r in matrix["items"]}
for rid in want:
    row = by_id[rid]
    if row.get("skip_reason") is not None:
        raise SystemExit(f"{rid} still skipped: {row.get('skip_reason')}")
    if row.get("status") != "実装済み":
        raise SystemExit(f"{rid} status={row.get('status')}")
print("matrix ok")
PY

python3 tools/tikz_dual_render.py
./tools/run_tikz_verify.sh
echo "sprint 1 bundle A+B checks passed"