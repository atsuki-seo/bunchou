# Bunchou reference implementation

Use this file only in the Bunchou repository. The generic campaign steps stay in [SKILL.md](../SKILL.md).

## SUT

```bash
bunchou <manuscript> -o <pdf>
```

Pass `--style-path examples/styles` when the manuscript profile needs a document class JSON. Register `--style-path` before parse. The release binary is `.build/release/bunchou`.

Official platform promise stays `platform_closure_ids` in `docs/house-style-execution-plan.json`. This campaign covers the implementation items in the matrix below.

## Matrix and corpus

- Item matrix: `docs/pipeline-system-traceability.json` (`items`)
- Human index: `docs/pipeline-system-traceability.md`
- JLREQ requirement rows: `docs/jlreq-traceability.json`
- Example rows: `docs/example-coverage-matrix.json`
- CLI manuscripts added for math, TikZ, and UML items: `examples/coverage-math.bch`, `examples/coverage-tikz.bch`, `examples/coverage-uml.bch`
- Per-row claim manuscripts: `fixtures/tikz-corpus/cli/TZ-*.bch`, `fixtures/uml-corpus/cli/UM-*.bch`

## Campaign command

From the repository root:

```bash
RUN_ID=my-campaign ./tools/run_system_verify.sh
```

That script builds the release binary if needed, then runs `tools/verify_system_pipeline.py`. Proof lands in `output/verify-proof/<RUN_ID>/`.

| Artifact | Role |
| --- | --- |
| `manifest.json` | Per-manuscript preflight, PNG paths, gate exits, `fault_layer` |
| `pdfs/` | Typeset corpus |
| `png/<stem>/` | All pages at 120 dpi |
| `geometry/<stem>.json` | `tools/probe_pdf_geometry.py` |
| `observe.json` | `tools/observe_paper.py` |

## Gates

The pipeline runner also executes:

- `python3 tools/observe_paper.py`
- `./tools/run_house_style_smoke.sh`
- `python3 tools/verify_example_coverage.py`
- `python3 tools/verify_paper.py`
- `./tools/run_math_verify.sh` (includes `tools/math_dual_render.py`)
- `./tools/run_tikz_verify.sh` (CLI PDF claim oracle plus `tools/tikz_dual_render.py`)
- `./tools/run_uml_verify.sh` (CLI PDF claim oracle plus optional `tools/uml_ref_observe.py`)
- `python3 tools/measure_jlreq.py --skip-build --out <proof>/jlreq`
- `python3 tools/check_jlreq_oracles.py <proof>/jlreq/measure.json`

Math and TikZ differential lanes compare against LuaLaTeX reference boxes. They do not use pixel equality. UML primary judgment is CLI PDF drawing semantics. PlantUML is an optional secondary observer. Graphviz is not used. UM-X01 through UM-X16 stay skipped.

## Geometry notes

`tools/probe_pdf_geometry.py` records column word counts on every multi-column page. Vertical pages fail when body text packs into one line. Overlap fails only when one word center lies inside the other box. `coverage-tikz` allows the documented `N`/`S` pair that LuaLaTeX `node-anchor-border.pdf` also places in one 1 cm box.

## Feature-level drive

For one feature and one manuscript, use [verify-bunchou](../../verify-bunchou/SKILL.md). Return to this campaign when the request is the full pipeline, the item matrix, or all-page proof.

## Runtime needs

- `fonts/NotoSerifJP-Regular.otf` and `fonts/NotoSansJP-Regular.otf`
- Poppler (`pdftotext`, `pdffonts`, `pdfinfo`, `pdftoppm`)
- Ghostscript
- LuaLaTeX for math and TikZ differential lanes
