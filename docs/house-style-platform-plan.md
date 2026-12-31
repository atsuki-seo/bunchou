# House-style platform plan

Bunchou is a **Japanese publishing platform**: authors supply a Bunchou manuscript and a document-class JSON (via `--style-path`). Society-specific rules live in reference profiles and the house-style matrix, not in hard-coded Swift branches. TeX (`.tex` / `.cls`) is not accepted as author input.

## Conformance scope

What the repository **officially promises** at green exit is defined only by:

| Source | Role |
| --- | --- |
| [house-style-execution-plan.json](house-style-execution-plan.json) `platform_closure_ids` | Matrix rows that must be **適合** (or listed in `permanent_skip_ids` with `skip_reason`) for platform closure |
| Same file `exit_gates` | Subprocess oracle (`verify` plan, `swift test`, math gate, reference smoke) |
| [page-band-spec.md](page-band-spec.md) | Normative extension points (six-slot bands, folio slots, `runningMark`, trim boxes) |

`reference_profiles` in the execution plan are acceptance-tested publication classes. Other matrix rows (including audit traces for published society samples) remain traceable in [house-style-matrix.md](house-style-matrix.md) but are not product promises unless added to `platform_closure_ids`.

## Products

| Artifact | Role |
| --- | --- |
| `BunchouCore` | Parse, style resolution, JLREQ-class Japanese layout, math (Noad), page-band, front matter |
| `BunchouPDF` | PDF generation and font embedding |
| `bunchou` CLI | Typesetting entry point |
| `tools/*` | Verification, measurement, execution control |

Normative specs: [document-class-spec.md](document-class-spec.md), [page-band-spec.md](page-band-spec.md), [composition-ops-spec.md](composition-ops-spec.md), [override-contract.md](override-contract.md), [house-style-matrix.md](house-style-matrix.md).

## Adding a publication profile

1. Add `your-profile.json` under a directory passed to `--style-path` (see [examples/styles/README.md](../examples/styles/README.md)).
2. Set `canonicalName`, paper geometry, `body` tokens, `composition` presets, optional `pageStyle.slots`, `policy`, and `measurement` probes ([document-class-spec.md](document-class-spec.md)).
3. Pick or add a `FrontMatterLayouts/*.json` preset; reference it from `frontMatter` / `frontMatterLayout` in the class JSON. The designed loader reads those presets from `--style-path` as well as from the bundle ([composition-ops-spec.md](composition-ops-spec.md)).
4. Add matrix rows in [house-style-matrix.md](house-style-matrix.md), run `python3 tools/sync_house_style_matrix.py`, and wire `matrix_ids` in [house-style-execution-plan.json](house-style-execution-plan.json) if the row is part of platform closure.
5. Add a repr manuscript under `examples/` and extend `tools/run_house_style_smoke.sh` when the profile is a reference acceptance test.

## Exit check (platform gate)

From the repository root:

```bash
./tools/house_style_execution_ctl.sh exit-check
```

This predicate is an **AND** of:

- [house-style-execution-plan.json](house-style-execution-plan.json) `platform_closure_ids` each **適合**, or listed in `permanent_skip_ids` with `skip_reason`
- `./tools/verify_house_style_execution_plan.sh`
- `swift test`
- `./tools/run_math_verify.sh` (math sub-platform)
- `./tools/run_house_style_smoke.sh` (reference-profile PDFs, `pdffonts` subset, acceptance T5–T8 on the taikai sample)

Status only (no subprocess gates):

```bash
./tools/house_style_execution_ctl.sh status
```

## Extension points (quick index)

| Surface | What you can extend |
| --- | --- |
| Document class JSON | Geometry, `body`, `composition`, `pageStyle.slots`, `policy.submissionFolio`, `measurement`, `contract` |
| `--style-path` | Load profiles without rebuilding the CLI |
| Manuscript keys | Title block, bands (`band-<slot>:`), floats, math, theorem environments ([document-class-spec.md](document-class-spec.md)) |
| `FrontMatterLayouts/*.json` | Ordered front-matter steps (`plain`, `authorRow`, `wrapped`, …) |
| `house-style-matrix.md` + `.json` | Traceable requirements, verdicts, skip reasons |
| `house-style-execution-plan.json` | Phases, DoD, closure set, exit subprocess list |

## Reference profiles (acceptance tests, not engine forks)

| Class JSON | Manuscript | Society role |
| --- | --- | --- |
| `article-2col-tight` | `paper-sample.txt`, `article-2col-tight-repr.txt` | IPSJ journal submission |
| `article-2col-compact` | `article-2col-compact-repr.txt` | JPS journal math style |
| `article-sugaku` | `article-repr.txt` | Sugaku theorem style |
| `article-2col` | `article-taikai-2pp.txt` | National convention (2 pp, T5–T8) |

Shipped default `article` in `Sources/BunchouCore/DocumentClasses/` remains the UA fallback when `style:` is omitted.

## Permanent skips

- **PDF/UA (Tagged PDF)** — matrix row `UA1`, `permanent_skip_ids` in the execution plan.
- **Final B5 trim** — outside typesetting; submission A4 SKU only (`policy.pageGeometry`).
- **TeX input** — not accepted as author format.

## Measurement

Third parties reproduce layout probes with:

```bash
python3 tools/measure_house.py --layout <canonicalName> path/to.pdf
```

Expected tolerances come from the `measurement` field on each reference class JSON ([document-class-measure.md](document-class-measure.md)).