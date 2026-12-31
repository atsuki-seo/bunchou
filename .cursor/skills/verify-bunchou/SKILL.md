---
name: verify-bunchou
description: Drive the Bunchou CLI to typeset real manuscripts into PDFs and prove journal-quality output with verify_paper.py and observe_paper.py. Use after layout, math, ruby, figure, or PDF pipeline changes, or when README examples must be shown working.
---

# Verify Bunchou

Bunchou is a **CLI** typesetter: there is no long-lived server. Verification **builds** the `bunchou` binary, **typesets** example manuscripts into disposable PDFs, and **observes** PDF bytes and geometry with the Python tools in `tools/`.

This skill drives **feature-level** proofs: one behavior, the manuscript named in `features/`, and the matching `verify_paper.py` or `observe_paper.py` recipe. For the item-level system campaign (traceability matrix, all-page raster, preflight, geometry, differential lanes, human oracle, same-corpus rerun), use [coverage-system-campaign](../coverage-system-campaign/SKILL.md).

Helper (all commands assume repo root):

```bash
.cursor/skills/verify-bunchou/bin/bunchou-verify-ctl <command>
```

## Launch

**Build** (once per run, or when sources changed):

```bash
.cursor/skills/verify-bunchou/bin/bunchou-verify-ctl build
```

Ready when `.build/release/bunchou` exists and runs without missing shared libraries.

**Runtime needs:** `fonts/NotoSerifJP-Regular.otf` and `fonts/NotoSansJP-Regular.otf` in the repo; TeX Live fonts on the system for Latin Modern Math (same as README).

**Isolate:** Set `RUN_ID` (default: pick a fresh string). Use scratch PDFs under `/tmp/bunchou-verify-$RUN_ID/` during the drive. Copy proof artifacts into `output/verify-proof/$RUN_ID/` before cleanup. Never typeset over another agent's `/tmp/bunchou-verify-*` tree without your own `RUN_ID`.

There is no migration or seed DB: empty output dirs are fine.

## Doctor

```bash
.cursor/skills/verify-bunchou/bin/bunchou-verify-ctl doctor
```

Requires exit code `0`. Confirms `swift`, `python3`, Poppler (`pdftotext`, `pdffonts`, `pdfinfo`), Ghostscript (`gs`), Japanese fonts, and preferably an existing release `bunchou` binary.

## Drive

Read `.cursor/skills/verify-bunchou/features/README.md` and the feature file for the behavior under test.

**Harness recipe**

1. `doctor`
2. `build` if needed
3. `typeset <manuscript.txt> <scratch.pdf>`
4. `verify-paper <scratch.pdf>` when the feature needs content/font checks from `tools/verify_paper.py`
5. `observe --json <proof>/observe.json <paper.pdf> <case-c.pdf> <proof>/observe-png` when the feature needs bbox or glyph checks from `tools/observe_paper.py`

`bunchou` argv is always: `bunchou <manuscript> -o <pdf>` (optional flags only when the feature file says so).

## Evidence

**Proof directory (survives cleanup):**

```bash
PROOF=$(.cursor/skills/verify-bunchou/bin/bunchou-verify-ctl proof-dir "$RUN_ID")
mkdir -p "$PROOF"
```

Capture for each proof:

| Artifact | When |
|----------|------|
| Command log | Every `bunchou`, `verify-paper`, and `observe` invocation with exit code |
| `verify-paper` stdout | After paper content checks |
| `observe.json` | When bbox checks ran |
| `observe-png/*.png` | When `observe_paper.py` rendered pages |
| Output PDF copy | `cp` scratch PDF into `$PROOF/` |

**Standards:** Typeset from real example manuscripts in `examples/`, not internal APIs. Assert PDF side effects (extracted text, font embedding, bbox geometry), not only that `bunchou` exited 0. Do not skip an entry point listed in the feature map by substituting a different manuscript unless the map says the path is unreachable and records the reason in `Gotchas`.

## Post-change gate

After layout, math, ruby, figure, or PDF pipeline changes, run the oracle gate. A script that exits 0 is not completion.

```bash
swift build -c release
RUN_ID=<fresh> python3 tools/paper_gate.py --proof output/verify-proof/$RUN_ID
python3 tools/paper_inject_defects.py output/verify-proof/$RUN_ID
```

`paper_gate.py` typesets every `examples/*.bch` manuscript with `--dump-layout`, then runs preflight (`pdfinfo -box`, `pdffonts`, extracted text, U+FFFD, CID 0), the layout oracle (glyph boxes, ruby above base, page overflow, `overfullBoxes` recorded), and the render oracle (`pdftotext -bbox`, AABB overlap, overflow, `foreachbreakpoint`). It rasterizes every page at 150 DPI and draws bbox rectangles on the PNG. Math and TikZ keep LuaLaTeX differential lanes (`tools/math_dual_render.py`, `tools/tikz_dual_render.py`). Pixel-identical visual regression is not the primary oracle.

Completion requires all of the following in `output/verify-proof/$RUN_ID/`:

| Artifact | Required contents |
| --- | --- |
| `pdf/*.pdf` | One PDF per corpus manuscript |
| `png/<stem>/*.png` | Every page of every PDF |
| `overlay/<stem>/*.png` | Same pages with bbox rectangles on the ink |
| `layout/<stem>.json` | `Typesetter.layout` dump: glyphs and `overfullBoxes` |
| `geometry/<stem>.json` | Preflight, layout oracle, render oracle, overlay ink hits |
| `inject-results.json` | Body, ruby, caption, CID, overflow, and historical injects each turned the matching oracle red |
| `human-oracle.json` | Paths of every page PNG |
| `manifest.json` | Per-manuscript verdict and fault layer `Parser`, `Typesetter`, or `PDFWriter` |

Open every PNG under `png/` and `overlay/`. Judge reading order, collisions, and collapsed layout. Known-good corpus pages stay green except documented exceptions in `exceptions.json`. CID 0 is a PDFWriter failure even when the layout dump still holds Unicode. Layout-only overflow fails Typesetter. A typeset error fails Parser. On failure, fix that layer and rerun the same corpus.

## Cleanup

Remove only the scratch tree you created, e.g. `rm -rf "/tmp/bunchou-verify-$RUN_ID"`. Do **not** delete `$PROOF`. Do not `pkill bunchou` or kill by process name.

## Maintenance

When user-facing examples or checks change, run `/maintain-verification-skill` or update `features/` by hand so recipes stay aligned with `tools/verify_paper.py` and `tools/observe_paper.py`.