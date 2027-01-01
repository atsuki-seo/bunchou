---
name: verify-bunchou
description: Drive the Bunchou CLI to typeset real manuscripts into PDFs and prove journal-quality output with the paper gate oracles. Use after layout, math, ruby, figure, or PDF pipeline changes, or when README examples must be shown working. Archive, link, bundle, and release-smoke workflow changes use smoke-release instead.
---

# Verify Bunchou

Bunchou is a CLI typesetter. There is no long-lived server. Verification builds the `bunchou` binary, typesets example manuscripts into disposable PDFs, and judges PDF bytes and geometry with the Python tools in `tools/`.

This skill drives feature-level proofs and the post-change oracle gate. For the item-level system campaign, use [coverage-system-campaign](../coverage-system-campaign/SKILL.md).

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

**Runtime needs:** the seven pinned OTFs in `fonts/` from `tools/fetch_release_fonts.sh`.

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

After layout, math, ruby, figure, Japanese spacing, kinsoku, or PDF pipeline changes, run the oracle gate. A script that exits 0 is not completion.

```bash
swift build -c release
python3 tools/paper_gate.py --proof output/verify-proof/$RUN_ID
python3 tools/paper_inject_defects.py output/verify-proof/$RUN_ID
python3 tools/jlreq_scope.py --check
python3 tools/measure_jlreq.py --skip-build --skip-tex --out output/verify-proof/$RUN_ID/jlreq
python3 tools/check_jlreq_oracles.py output/verify-proof/$RUN_ID/jlreq/measure.json
```

JLREQ measurement lands each NOTE item with `lookup.py`, reads only that inventory row or Japanese figure, then typesets `fixtures/jlreq/` and checks PDF paint positions. Follow [features/jlreq-note.md](features/jlreq-note.md). Do not copy `~/Documents/jlreq-corpus` into this repository.


`paper_gate.py` typesets every `examples/*.bch` manuscript with `--dump-layout`. It then runs these oracles:

- Preflight: `pdfinfo -box`, `pdffonts`, extracted text, U+FFFD, CID 0 in the content stream
- Layout: glyph boxes, ruby above its base, page overflow, table caption beside its cell, listing caption once, fence size, `overfullBoxes` recorded
- Render: `pdftotext -bbox` word boxes, AABB overlap, overflow, `foreachbreakpoint`, the same caption, Entry, and fence checks
- Overlay: every page rasterized at 150 DPI, bbox rectangles drawn in the same coordinate system, each word box required to hit ink
- Differential: LuaLaTeX lanes in `tools/math_dual_render.py` and `tools/tikz_dual_render.py` for math and TikZ only

Pixel-identical visual regression is not the primary oracle.

UML and TikZ coverage use the same judgment. Typeset each live row manuscript with `bunchou <manuscript> -o <pdf>`. Judge PDF glyphs, stroke, fill, clip, and fail-closed exit codes against the spec quote on that matrix row. LuaLaTeX standalone is the TikZ secondary lane. PlantUML SVG is an optional UML secondary observation. Graphviz is not used. Run `./tools/run_uml_verify.sh` and `./tools/run_tikz_verify.sh` after UML or TikZ changes.

Completion requires all of the following in `output/verify-proof/$RUN_ID/`:

| Artifact | Required contents |
| --- | --- |
| `pdf/*.pdf` | One PDF per corpus manuscript |
| `png/<stem>/*.png` | Every page of every PDF |
| `overlay/<stem>/*.png` | Same pages with bbox rectangles on the ink |
| `layout/<stem>.json` | `Typesetter.layout` dump with glyphs and `overfullBoxes` |
| `geometry/<stem>.json` | Preflight, layout oracle, render oracle, overlay ink hits |
| `inject-results.json` | Body, ruby, caption, CID, overflow, and historical injects each turned the matching oracle red |
| `human-oracle.json` | Paths of every page PNG |
| `manifest.json` | Per-manuscript verdict and fault layer `Parser`, `Typesetter`, or `PDFWriter` |
| `exceptions.json` | Documented overlaps that the known-good corpus may keep |

Open every PNG under `png/`. Judge reading order, collisions, and collapsed layout. Confirm overlay rectangles sit on ink from `geometry/*.json` ink hits, and open overlay PNGs for the manuscripts you changed. Known-good corpus pages stay green except the documented exceptions. CID 0 is a PDFWriter failure even when the layout dump still holds Unicode. Layout-only overflow fails Typesetter. A typeset error fails Parser. A paint-spacing defect can leave the layout dump green and fail render, which the gate records as PDFWriter. On failure, fix that layer and rerun the same corpus.

## Cleanup

Remove only the scratch tree you created, e.g. `rm -rf "/tmp/bunchou-verify-$RUN_ID"`. Do **not** delete `$PROOF`. Do not `pkill bunchou` or kill by process name.

## Maintenance

When user-facing examples or checks change, run `/maintain-verification-skill` or update `features/` by hand so recipes stay aligned with `tools/paper_gate.py`, `tools/paper_inject_defects.py`, `tools/verify_paper.py`, and `tools/observe_paper.py`.
