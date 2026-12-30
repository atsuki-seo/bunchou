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

## Cleanup

Remove only the scratch tree you created, e.g. `rm -rf "/tmp/bunchou-verify-$RUN_ID"`. Do **not** delete `$PROOF`. Do not `pkill bunchou` or kill by process name.

## Maintenance

When user-facing examples or checks change, run `/maintain-verification-skill` or update `features/` by hand so recipes stay aligned with `tools/verify_paper.py` and `tools/observe_paper.py`.