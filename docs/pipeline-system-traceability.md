# Pipeline system traceability

You are in the **system under test (SUT)** traceability index for the full CLI typesetting pipeline (manuscript + document class JSON → PDF). The repository hub is [README.md](../README.md). Sibling indexes: [example coverage matrix](example-coverage-matrix.md), [house-style matrix](house-style-matrix.md), [math coverage](math-coverage-matrix.md), [TikZ coverage](tikz-coverage-matrix.md), [UML coverage](uml-coverage-matrix.md).

Machine-readable source: [`pipeline-system-traceability.json`](pipeline-system-traceability.json).

## What this is not

- **Platform closure** remains [house-style-execution-plan.json](house-style-execution-plan.json) `platform_closure_ids` plus its exit subprocess list.
- **Gallery page-one PNGs** ([gallery/README.md](gallery/README.md)) are a human preview; they alone do not satisfy system verification.
- **Image diff** is not the primary oracle (font rasterization differs across engines).

## Coverage items

Each row names one system-test item, the CLI manuscript that carries it, and the oracles that judge the PDF. Math and TikZ items also keep the LuaLaTeX differential lanes.

| Item | Manuscript | Oracles |
| --- | --- | --- |
| Body prose | `coverage-journal-tight.bch` | CLI typeset, all-page raster, preflight, geometry, needles |
| Figures | `coverage-journal-tight.bch` | caption order and geometry |
| Tables | `coverage-journal-tight.bch` | caption order and geometry |
| Layout | `layout-fill-article-2col-tight.bch` | `measure_house.py` via house-style smoke |
| Sections | `coverage-journal-tight.bch` | heading needles |
| Columns | `paper-sample.bch` | `observe_paper.py` and column geometry |
| TikZ / picture | `coverage-tikz.bch` | CLI PDF plus `run_tikz_verify.sh` |
| UML | `coverage-uml.bch` | CLI PDF plus `run_uml_verify.sh` |
| Math | `coverage-math.bch` | CLI PDF plus `run_math_verify.sh` |
| Ruby | `case-c.bch` | `observe_paper.py` ruby box |
| Vertical writing | `coverage-vertical.bch` | vertical line-span geometry |
| Western | `coverage-western.bch` | needles and preflight |
| Page furniture | `coverage-journal-furniture.bch` | band needles, multi-page raster |
| JLREQ spacing | `fixtures/jlreq/spacing-pairs.bch` | `measure_jlreq.py` PDF paint gaps |
| JLREQ kinsoku | `fixtures/jlreq/line-end-open.bch` | `measure_jlreq.py` line-end geometry |
| JLREQ ruby | `fixtures/jlreq/ruby-jukugo-short.bch` | `measure_jlreq.py` ruby hang |
| JLREQ kihon-hanmen | `fixtures/jlreq/kihon-hanmen.bch` | `measure_jlreq.py` first-line indent |

JLREQ requirement rows live in [jlreq-traceability.json](jlreq-traceability.json). They are not `platform_closure_ids`.

Machine-readable item rows live in [`pipeline-system-traceability.json`](pipeline-system-traceability.json) `items`.

## Coverage tracks

| Track | Matrix | Oracle |
| --- | --- | --- |
| Example / grammar / pairwise | [example-coverage-matrix.json](example-coverage-matrix.json) | `verify_example_coverage.py` (needles, `minPages`, caption geometry) |
| House style reference | [house-style-matrix.json](house-style-matrix.json) | `run_house_style_smoke.sh` + embedded `verify_paper` / `pdffonts` |
| Math | [math-coverage-matrix.json](math-coverage-matrix.json) | `run_math_verify.sh` (plan gate + `swift test` + corpus tolerance) |
| TikZ | [tikz-coverage-matrix.json](tikz-coverage-matrix.json) | `run_tikz_verify.sh` (CLI PDF drawing semantics; LuaLaTeX page size secondary) |
| UML | [uml-coverage-matrix.json](uml-coverage-matrix.json) | `run_uml_verify.sh` (CLI PDF drawing semantics and fail-closed exits; PlantUML SVG secondary) |

Math and TikZ rows use **differential testing** against LuaLaTeX / reference PDF lanes (`math_dual_render.py`, `tikz_dual_render.py`), not pixel equality. UML has no official renderer. Live UML rows close on CLI PDF drawing semantics. PlantUML SVG geometry is an optional secondary observation. Graphviz is not used. UML 2.5.1 stays normative. UM-X01 through UM-X16 stay skipped.

## System campaign

Agents run this campaign through [.cursor/skills/coverage-system-campaign/SKILL.md](../.cursor/skills/coverage-system-campaign/SKILL.md). Feature-level drives stay in [verify-bunchou](../.cursor/skills/verify-bunchou/SKILL.md).

From the repository root:

```bash
./tools/run_system_verify.sh
```

Optional proof id:

```bash
RUN_ID=my-campaign ./tools/run_system_verify.sh
```

Proof artifacts land in `output/verify-proof/<RUN_ID>/`:

| Artifact | Role |
| --- | --- |
| `manifest.json` | Per-manuscript preflight, page counts, PNG paths, gate exit codes, fault layer hints |
| `pdfs/` | Typeset corpus and gallery PDFs |
| `png/<manuscript-stem>/` | **All pages** rasterized at 120 dpi (`pdftoppm`) |
| `observe.json` | Geometric oracle rows from `observe_paper.py` |
| `geometry/<stem>.json` | Per-manuscript bbox, column, caption, and vertical line-span probes |
| `coverage-scratch/` | Disposable PDFs used by `verify_example_coverage.py` |

On failure, read `manifest.json` → `fault_layer` (`Parser`, `Typesetter`, `PDFWriter`), fix the implementation, and re-run the **same** command with the same `RUN_ID` or a fresh one.

## Layer hints (fault localization)

| Symptom | Usual layer |
| --- | --- |
| Manuscript fails to compile / parse error | Parser |
| Float placement, columns, bands, math layout, caption order | Typesetter |
| Font embedding, CID0 paints, broken ToUnicode, page boxes | PDFWriter |

These hints are heuristic; cross-check with [paper-observation.md](paper-observation.md) history when ambiguous.