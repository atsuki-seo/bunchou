# Developing Bunchou

You are in the engine-developer notes. The repository hub is [README.md](README.md). Sibling indexes: [examples](examples/README.md), [style gallery](docs/gallery/README.md), [example coverage matrix](docs/example-coverage-matrix.md), [authoring grammar](docs/authoring-grammar.md), [document class specification](docs/document-class-spec.md).

This note is for people changing the engine. End-user setup, the quick-start command, and the examples index live in [README.md](README.md) and [examples/README.md](examples/README.md).

## Repository image on GitHub

The README uses [docs/bunchou-icon.png](docs/bunchou-icon.png). [docs/bunchou-icon-social.png](docs/bunchou-icon-social.png) is the 1280×640 **social preview** (Open Graph image when the repo URL is shared). It places the icon on a solid `#E7E7E7` field so GitHub and link cards do not crop the bird. Open the repo on GitHub, go to **Settings** → **General**, scroll to **Social preview**, choose **Edit**, upload `docs/bunchou-icon-social.png` from your checkout, and save. Re-upload after every icon or social-preview change. The **About** gear on the repository home page only sets description, links, and topics, not this image.

## Working tree and `.gitignore`

Typesetting output goes under `output/`. Spikes and local venvs go under `.scratch/` and are not committed. Python caches under `tools/` are ignored. PDFs are ignored by default; committed exceptions are `examples/**/*.pdf` and anything under `docs/`. TikZ corpus PDFs (including `fixtures/tikz-corpus/reference-pdf/` from `tools/tikz_dual_render.py`) stay local like `output/`. Math corpus still versions some LaTeX `.aux` / `.log` files next to sources.

## Layout and PDF

Layout decisions live in **BunchouCore**. PDF writing lives in **BunchouPDF**. The layout stage does not depend on PDF output.

Swift targets and products are declared in [Package.swift](Package.swift).

## Document classes

The engine ships one bundled class, `article`, as JSON under [Sources/BunchouCore/DocumentClasses/](Sources/BunchouCore/DocumentClasses/) (`article.json`). It is also the default when a manuscript omits `profile:`.

Additional classes are JSON files on a `--style-path` directory. Reference sheets for regression manuscripts are in [examples/styles/](examples/styles/) and are **not** linked into the binary.

The canonical description of record fields, composition presets, `pageStyle`, and manuscript keys is [docs/document-class-spec.md](docs/document-class-spec.md). Closed typesetting operations and class parameters are in [docs/composition-ops-spec.md](docs/composition-ops-spec.md).

## Verification

Release archives are packed with `tools/pack_release.sh` and checked with `tools/smoke_release.sh`. `tools/inspect_packed_binary.sh` fails when a packed binary still names Homebrew, `/usr/local`, or a DLL that is not beside the executable. `tools/smoke_release_isolated.sh` hides Homebrew or vcpkg, or runs the Linux archive in `debian:bookworm-slim`, then runs the README command, the relocatable PATH launch, and the symlink and wrapper measurements. `tools/smoke_readme_install.sh` runs the README install, checksum, `PATH`, and typeset commands for that host. Linux uses the bash blocks, macOS uses the bash and `shasum` blocks, and Windows uses the PowerShell blocks.

The Agent Skill `smoke-release` runs that same smoke after archive, link, bundle, pack, or workflow changes. Layout and paper changes use `verify-bunchou`. A Linux agent must not treat a local run as macOS or Windows proof. Those OS rows need the GitHub-hosted runner logs and artifacts from `.github/workflows/release-smoke.yml`.

The workflow always starts on `push`, `pull_request`, and `workflow_dispatch`. A first job reads the changed paths with `tools/release_smoke_should_run.sh`. The matrix runs only when those paths can change the archive or the README install commands, when the run was dispatched, or when the push is a `v*` tag. Each matrix runner executes `tools/smoke_readme_install.sh` so the Linux, macOS, and Windows README commands run on that OS. Windows unpacks the zip with `"$env:SystemRoot\System32\tar.exe" -xf`. A successful tag run then publishes the five archives and `SHA256SUMS` to the GitHub Release, pins README, Homebrew, and WinGet metadata to those hashes, and commits that metadata to the default branch. `workflow_dispatch` works from the Actions UI only after the workflow file is on `main`. `paper_gate` and `verify-bunchou` stay the heavy developer gates. They are not matrix jobs.

`.github/workflows/jlreq-oracle.yml` runs two status checks. `characterization` runs `swift test --filter characterization`. `jlreq-oracle` checks the frozen range in `docs/jlreq-scope.json` and the PDF paint oracles. Both jobs install Swift 6.4.3 with `tools/install_release_swift.sh` and the pinned FreeType and HarfBuzz with `tools/install_host_font_libs.sh`. `characterization` also builds Poppler 26.12.0 with `tools/install_host_poppler.sh` so `pdftotext` matches the recorded hashes. Public CI does not clone the private corpus. Measurement reads `tools/jlreq_measure_data.json` when `~/Documents/jlreq-corpus` is absent. Live lookup, corpus count drift, and table regeneration stay on a machine that already has the corpus.

`.github/workflows/latinreq-oracle.yml` checks the frozen range in `docs/latinreq-scope.json` and the PDF paint oracles. That job also installs Swift 6.4.3 with `tools/install_release_swift.sh` and the pinned FreeType and HarfBuzz with `tools/install_host_font_libs.sh`. Public CI does not clone `~/Documents/latinreq-corpus`.

After layout or PDF changes, rebuild and exercise the README quick-start manuscript:

```bash
swift build -c release
.build/release/bunchou examples/coverage-journal-tight.bch --style-path examples/styles -o output/coverage-journal-tight.pdf
python3 tools/verify_paper.py output/coverage-journal-tight.pdf
```

`verify_paper.py` checks text extraction and font embedding on the sample PDF. Column geometry probes still default to `output/paper-sample.pdf`:

```bash
.build/release/bunchou examples/paper-sample.bch --style-path examples/styles -o output/paper-sample.pdf
python3 tools/observe_paper.py
```

`observe_paper.py` records layout probes for the paper sample PDF.

A second regression manuscript and tighter column furniture:

```bash
.build/release/bunchou examples/case-c.bch --style-path examples/styles -o output/case-c.pdf
```

Fill manuscripts and layout probes:

```bash
python3 tools/gen_layout_fill.py --all
.build/release/bunchou examples/layout-fill-article-2col-tight.bch --style-path examples/styles -o /tmp/fill.pdf
python3 tools/measure_house.py --layout article-2col-tight /tmp/fill.pdf
python3 tools/measure_house.py output/paper-sample.pdf
```

Expectations for `measure_house.py --layout` come from the `measurement` field in each class JSON. See [docs/document-class-measure.md](docs/document-class-measure.md).

The Cursor skill [.cursor/skills/verify-bunchou/SKILL.md](.cursor/skills/verify-bunchou/SKILL.md) spells out feature-level proofs agents should run. The item-level system campaign lives in [.cursor/skills/coverage-system-campaign/SKILL.md](.cursor/skills/coverage-system-campaign/SKILL.md).

**Style gallery PNGs** ([docs/gallery/](docs/gallery/)) are rasterized from the same manuscripts as [docs/gallery/README.md](docs/gallery/README.md). After changing layout, document classes under `examples/styles/`, or gallery source manuscripts, rebuild and run `./tools/render_gallery.sh` from the repository root (requires Poppler `pdftoppm`). The script typesets each listed manuscript and overwrites `docs/gallery/*.png` at 120 dpi (`GALLERY_DPI` overrides resolution). Commit updated PNGs with the code or class change they reflect.

For product scope and what platform closure officially promises (four-layer system boundary, no code changes), attach [.cursor/skills/bunchou-system-boundary/SKILL.md](.cursor/skills/bunchou-system-boundary/SKILL.md) explicitly. It does not auto-load.

## Measurement and design docs

These files record probes, sources, and judgments. Start from the spec, then open the measure doc for the subsystem you touch.

| Topic | Spec / contract | Measurements | Other |
| --- | --- | --- | --- |
| Authoring grammar | [authoring-grammar.md](docs/authoring-grammar.md) | — | [authoring/precedence.md](docs/authoring/precedence.md) |
| Example coverage | [example-coverage-matrix.md](docs/example-coverage-matrix.md) | `python3 tools/verify_example_coverage.py` then `python3 tools/verify_fail_closed.py` | [examples/README.md](examples/README.md), [gallery/README.md](docs/gallery/README.md) |
| Pipeline system test (SUT) | [pipeline-system-traceability.md](docs/pipeline-system-traceability.md) | `./tools/run_system_verify.sh` | All-page raster + preflight under `output/verify-proof/` |
| Document class JSON | [document-class-spec.md](docs/document-class-spec.md) | [document-class-measure.md](docs/document-class-measure.md) | [document-class-remaining.md](docs/document-class-remaining.md) |
| Page furniture (`pageStyle`) | [page-furniture-measure.md](docs/page-furniture-measure.md) | (same) | [override-contract.md](docs/override-contract.md), [override-measure.md](docs/override-measure.md), [override-remaining.md](docs/override-remaining.md), [override-sources.md](docs/override-sources.md) |
| House style tokens | [house-style-matrix.md](docs/house-style-matrix.md) | — | [house-style-remaining.md](docs/house-style-remaining.md) |
| Paper sample | — | — | [paper-judgment.md](docs/paper-judgment.md) |
| Tables | [authoring-grammar.md](docs/authoring-grammar.md) | [table-standard-matrix.md](docs/table-standard-matrix.md) | — |
| TikZ / diagrams | [tikz-scope.md](docs/tikz-scope.md) | [tikz-coverage-matrix.md](docs/tikz-coverage-matrix.md) | [tikz-execution-runbook.ja.md](docs/tikz-execution-runbook.ja.md) |
| UML diagrams | [diagram-scope.md](docs/diagram-scope.md) | [uml-coverage-matrix.md](docs/uml-coverage-matrix.md) | `./tools/run_uml_verify.sh` |
| Letter class | — | [letter-measure.md](docs/letter-measure.md) | — |

Project-wide sources and acceptance criteria: [docs/sources.md](docs/sources.md), [docs/acceptance.md](docs/acceptance.md), [docs/experiments.md](docs/experiments.md).

### TikZ execution plan (post goal B)

Product goal B (clear intentional skips) is **complete**. `./tools/tikz_execution_ctl.sh exit-check` prints `EXIT_MET`.

- **Corpus gate:** `./tools/run_tikz_verify.sh` (bbox + trial PDF structure checks).
- **Plan gate:** `./tools/verify_tikz_execution_plan.sh` — while `docs/tikz-execution-plan.json` has active `phases`, their `matrix_ids` must cover every non-permanent **意図的スキップ** row. After archive (`completed_at` set and `phases` empty), phase definitions live in `archived_phases`; verify only checks that no non-permanent intentional skips remain and `permanent_skip_ids` is valid (empty when none).
- **patterns.meta follow-up (done):** [tikz-patterns-meta-followup.md](docs/tikz-patterns-meta-followup.md), plan [tikz-patterns-meta-execution-plan.json](docs/tikz-patterns-meta-execution-plan.json).

## Scope (current)

Block progression `horizontal` (default) or `vertical` (`docs/writing-direction-spec.md`), orthogonal to `language:` and document-class JSON. Horizontal and vertical share ruby, emphasis dots, headings, footnotes, configurable endnotes and warichu (class `notes` in JSON, preamble overrides), tables (including row splits with repeated header rows), structured title blocks, figures (image paths or `diagram:` / `source:` MathDraw), noad mathematics, listings, algorithms, commutative diagrams with optional `\draw` / `\node` overlays, references, and per-class `pageStyle`. Vertical body lines place warichu and kenten with progression-aware offsets; footnote bodies ship to the kihon bottom strip with the same note reserve as horizontal; `overfullBoxes` records column measure overflow. Furniture defaults are measured from legacy TeX classes ([page-furniture-measure.md](docs/page-furniture-measure.md)).