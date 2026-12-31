---
name: coverage-system-campaign
description: >-
  Run coverage-driven system testing for a CLI that turns a manuscript and
  style input into a PDF. Use when verifying the full pipeline, filling a
  coverage-item traceability matrix, rasterizing every page, localizing
  failures, or rerunning the same corpus after a fix. Feature-level CLI
  drives stay in the project verification skill.
disable-model-invocation: true
---

# Coverage system campaign

System-test a CLI whose output is a PDF. Drive the real binary. Judge the PDF with named oracles. Close every coverage item. A gallery first page, a track-level pass, or a script that exits 0 is not completion.

Read [references/matrix.md](references/matrix.md) before you write or edit the matrix. If the repository is Bunchou, also read [references/bunchou.md](references/bunchou.md) and follow those commands. JLREQ rows live in `docs/jlreq-traceability.json` and stay separate from `platform_closure_ids`.

Feature-level proofs (one behavior, one manuscript, one observe recipe) belong to the project verification skill. For Bunchou that skill is [verify-bunchou](../verify-bunchou/SKILL.md).

## Data shape

Keep one machine-readable matrix. Each coverage item is one row:

| Field | Meaning |
| --- | --- |
| `id` | Stable item id |
| `feature` | What the PDF must show |
| `manuscript` | CLI input that carries the item |
| `oracles` | Named checks that judge that PDF |

Tracks group tools and subprocess gates. They do not replace item rows.

Proof for one run lives in one directory keyed by `RUN_ID`. Record at least `manifest.json`, typeset PDFs, all-page PNGs, preflight fields, and geometry JSON.

Default fault layers for a typesetting CLI are `Parser`, `Typesetter`, and `PDFWriter`. Rename a layer only when the SUT uses a different stage name, and write the new names in the matrix.

## Campaign

Copy this checklist and mark each step.

```
- [ ] Name the SUT and the CLI argv
- [ ] Write or load the item matrix
- [ ] Confirm every item has a manuscript and at least one oracle
- [ ] Typeset every corpus manuscript through the CLI
- [ ] Rasterize every page of every target PDF
- [ ] Run preflight on every target PDF
- [ ] Run geometry on every target PDF
- [ ] Run differential testing only on lanes that have a reference implementation
- [ ] Open every page PNG as the human oracle
- [ ] On failure, assign a fault layer, fix that layer, rerun the same corpus
- [ ] Stop only when the exit criteria hold
```

### 1. Name the SUT

Write the SUT as the CLI invocation that a user runs. Include required flags. Do not substitute an internal API for that invocation.

### 2. Build the matrix

List coverage items from the product surface, not from tracks. Give each item a manuscript that a user could typeset. Attach the oracles that can fail that item.

If an item has no manuscript or no oracle, add them before you typeset. Do not mark the item covered by a neighboring track.

### 3. Typeset the corpus

Build the CLI if the binary is missing or sources changed. Typeset each distinct manuscript once per `RUN_ID`. Keep PDFs under the proof directory.

A non-zero CLI exit fails the manuscript. Assign `Parser` unless the binary never started.

### 4. Rasterize every page

Rasterize every page of every target PDF to PNG. Count PNG files against the PDF page count. A missing page fails the manuscript.

Do not treat page-one gallery PNGs as this step.

### 5. Preflight

On every target PDF, record:

- embedded fonts (`pdffonts` or the project equivalent)
- `MediaBox` and `TrimBox`
- extracted text, including a check for U+FFFD

Missing boxes, unembedded fonts, empty text, or U+FFFD fail preflight. Assign `PDFWriter`.

A recorded page size that is not A4 does not fail preflight when the document class specifies another paper. A missing box still fails.

### 6. Geometry

Probe word boxes, overflow, overlap, column packing, caption placement, and writing-direction span. Write one geometry JSON per manuscript.

Overlap fails when one word's center lies inside another word's box. Derive column count from the document class, not from a manuscript stem list.

A geometry failure assigns `Typesetter` unless preflight already failed.

### 7. Differential testing

Run differential testing only when a reference implementation exists for that lane. Compare layout boxes or another documented measure. Do not use pixel equality as the primary oracle. In Bunchou, UML and TikZ follow [references/bunchou.md](references/bunchou.md): CLI PDF drawing semantics are primary, and the reference lane is secondary.

If the lane has no reference implementation, skip this step and keep the other oracles.

### 8. Human oracle

Open every page PNG. Record one checklist row per page. Look for reading order, collisions, missing furniture, and writing-direction packing that geometry can miss.

A single PASS line for the whole corpus is not enough.

### 9. Fault localization and rerun

Read `manifest.json`. Assign each failure to one layer. Fix that layer. Rerun the same corpus with the same campaign command. Use a fresh `RUN_ID` or the same one. Do not drop manuscripts from the rerun.

Layer hints:

| Symptom | Usual layer |
| --- | --- |
| Parse error or CLI rejects the manuscript | Parser |
| Floats, columns, bands, math layout, caption order, writing direction | Typesetter |
| Font embedding, ToUnicode, page boxes | PDFWriter |

These hints are heuristic. Cross-check the PDF and the geometry JSON before you edit.

### 10. Exit criteria

Stop only when all of the following are true:

- Every coverage item has a manuscript and at least one oracle
- Every target PDF has all-page PNGs, preflight, and geometry recorded
- Differential lanes that have a reference implementation have been run
- Every page PNG has a human-oracle row
- Failures are fixed and the same corpus has been rerun until those checks pass

Gallery first pages, a subset of gates, or `swift test` alone do not meet these criteria.

## Maintenance

When a user-facing feature, manuscript, or oracle changes, update the item matrix first. Then update the Bunchou reference if a command or path changed.
