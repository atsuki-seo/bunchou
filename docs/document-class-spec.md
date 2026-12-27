# Document class specification

Document classes are JSON files under `Sources/BunchouCore/DocumentClasses/`. `StyleRegistry` loads every `*.json` at build time. The manuscript names a class with `style:`.

## Record fields

| Field | Role |
| --- | --- |
| `canonicalName` | Value of `style:` after resolve |
| `paper` | Default `paper:` (`A4`, `Letter`, …) |
| `pageWidthPt`, `pageHeightPt` | Media box when the paper name is known |
| `defaultColumns` | Default `columns:` |
| `margin*MM`, `columnGapMM` | Default margin keys |
| `body` | Body, caption, abstract, reference sizes (pt) |
| `frontMatter` | Title block placer (see below) |
| `heading` | Section label scheme (see below) |
| `theoremNumbering` | `sequential` or `perSection` |
| `displayMathIndented` | Display math uses one em indent when true |
| `referenceBracket` | `[n]` references when true, `n.` when false |
| `headingLevel1SizePt` | Optional level-1 `#` size; else `1.15 × body.fontSize` |
| `policy` | Documented author/runtime policy (not enforced by a separate engine) |
| `contract` | Final trim paper name; furniture offsets live in `pageStyle` |
| `pageStyle` | See `docs/page-furniture-measure.md`: `furniture`, `when`, `runningHeadSource`, `runningHead` / `folio` with `reference` (`kihonTop` / `kihonBottom`) and signed `offsetMM` |
| `notes` | `endnote` (`idPrefix`, `markSymbol`, `placement`), optional `warichu` delimiters, optional `figure` diagram wrap |
| `measurement` | Expected probes for `measure_house.py --layout` |

### `frontMatter`

| Value | Title block |
| --- | --- |
| `researchArticle` | Bilingual abstract, keywords, centered title |
| `conference` | Conference-style title and English foot |
| `letter` | Letter article front |

Loader accepts legacy JSON value `journal` as `researchArticle`.

### `heading`

| Value | Behaviour |
| --- | --- |
| `none` | No automatic section numbers |
| `decimalDot` | `1.` / `1.1` hierarchy |
| `sectionTheorem` | `1 導入` sections and `定理 1.1` style heads |

Loader accepts legacy `jpJournal` → `decimalDot`, `jpMath` → `sectionTheorem`.

### Author overrides

After resolve, optional `font-size:` and `line-height:` (positive `pt`) override body size and leading. Hierarchy sizes stay class values.

### Manuscript front keys (all classes)

`manuscript-type:`, `affiliation-en:`, and the existing title/author/abstract keys. See `examples/paper-sample.txt`.

## Shipped classes

| `style:` | Columns | Body (pt / pt leading) | Notes |
| --- | --- | --- | --- |
| `jp-journal-2col` | 2 | 9.574 / 14.882 | `researchArticle`, bracket refs, indented display math |
| `jp-conference-2col` | 2 | 10.5 / 16.5 | `conference`, no heading numbers |
| `jp-math-article` | 1 | 10.5 / 16.5 | `sectionTheorem`, per-section theorems |
| `jp-physics-article` | 2 | 9.0 / 14.8 | Compact two-column body |
| `letter-article` | 1 | 10.0 / 12.0 | US Letter, `letter` front |
| `en-whitepaper-letter` | 1 | 10.0 / 12.0 | Smoke class, same tokens as `letter-article` |

Add a class by dropping a new JSON file and rebuilding.

## Closed policies

| Topic | Choice |
| --- | --- |
| Unknown `style:` | Error at resolve |
| Extra page styles | Geometry comes from the class record only |
| Submission folio / running head | Not emitted on `trim: submission` |
| Final furniture | `jp-journal-2col` and `jp-math-article` on `trim: final` only; `jp-conference-2col` never |
| Final trim | `contract.finalTrim` switches paper when `trim: final` |

Japanese line-start prohibition and ruby stay in the layout engine, not in the class file.