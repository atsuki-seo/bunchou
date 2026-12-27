# Document class specification

Document classes are JSON stylesheets. The engine ships one class, `article`, under `Sources/BunchouCore/DocumentClasses/`. That record is also the UA default when `style:` is omitted. Any other class is loaded from `--style-path` directories (later paths override earlier ones).

The manuscript may name a class with `style:`. When it is omitted and neither `--style` nor `bunchou.toml` supplies one, the engine applies the UA default geometry and composition tokens of `article` without setting `style:` on the manuscript record. Unknown names still error at resolve.

Reference stylesheets for regression manuscripts live in `examples/styles/` (not bundled). See `examples/styles/README.md`.

## Record fields

| Field | Role |
| --- | --- |
| `canonicalName` | Value of `style:` after resolve |
| `paper` | Default `paper:` (`A4`, `Letter`, …) |
| `pageWidthPt`, `pageHeightPt` | Media box when the paper name is known |
| `defaultColumns` | Default `columns:` |
| `margin*MM`, `columnGapMM` | Default margin keys |
| `body` | Body, caption, abstract, reference sizes (pt) |
| `frontMatter` / `frontMatterLayout` | Name of a layout preset under `FrontMatterLayouts/` (see below) |
| `composition` | Preferred injection for heading, theorem, reference list, and display math presets (see below) |
| `heading` | Legacy preset name for heading numbering (defaults to `CompositionPresets/heading-*.json`) |
| `theoremNumbering` | Legacy preset name for theorem labels (`sequential` / `perSection`) |
| `displayMathIndented` | Legacy boolean mapped to `displayMath` preset when `composition` is omitted |
| `referenceBracket` | Legacy boolean mapped to `referenceList` preset when `composition` is omitted |
| `headingLevel1SizePt` | Optional level-1 `#` size; else `1.15 × body.fontSize` |
| `policy` | Documented author/runtime policy (not enforced by a separate engine) |
| `contract` | Final trim paper name; furniture offsets live in `pageStyle` |
| `pageStyle` | See `docs/page-furniture-measure.md`: `furniture`, `when`, `runningHeadSource`, `runningHead` / `folio`, optional `metadataLines` with `format` and `{field}` placeholders |
| `notes` | `endnote` (`idPrefix`, `markSymbol`, `placement`), optional `warichu` delimiters, optional `figure` diagram wrap |
| `measurement` | Expected probes for `measure_house.py --layout` |

### Front matter presets

`frontMatter` names a JSON step list in `Sources/BunchouCore/FrontMatterLayouts/`. The engine runs those steps against title and article metadata keys only. Loader accepts legacy `journal` as `research-article`.

| Preset | Typical use |
| --- | --- |
| `researchArticle` / `research-article` | Narrow-body two-column research layouts |
| `conference` | Two-column or one-column layouts with conference-style title blocks |
| `letter` | Letter front matter |

### `heading`

| Value | Behaviour |
| --- | --- |
| `none` | No automatic section numbers |
| `decimalDot` | `1.` / `1.1` hierarchy |
| `sectionTheorem` | `1 導入` sections and `定理 1.1` style heads |

Loader accepts legacy `jpJournal` → `decimalDot`, `jpMath` → `sectionTheorem`.

### `composition`

| Key | Preset file prefix | Examples |
| --- | --- | --- |
| `heading` | `heading-` | `decimalDot`, `sectionTheorem`, `none` |
| `theorem` | `theorem-` | `sequential`, `perSection` |
| `referenceList` | `reference-` | `bracket`, `decimal` |
| `displayMath` | `display-math-` | `indentOneEm`, `center` |

Preset JSON lives under `Sources/BunchouCore/CompositionPresets/`. Templates use `{section}`, `{subsection}`, `{title}`, `{n}`, `{appendixLetter}`.

### Author overrides

After resolve, optional `font-size:` and `line-height:` (positive `pt`) override body size and leading. Hierarchy sizes stay class values.

### Manuscript front keys (all classes)

`manuscript-type:`, `affiliation-en:`, `received-date:`, `accepted-date:`, `volume:`, `issue:`, and the existing title/author/abstract keys. See `examples/paper-sample.txt`.

## Shipped class

| `style:` | Columns | Body (pt / pt leading) | Notes |
| --- | --- | --- | --- |
| `article` | 1 | 10.5 / 16.5 | UA default when `style:` is omitted; `sectionTheorem`, per-section theorems |

Add a class by dropping a new JSON file on a `--style-path` directory (or ship more files under `DocumentClasses/` when building a custom binary). Rebuild after changing bundled resources.

## Closed policies

| Topic | Choice |
| --- | --- |
| Omitted `style:` | UA default (`article` tokens); manuscript `style:` stays empty |
| Unknown `style:` | Error at resolve |
| Extra page styles | Geometry comes from the class record only |
| Submission folio / running head | Not emitted on `trim: submission` |
| Final furniture | Defined per stylesheet record (see reference `article-2col-tight` in `examples/styles/`) |
| Final trim | `contract.finalTrim` switches paper when `trim: final` |

Japanese line-start prohibition and ruby stay in the layout engine, not in the class file.