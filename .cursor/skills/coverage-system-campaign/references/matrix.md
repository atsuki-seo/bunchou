# Traceability matrix

The matrix is the source of truth for campaign scope. Tracks and gallery lists are indexes. Item rows decide coverage.

## Required top-level fields

| Field | Meaning |
| --- | --- |
| `sut` | CLI invocation under test |
| `fault_layers` | Stage names used in `manifest.json` |
| `items` | Coverage-item rows |

Optional fields such as `tracks`, `geometry_profiles`, `gallery_typeset`, and `subprocess_gates` may exist. The campaign still walks `items`.

## Item row

```json
{
  "id": "vertical",
  "feature": "Vertical writing",
  "manuscript": "corpus/vertical-source",
  "oracles": ["cli-typeset", "all-page-raster", "preflight", "geometry"]
}
```

Rules:

- `id` stays stable across reruns.
- `manuscript` is a path the CLI can typeset.
- `oracles` names checks from the campaign, not internal function names.
- One manuscript may carry several items. Each item still needs its own row.
- An item with an empty `oracles` list is uncovered.

## Oracle names

Use these names unless the project already has a documented alias:

| Name | What it checks |
| --- | --- |
| `cli-typeset` | The SUT CLI writes a PDF |
| `all-page-raster` | PNG count equals PDF page count |
| `preflight` | Fonts, page boxes, extracted text |
| `geometry` | Boxes, columns, captions, writing direction |
| `needles` | Required strings appear in extracted text |
| `caption-order` | Caption stays with its figure or table |
| `observe_paper` | Project geometry script for a named profile |
| `measure_house` | House-style measurement script |
| `run_math_verify` | Math lane, including differential testing when present |
| `run_tikz_verify` | TikZ lane, including differential testing when present |

Add a name only when you also add the command that runs it.

## Coverage check

Before typesetting, confirm:

1. Every product feature in scope has an `items` row.
2. Every `manuscript` path exists.
3. Every `oracles` entry has a command or a human-oracle step.
4. No item is represented only by a track id.
